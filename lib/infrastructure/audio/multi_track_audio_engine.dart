import 'dart:async';

import 'package:cantae/domain/audio/audio_mix_calculator.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/audio/timeline_converter.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/infrastructure/audio/audio_mixer.dart';
import 'package:cantae/infrastructure/audio/playable_audio_cache.dart';
import 'package:cantae/infrastructure/audio/soloud_mixer.dart';

/// [AudioPlaybackEngine] that plays every track through one [AudioMixer]
/// output, so the tracks cannot drift apart (AD-027). Applies
/// [AudioMixCalculator] gains and [TimelineConverter] positions, both pure
/// domain math.
///
/// The per-device mix (own naipe vs. choir) reaches it as volumes through
/// [setTrackVolume]; every track loads at full gain.
class MultiTrackAudioEngine implements AudioPlaybackEngine {
  MultiTrackAudioEngine({AudioMixer? mixer, PlayableAudioCache? playable})
      : _mixer = mixer ?? SoloudMixer(),
        _playable = playable ?? PlayableAudioCache();

  final AudioMixer _mixer;
  final PlayableAudioCache _playable;
  final Map<String, _Track> _tracks = {};
  final StreamController<int> _positionMsController =
      StreamController<int>.broadcast();
  String? _soloTrackId;
  bool _ducked = false;
  bool _playing = false;

  /// The voices do not match [_timelineMs] (load, jump, new delay, new
  /// track): the next play places them again instead of just resuming.
  bool _stale = true;

  /// The last known position, and the mixer time it was read at.
  int _timelineMs = 0;
  Duration _readAt = Duration.zero;
  Timer? _ticker;

  /// Raised by every load and by every pause/stop: work that was waiting
  /// when it changed must not go on.
  int _loadGeneration = 0;
  int _playGeneration = 0;

  /// The factor `just_audio` uses for its own ducking.
  static const double duckFactor = 0.5;

  /// How often [positionMs] emits while playing.
  static const Duration tick = Duration(milliseconds: 50);

  /// Head start of voices that enter at an exact time: about two mixing
  /// steps, so all are in place before the first one sounds.
  static const Duration _scheduleLead = Duration(milliseconds: 100);

  @override
  Future<void> loadSong(Song song) async {
    await _unloadAll();
    final generation = _loadGeneration;
    await _mixer.open();
    await _load([
      ...song.tracks,
      if (song.playbackTrack != null) song.playbackTrack!,
    ], generation);
  }

  Future<void> _load(List<SongTrack> tracks, int generation) async {
    final paths =
        await _playable.pathsFor([for (final t in tracks) t.filePath]);
    for (final (i, track) in tracks.indexed) {
      _checkCurrent(generation);
      final loaded = await _mixer.load(paths[i]);
      if (generation != _loadGeneration) await _mixer.unload(loaded.source);
      _checkCurrent(generation);
      _tracks[track.id] = _Track(
        source: loaded.source,
        startDelayMs: track.startDelayMs,
        baseGain: track.isPlayback ? 1.0 : AudioMixCalculator.ownGain(1.0),
        fileMs: loaded.length == Duration.zero
            ? null
            : loaded.length.inMilliseconds,
      );
    }
  }

  /// Another song was loaded meanwhile: its tracks must not mix with these.
  void _checkCurrent(int generation) {
    if (generation != _loadGeneration) throw StateError('load superseded');
  }

  @override
  Future<void> addTrack(SongTrack track, {bool exemptFromSolo = false}) async {
    await removeTrack(track.id);
    final generation = _loadGeneration;
    await _mixer.open();
    await _load([track], generation);
    _tracks[track.id]!.soloExempt = exemptFromSolo;
    _markStale();
  }

  @override
  Future<void> removeTrack(String trackId) async {
    final track = _tracks.remove(trackId);
    if (track == null) return;
    if (_soloTrackId == trackId) _soloTrackId = null;
    _stopVoice(track);
    await _mixer.unload(track.source);
  }

  @override
  Future<void> setTrackMuted(String trackId, bool muted) async {
    _tracks[trackId]?.muted = muted;
    _applyVolumes();
  }

