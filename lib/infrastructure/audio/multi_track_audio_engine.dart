import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'package:cantae/domain/audio/audio_mix_calculator.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/audio/timeline_converter.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';

/// Infrastructure implementation of [AudioPlaybackEngine] using one
/// `just_audio` `AudioPlayer` per track (design.md's `MultiTrackAudioEngine`).
/// Applies [AudioMixCalculator] gains and [TimelineConverter] seek targets —
/// both unchanged pure domain math; this class is the only place
/// `package:just_audio` is imported (AD-001).
///
/// API verified against the installed `just_audio` package source
/// (pub cache `just_audio-0.9.46`, satisfying `pubspec.yaml`'s `^0.9.39`):
/// `AudioPlayer.setFilePath(String)`, `play()`, `pause()`, `stop()`,
/// `setVolume(double)`, `seek(Duration?, {int? index})`, `dispose()` all
/// match design.md's sketch exactly — no deviation needed for the
/// transport-control surface.
///
/// SPEC_DEVIATION: design.md's `MultiTrackAudioEngine` purpose line says
/// gains come from `AudioMixCalculator.ownGain`/`choirGain`, but neither
/// `AudioPlaybackEngine.loadSong(Song)` nor `Song`/`SongTrack` carries a
/// per-device "own naipe" selection or mix ratio today — that selection is
/// presentation-layer state not yet wired through the domain. Until that
/// input exists, this engine applies `AudioMixCalculator.ownGain(1.0)` (full
/// volume, mix = 1.0) to every non-playback naipe track and full volume to
/// the playback track, leaving `choirGain` unused. This keeps the engine
/// compiling and functionally correct for the common single-naipe-selected
/// case without inventing a mix-selection API the task didn't ask for.
class MultiTrackAudioEngine implements AudioPlaybackEngine {
  final AudioPlayer Function() _playerFactory;
  final Map<String, AudioPlayer> _playersByTrackId = {};
  final Map<String, int> _startDelayMsByTrackId = {};
  final Map<String, double> _baseGainByTrackId = {};
  final Map<String, bool> _mutedByTrackId = {};
  final Map<String, double> _volumeByTrackId = {};
  final Set<String> _soloExemptTrackIds = {};
  final Map<String, int?> _fileDurationMsByTrackId = {};
  final StreamController<int> _positionMsController =
      StreamController<int>.broadcast();
  String? _soloTrackId;
  bool _ducked = false;
  StreamSubscription<Duration>? _referencePositionSubscription;
  String? _referenceTrackId;
  Timer? _driftTimer;

  MultiTrackAudioEngine({AudioPlayer Function()? playerFactory})
      : _playerFactory = playerFactory ?? defaultPlayer;

  /// `just_audio` would pause each player on its own and resume it when an
  /// interruption ends. The Modo solo owns that policy instead: one pause
  /// for every track and no automatic resume (background-audio BGA-11).
  static AudioPlayer defaultPlayer() => AudioPlayer(handleInterruptions: false);

  /// Same factor `just_audio` uses for its own ducking.
  static const double duckFactor = 0.5;

  /// How often, while playing, each track is compared with the reference.
  static const Duration driftCheckInterval = Duration(milliseconds: 500);

  /// Offset above which a track is moved back in line. Smaller offsets are
  /// left alone: moving a playing track can click.
  static const int driftToleranceMs = 40;

  @override
  Future<void> loadSong(Song song) async {
    await _disposeAllPlayers();

    final tracks = <SongTrack>[
      ...song.tracks,
      if (song.playbackTrack != null) song.playbackTrack!,
    ];

    for (final track in tracks) {
      await _loadTrack(track);
    }

    if (tracks.isNotEmpty) {
      final referenceTrack = _longestTrack(tracks);
      _referenceTrackId = referenceTrack.id;
      final referencePlayer = _playersByTrackId[referenceTrack.id]!;
      final referenceStartDelayMs = referenceTrack.startDelayMs;
      // positionStream ticks every 16–200 ms while playing (and on seeks);
      // playbackEventStream only fires on events, which froze the clock
      // during steady playback.
      _referencePositionSubscription =
          referencePlayer.positionStream.listen((position) {
        _positionMsController.add(TimelineConverter.toTimeline(
          trackLocalMs: position.inMilliseconds,
          startDelayMs: referenceStartDelayMs,
        ));
      });
    }
  }

