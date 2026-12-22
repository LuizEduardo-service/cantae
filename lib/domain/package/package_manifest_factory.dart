import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

abstract final class PackageManifestFactory {
  /// The manifest of [song]'s pack, from the song fields and each track's
  /// hash and size. Carries no origin, last rehearsal, path or picked file
  /// name (PKG-05, PKG-06). Fails `package.no-tracks` with no track or
  /// playback (PKG-03), and `package.build-failed` when a track has no
  /// file info (PKG-04).
  static Result<RoomSongManifest, PackageFailure> fromSong(
    Song song,
    Map<String, ({String sha256, int size})> fileInfoByTrackId,
  ) {
    final sources = [
      ...song.tracks,
      if (song.playbackTrack != null) song.playbackTrack!,
    ];
    if (sources.isEmpty) {
      return Result.failure(PackageFailure(code: 'package.no-tracks'));
    }
    final tracks = <ManifestTrack>[];
    for (final track in sources) {
      final info = fileInfoByTrackId[track.id];
      if (info == null) {
        return Result.failure(PackageFailure(code: 'package.build-failed'));
      }
      tracks.add(_track(track, info));
    }
    return Result.success(RoomSongManifest(
      songId: song.id,
      songRevision: 0,
      name: song.name,
      author: song.author,
      version: song.version,
      tracks: tracks,
      lyrics: song.lyrics,
      tempo: ManifestTempo.fromSong(song),
    ));
  }

  static ManifestTrack _track(
    SongTrack track,
    ({String sha256, int size}) info,
  ) =>
      ManifestTrack(
        trackId: track.id,
        naipe: track.naipe,
        customNaipeName: track.customNaipe?.name,
        division: track.division,
        startDelayMs: track.startDelayMs,
        isPlayback: track.isPlayback,
        sha256: info.sha256,
        sizeBytes: info.size,
        extension: _extensionOf(track.filePath),
      );

  static String _extensionOf(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }
}