  @override
  Future<void> setTrackSolo(String trackId, bool solo) async {
    if (solo) {
      _soloTrackId = trackId;
    } else if (_soloTrackId == trackId) {
      _soloTrackId = null;
    }
    _applyVolumes();
  }

  @override
  Future<void> setTrackVolume(String trackId, double volume) async {
    _tracks[trackId]?.volume = volume.clamp(0.0, 1.0);
    _applyVolumes();
  }

  @override
  Future<void> setDucked(bool ducked) async {
    _ducked = ducked;
    _applyVolumes();
  }

  void _applyVolumes() {
    for (final entry in _tracks.entries) {
      final voice = entry.value.voice;
      if (voice != null) _mixer.setVolume(voice, _volumeOf(entry.key));
    }
  }

  double _volumeOf(String trackId) {
    final track = _tracks[trackId]!;
    final gain = track.baseGain * track.volume * (_ducked ? duckFactor : 1.0);
    if (_soloTrackId != null && !track.soloExempt) {
      return trackId == _soloTrackId ? gain : 0.0;
    }
    return track.muted ? 0.0 : gain;
  }

  @override
  Future<void> setTrackStartDelayMs(String trackId, int startDelayMs) async {
    final track = _tracks[trackId];
    if (track == null || track.startDelayMs == startDelayMs) return;
    _markStale();
    track.startDelayMs = startDelayMs;
  }

  @override
  int? get durationMs {
    int? maxMs;
    for (final track in _tracks.values) {
      final fileMs = track.fileMs;
      if (fileMs == null) continue;
      final endMs = track.startDelayMs + fileMs;
      if (maxMs == null || endMs > maxMs) maxMs = endMs;
    }
    return maxMs;
  }

  @override
  int? trackDurationMs(String trackId) => _tracks[trackId]?.fileMs;

  @override
  Stream<int> get positionMs => _positionMsController.stream;

  @override
  Future<void> playAt(DateTime scheduledStart) async {
    if (_tracks.isEmpty) return;
    final generation = _playGeneration;
    // Before the wait, so it does not delay the scheduled start.
    if (!await _mixer.activate()) return;
    final delay = scheduledStart.difference(DateTime.now());
    if (!delay.isNegative) await Future<void>.delayed(delay);
    if (generation != _playGeneration) return; // paused or stopped meanwhile
    if (_playing && !_stale) return;
    if (_stale) {
      _launch(_currentMs());
    } else {
      _readAt = _mixer.now;
      _mixer.setPaused(_voices, false);
    }
    _playing = true;
    _ticker ??= Timer.periodic(tick, (_) => _emitPosition());
  }

  @override
  Future<void> pause() async => _halt();

  @override
  Future<void> stop() async {
    _halt();
    _tracks.values.forEach(_stopVoice);
    _stale = true;
  }

  void _halt() {
    _playGeneration++;
    _ticker?.cancel();
    _ticker = null;
    if (!_playing) return;
    _mixer.setPaused(_voices, true);
    _currentMs(); // remembers where it stopped
    _playing = false;
  }

  @override
  Future<void> seekAllTo(int timelineMs) async {
    if (_playing) {
      _launch(timelineMs);
    } else {
      _timelineMs = timelineMs;
      _stale = true;
    }
    _emitPosition();
  }

  List<int> get _voices =>
      _tracks.values.map((track) => track.voice).nonNulls.toList();

  void _markStale() {
    _currentMs(); // while the voices still tell it
    _stale = true;
  }

  /// Puts every track at [timelineMs] and starts them together.
  void _launch(int timelineMs) {
    _mixer.setPaused(_voices, true);
    final waiting =
        _tracks.values.any((track) => track.startDelayMs > timelineMs);
    _timelineMs = timelineMs;
    _readAt = _mixer.now + (waiting ? _scheduleLead : Duration.zero);
    _stale = false;
    if (waiting) {
      _launchScheduled(timelineMs, _readAt);
    } else {
      _launchNow(timelineMs);
    }
  }

