import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/song_rules.dart';
import 'package:cantae/domain/rehearsal_room/manifest_planner.dart';
import 'package:cantae/domain/rehearsal_room/received_song_rule.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/repositories/custom_naipe_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';

/// Keeps the song received in a room on this device (REH-04/05/06) and
/// gives the [Song] the engine loads: always the master's version.
class ReceivedSongStore {
  ReceivedSongStore({
    required SongRepository songs,
    required CustomNaipeRepository customNaipes,
  })  : _songs = songs,
        _customNaipes = customNaipes;

  final SongRepository _songs;
  final CustomNaipeRepository _customNaipes;

  /// [pathByTrackId] maps every manifest track to its file on this device.
  Future<Result<Song, Failure>> store(
    RoomSongManifest manifest,
    Map<String, String> pathByTrackId,
  ) async {
    final planned = ManifestPlanner.toSong(manifest, pathByTrackId);
    final received =
        planned.when<Song?>(success: (s) => s, failure: (_) => null);
    if (received == null) return planned;
    try {
      return await _keep(received);
    } on Object {
      // A database error is a storage failure, never an exception.
      return Result.failure(StorageFailure(code: 'received_song_save_failed'));
    }
  }

  Future<Result<Song, Failure>> _keep(Song received) async {
    final existing = await _songs.getById(received.id);
    final origin = existing.when<SongOrigin?>(
      success: (s) => s.origin,
      failure: (_) => null,
    );
    final lookupFailure = existing.when<Failure?>(
      success: (_) => null,
      failure: (f) => f is NotFoundFailure ? null : f,
    );
    if (lookupFailure != null) return Result.failure(lookupFailure);

    final deviceNaipes = await _customNaipes.getAll();
    final naipes = deviceNaipes.when<List<CustomNaipe>?>(
      success: (n) => n,
      failure: (_) => null,
    );
    if (naipes == null) {
      return Result.failure(StorageFailure(code: 'custom_naipe_read_failed'));
    }
    final song = _withDeviceNaipes(received, naipes);

    if (ReceivedSongRule.decide(origin) == ReceivedSongAction.keepLocal) {
      return Result.success(song);
    }
    final saved = await _songs.save(song);
    return saved.when(
      success: (_) => Result.success(song),
      failure: (f) => Result.failure(f),
    );
  }

  /// A received custom naipe matches the device's naipe with the same name
  /// key, so it is not stored twice (custom_naipes.name_key).
  Song _withDeviceNaipes(Song song, List<CustomNaipe> deviceNaipes) {
    final byKey = {for (final n in deviceNaipes) customNaipeNameKey(n.name): n};
    SongTrack map(SongTrack t) {
      final received = t.customNaipe;
      final local =
          received == null ? null : byKey[customNaipeNameKey(received.name)];
      if (local == null) return t;
      return SongTrack(
        id: t.id,
        filePath: t.filePath,
        naipe: t.naipe,
        startDelayMs: t.startDelayMs,
        isPlayback: t.isPlayback,
        customNaipe: local,
        fileName: t.fileName,
        fileSizeBytes: t.fileSizeBytes,
      );
    }

    final playback = song.playbackTrack;
    return Song(
      id: song.id,
      name: song.name,
      author: song.author,
      version: song.version,
      tracks: song.tracks.map(map).toList(),
      lyrics: song.lyrics,
      metronomeConfig: song.metronomeConfig,
      playbackTrack: playback == null ? null : map(playback),
      origin: song.origin,
      lastRehearsedAt: song.lastRehearsedAt,
    );
  }
}
