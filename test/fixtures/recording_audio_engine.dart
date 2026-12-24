import 'dart:async';

import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';

/// An [AudioPlaybackEngine] that plays nothing and records every call with
/// its arguments, in order, as text: `load:<songId>`, `playAt:<epochMs>`,
/// `pause`, `stop`, `seekAllTo:<ms>`, `muted:<id>:<bool>`,
/// `solo:<id>:<bool>`, `volume:<id>:<v>`, `add:<id>`, `remove:<id>`,
/// `ducked:<bool>`, `delay:<id>:<ms>`. The test drives [durationMs] and the
/// position stream. Shared by the rehearsal-room tests.
class RecordingAudioEngine implements AudioPlaybackEngine {
  RecordingAudioEngine({this.duration});

  final calls = <String>[];

  /// Returned by [durationMs]. `null` = no song loaded yet.
  int? duration;

  /// Set by [loadSong]; the duration it reports once loaded.
  int? durationOnLoad;

  /// When set, [loadSong] throws it (an unreadable track).
  Object? loadError;

  /// When set, [addTrack] throws it (an unreadable click file).
  Object? addTrackError;

  Song? loadedSong;
  final volumes = <String, double>{};

  /// Tracks added with `exemptFromSolo: true`, and their files.
  final exemptFromSolo = <String>{};
  final addedFiles = <String, String>{};
  final _position = StreamController<int>.broadcast();

  void emitPosition(int ms) => _position.add(ms);

  /// Forgets the calls recorded so far.
  void clear() => calls.clear();

  Future<void> close() => _position.close();

  @override
  Future<void> loadSong(Song song) async {
    final error = loadError;
    if (error != null) throw error;
    loadedSong = song;
    duration = durationOnLoad ?? duration;
    calls.add('load:${song.id}');
  }

  @override
  Future<void> playAt(DateTime scheduledStart) async =>
      calls.add('playAt:${scheduledStart.millisecondsSinceEpoch}');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> seekAllTo(int timelineMs) async =>
      calls.add('seekAllTo:$timelineMs');

  @override
  Future<void> setTrackMuted(String trackId, bool muted) async =>
      calls.add('muted:$trackId:$muted');

  @override
  Future<void> setTrackSolo(String trackId, bool solo) async =>
      calls.add('solo:$trackId:$solo');

  @override
  Future<void> setTrackVolume(String trackId, double volume) async {
    volumes[trackId] = volume;
    calls.add('volume:$trackId:$volume');
  }

  @override
  Future<void> addTrack(SongTrack track, {bool exemptFromSolo = false}) async {
    final error = addTrackError;
    if (error != null) throw error;
    if (exemptFromSolo) this.exemptFromSolo.add(track.id);
    addedFiles[track.id] = track.filePath;
    calls.add('add:${track.id}');
  }

  @override
  Future<void> removeTrack(String trackId) async =>
      calls.add('remove:$trackId');

  @override
  Future<void> setDucked(bool ducked) async => calls.add('ducked:$ducked');

  @override
  Future<void> setTrackStartDelayMs(String trackId, int startDelayMs) async =>
      calls.add('delay:$trackId:$startDelayMs');

  @override
  int? get durationMs => duration;

  /// Returned by [trackDurationMs]; absent ids answer `null`.
  final Map<String, int> trackDurations = {};

  @override
  int? trackDurationMs(String trackId) => trackDurations[trackId];

  @override
  Stream<int> get positionMs => _position.stream;
}