  void _launchNow(int timelineMs) {
    for (final entry in _tracks.entries) {
      final track = entry.value;
      final position = _localPosition(track, timelineMs);
      // A voice that was scheduled may still hold its wait.
      if (track.scheduled || track.isOver(position)) _stopVoice(track);
      if (track.isOver(position)) continue;
      final voice = track.voice;
      if (voice != null && _mixer.isAlive(voice)) {
        _mixer.move(voice, position);
      } else {
        track.voice = _mixer.cue(track.source,
            volume: _volumeOf(entry.key), position: position);
      }
    }
    _mixer.setPaused(_voices, false);
  }

  /// Some track enters later: every voice is placed on the mixer's clock.
  void _launchScheduled(int timelineMs, Duration start) {
    _tracks.values.forEach(_stopVoice);
    for (final entry in _tracks.entries) {
      final track = entry.value;
      final position = _localPosition(track, timelineMs);
      if (track.isOver(position)) continue;
      final waitMs = track.startDelayMs - timelineMs;
      track
        ..scheduled = true
        ..voice = _mixer.schedule(
          track.source,
          volume: _volumeOf(entry.key),
          position: position,
          at: start + Duration(milliseconds: waitMs > 0 ? waitMs : 0),
        );
    }
  }

  static Duration _localPosition(_Track track, int timelineMs) => Duration(
        milliseconds: TimelineConverter.toTrackLocal(
          timelineMs: timelineMs,
          startDelayMs: track.startDelayMs,
        ),
      );

  void _stopVoice(_Track track) {
    final voice = track.voice;
    track
      ..voice = null
      ..scheduled = false;
    if (voice != null) _mixer.stop(voice);
  }

  void _emitPosition() => _positionMsController.add(_currentMs());

  /// What is sounding decides the position. Between two entries nothing
  /// sounds, so the mixer's clock fills the gap.
  int _currentMs() {
    if (!_playing || _mixer.now < _readAt) return _timelineMs;
    final ms = _soundingMs() ?? _silentMs();
    final endMs = durationMs;
    _timelineMs = endMs != null && ms > endMs ? endMs : ms;
    _readAt = _mixer.now;
    return _timelineMs;
  }

  int? _soundingMs() {
    if (_stale) return null; // a delay changed: positions no longer convert
    for (final track in _tracks.values) {
      final voice = track.voice;
      if (voice == null || !_mixer.isAlive(voice)) continue;
      final position = _mixer.positionOf(voice);
      if (position == Duration.zero) continue;
      return TimelineConverter.toTimeline(
        trackLocalMs: position.inMilliseconds,
        startDelayMs: track.startDelayMs,
      );
    }
    return null;
  }

  int _silentMs() => _voices.any(_mixer.isAlive)
      ? _timelineMs + (_mixer.now - _readAt).inMilliseconds
      : durationMs ?? _timelineMs;

  Future<void> _unloadAll() async {
    _loadGeneration++;
    _halt();
    final tracks = _tracks.values.toList();
    _tracks.clear();
    _soloTrackId = null;
    _timelineMs = 0;
    _stale = true;
    for (final track in tracks) {
      _stopVoice(track);
      await _mixer.unload(track.source);
    }
  }

  /// Releases the audio output. Not part of [AudioPlaybackEngine]: called by
  /// the engine's owner (`audioPlaybackEngineProvider`) when the engine
  /// itself goes away, not on every song change.
  Future<void> dispose() async {
    await _unloadAll();
    _mixer.close();
    await _positionMsController.close();
  }
}

class _Track {
  _Track({
    required this.source,
    required this.startDelayMs,
    required this.baseGain,
    required this.fileMs,
  });

  final int source;
  final double baseGain;

  /// Null when the file reports no duration.
  final int? fileMs;
  int startDelayMs;
  double volume = 1.0;
  bool muted = false;
  bool soloExempt = false;
  int? voice;

  /// [voice] was placed on the mixer's clock, not started at once.
  bool scheduled = false;

  bool isOver(Duration position) =>
      fileMs != null && position.inMilliseconds >= fileMs!;
}
