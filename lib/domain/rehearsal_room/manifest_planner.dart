import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/song_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

abstract final class ManifestPlanner {
  /// Ids of the tracks whose file is not on the device yet, in manifest
  /// order. Tracks sharing a hash are requested once (REH-02, REH-10).
  static List<String> missingTrackIds(
    RoomSongManifest manifest,
    Set<String> hashesOnDevice,
  ) {
    final wanted = <String>{};
    return [
      for (final track in manifest.tracks)
        if (!hashesOnDevice.contains(track.sha256) && wanted.add(track.sha256))
          track.trackId,
    ];
  }

  /// The received song, with each track pointing at its local file
  /// (REH-04). Fails with `room.track-missing` when a track has no path.
  static Result<Song, RoomFailure> toSong(
    RoomSongManifest manifest,
    Map<String, String> pathByTrackId,
  ) {
    final tracks = <SongTrack>[];
    SongTrack? playback;
    for (final entry in manifest.tracks) {
      final path = pathByTrackId[entry.trackId];
      if (path == null || path.isEmpty) {
        return Result.failure(RoomFailure(code: 'room.track-missing'));
      }
      final track = _toTrack(entry, path);
      if (track.isPlayback) {
        playback = track;
      } else {
        tracks.add(track);
      }
    }
    return Result.success(Song(
      id: manifest.songId,
      name: manifest.name,
      author: manifest.author,
      version: manifest.version,
      tracks: tracks,
      lyrics: manifest.lyrics,
      metronomeConfig: _configOf(manifest.tempo),
      playbackTrack: playback,
      origin: SongOrigin.received,
    ));
  }

  /// The master's tempo, off when the song opens here: "ligar ao abrir" is
  /// the master's choice (CTL-13).
  static MetronomeConfig? _configOf(ManifestTempo? tempo) => tempo == null
      ? null
      : MetronomeConfig(
          bpm: tempo.bpm,
          beatsPerMeasure: tempo.beatsPerMeasure,
          downbeatAccent: tempo.downbeatAccent,
        );

  static SongTrack _toTrack(ManifestTrack entry, String path) {
    final customName = entry.customNaipeName?.trim();
    return SongTrack(
      id: entry.trackId,
      filePath: path,
      naipe: entry.naipe,
      startDelayMs: entry.startDelayMs,
      isPlayback: entry.isPlayback,
      // The master's custom naipe id does not travel; the name key
      // identifies it on this device (custom_naipes.name_key).
      customNaipe: customName == null
          ? null
          : CustomNaipe(id: customNaipeNameKey(customName), name: customName),
      fileSizeBytes: entry.sizeBytes,
      division: entry.division,
    );
  }
}