  /// The track that ends last on the timeline drives [positionMs]: a track
  /// that ends earlier stops emitting, which would freeze the clock. Falls
  /// back to the first track while durations are unknown.
  SongTrack _longestTrack(List<SongTrack> tracks) {
    var longest = tracks.first;
    var longestEndMs = -1;
    for (final track in tracks) {
      final fileDurationMs = _fileDurationMsByTrackId[track.id];
      if (fileDurationMs == null) continue;
      final endMs = track.startDelayMs + fileDurationMs;
      if (endMs > longestEndMs) {
        longestEndMs = endMs;
        longest = track;
      }
    }
    return longest;
  }

  Future<void> _loadTrack(SongTrack track) async {
    final player = _playerFactory();
    final baseGain = track.isPlayback ? 1.0 : AudioMixCalculator.ownGain(1.0);
    final fileDuration = await player.setFilePath(track.filePath);
    await player.setVolume(baseGain);
    _playersByTrackId[track.id] = player;
    _startDelayMsByTrackId[track.id] = track.startDelayMs;
    _baseGainByTrackId[track.id] = baseGain;
    _mutedByTrackId[track.id] = false;
    _volumeByTrackId[track.id] = 1.0;
    _fileDurationMsByTrackId[track.id] = fileDuration?.inMilliseconds;
  }

  @override
  Future<void> addTrack(SongTrack track, {bool exemptFromSolo = false}) async {
    await removeTrack(track.id);
    await _loadTrack(track);
    if (exemptFromSolo) _soloExemptTrackIds.add(track.id);
    await _applyVolume(track.id);
  }

  @override
  Future<void> removeTrack(String trackId) async {
    final player = _playersByTrackId.remove(trackId);
    if (player == null) return;
    _startDelayMsByTrackId.remove(trackId);
    _baseGainByTrackId.remove(trackId);
    _mutedByTrackId.remove(trackId);
    _volumeByTrackId.remove(trackId);
    _fileDurationMsByTrackId.remove(trackId);
    _soloExemptTrackIds.remove(trackId);
    if (_soloTrackId == trackId) _soloTrackId = null;
    await player.dispose();
  }

  @override
  Future<void> setTrackMuted(String trackId, bool muted) async {
    _mutedByTrackId[trackId] = muted;
    await _applyVolume(trackId);
  }

  @override
  Future<void> setTrackSolo(String trackId, bool solo) async {
    if (solo) {
      _soloTrackId = trackId;
    } else if (_soloTrackId == trackId) {
      _soloTrackId = null;
    }
    for (final id in _playersByTrackId.keys) {
      await _applyVolume(id);
    }
  }

  @override
  Future<void> setTrackVolume(String trackId, double volume) async {
    _volumeByTrackId[trackId] = volume.clamp(0.0, 1.0);
    await _applyVolume(trackId);
  }

  @override
  Future<void> setDucked(bool ducked) async {
    _ducked = ducked;
    for (final id in _playersByTrackId.keys) {
      await _applyVolume(id);
    }
  }

  @override
  Future<void> setTrackStartDelayMs(String trackId, int startDelayMs) async {
    _startDelayMsByTrackId[trackId] = startDelayMs;
  }

  @override
  int? get durationMs {
    int? maxMs;
    for (final entry in _startDelayMsByTrackId.entries) {
      final fileDurationMs = _fileDurationMsByTrackId[entry.key];
      if (fileDurationMs == null) continue;
      final totalMs = entry.value + fileDurationMs;
      if (maxMs == null || totalMs > maxMs) {
        maxMs = totalMs;
      }
    }
    return maxMs;
  }

  @override
  int? trackDurationMs(String trackId) => _fileDurationMsByTrackId[trackId];

  @override
  Stream<int> get positionMs => _positionMsController.stream;

  Future<void> _applyVolume(String trackId) async {
    final player = _playersByTrackId[trackId];
    if (player == null) return;
    await player.setVolume(_effectiveVolume(trackId));
  }

  double _effectiveVolume(String trackId) {
    final gain = (_baseGainByTrackId[trackId] ?? 1.0) *
        (_volumeByTrackId[trackId] ?? 1.0) *
        (_ducked ? duckFactor : 1.0);
    if (_soloTrackId != null && !_soloExemptTrackIds.contains(trackId)) {
      return trackId == _soloTrackId ? gain : 0.0;
    }
    final muted = _mutedByTrackId[trackId] ?? false;
    return muted ? 0.0 : gain;
  }

  @override
  Future<void> playAt(DateTime scheduledStart) async {
    final delay = scheduledStart.difference(DateTime.now());
    if (!delay.isNegative) {
      await Future<void>.delayed(delay);
    }
    // Tracks never stop on the same sample (21 ms apart on a Redmi Note 11):
    // line them up while still paused, where a seek cannot click.
    final reference = _playersByTrackId[_referenceTrackId];
    if (reference != null && !reference.playing) {
      await seekAllTo(TimelineConverter.toTimeline(
        trackLocalMs: reference.position.inMilliseconds,
        startDelayMs: _startDelayMsByTrackId[_referenceTrackId] ?? 0,
      ));
    }
    // `AudioPlayer.play()` completes only when playback pauses, stops or
    // ends (just_audio docs; Android holds the reply until pause). Awaiting
    // it would start one track and block the rest, so every player is
    // started without waiting; a failure in one must not stop the others.
    for (final player in _playersByTrackId.values) {
      unawaited(player.play().catchError((Object _) {}));
    }
    // A native player can stall right after play while reporting that it
    // plays (device test 2026-12-28): without this check the offset lasts
    // the whole song.
    _driftTimer?.cancel();
    _driftTimer = Timer.periodic(driftCheckInterval, (_) => _realignTracks());
  }

  void _realignTracks() {
    final reference = _playersByTrackId[_referenceTrackId];
    if (reference == null || !_isAdvancing(reference)) return;
    final timelineMs = TimelineConverter.toTimeline(
      trackLocalMs: reference.position.inMilliseconds,
      startDelayMs: _startDelayMsByTrackId[_referenceTrackId] ?? 0,
    );
    for (final entry in _playersByTrackId.entries) {
      final player = entry.value;
      if (player == reference || !_isAdvancing(player)) continue;
      final localMs = TimelineConverter.toTrackLocal(
        timelineMs: timelineMs,
        startDelayMs: _startDelayMsByTrackId[entry.key] ?? 0,
      );
      // Before its entry the track waits at 0; past its end there is
      // nothing to align.
      final fileMs = _fileDurationMsByTrackId[entry.key];
      if (localMs == 0 || (fileMs != null && localMs >= fileMs)) continue;
      if ((player.position.inMilliseconds - localMs).abs() > driftToleranceMs) {
        unawaited(player
            .seek(Duration(milliseconds: localMs))
            .catchError((Object _) {}));
      }
    }
  }

  static bool _isAdvancing(AudioPlayer player) =>
      player.playing && player.processingState == ProcessingState.ready;

  @override
  Future<void> pause() async {
    _driftTimer?.cancel();
    // All at once: awaiting each pause let later tracks play on a few ms
    // longer, and the offset grew with every pause.
    await Future.wait(_playersByTrackId.values.map((player) => player.pause()));
  }

  @override
  Future<void> stop() async {
    _driftTimer?.cancel();
    for (final player in _playersByTrackId.values) {
      await player.stop();
    }
  }

  @override
  Future<void> seekAllTo(int timelineMs) async {
    for (final entry in _playersByTrackId.entries) {
      final startDelayMs = _startDelayMsByTrackId[entry.key] ?? 0;
      final localMs = TimelineConverter.toTrackLocal(
        timelineMs: timelineMs,
        startDelayMs: startDelayMs,
      );
      await entry.value.seek(Duration(milliseconds: localMs));
    }
  }

  Future<void> _disposeAllPlayers() async {
    _driftTimer?.cancel();
    _referenceTrackId = null;
    await _referencePositionSubscription?.cancel();
    _referencePositionSubscription = null;
    for (final player in _playersByTrackId.values) {
      await player.dispose();
    }
    _playersByTrackId.clear();
    _startDelayMsByTrackId.clear();
    _baseGainByTrackId.clear();
    _mutedByTrackId.clear();
    _volumeByTrackId.clear();
    _soloExemptTrackIds.clear();
    _fileDurationMsByTrackId.clear();
    _soloTrackId = null;
  }

  /// Releases every track's `AudioPlayer`. Not part of [AudioPlaybackEngine]
  /// — called by the engine's owner (`audioPlaybackEngineProvider`) when
  /// the engine itself is being torn down, not on every song change.
  Future<void> dispose() async {
    await _disposeAllPlayers();
    await _positionMsController.close();
  }
}
