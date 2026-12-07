import 'dart:io';

import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/package/package_manifest_json.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/package/package_manifest_factory.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:path/path.dart' as p;

/// `<temp>/cantae-share/`, emptied: it holds only the file being shared
/// now, never the previous one (PKG-37).
Future<Directory> freshShareDir(
    Future<Directory> Function() resolveTemp) async {
  final dir = Directory(p.join((await resolveTemp()).path, 'cantae-share'));
  if (await dir.exists()) await dir.delete(recursive: true);
  return dir.create(recursive: true);
}

/// Builds the `.cantae` file of a song in the share folder (PKG-01..07).
class SongPackageExporter {
  SongPackageExporter({
    required SongPackageArchive archive,
    required Future<Directory> Function() resolveTemp,
    Future<String> Function(String path) hashFile = sha256OfFile,
  })  : _archive = archive,
        _resolveTemp = resolveTemp,
        _hashFile = hashFile;

  final SongPackageArchive _archive;
  final Future<Directory> Function() _resolveTemp;
  final Future<String> Function(String path) _hashFile;

  /// The pack's path, or `package.no-tracks` (PKG-03) or
  /// `package.build-failed` (PKG-04), with no partial file left.
  Future<Result<String, PackageFailure>> export(Song song) async {
    final sources = [
      ...song.tracks,
      if (song.playbackTrack != null) song.playbackTrack!,
    ];
    if (sources.isEmpty) {
      return Result.failure(PackageFailure(code: 'package.no-tracks'));
    }
    try {
      final dir = await freshShareDir(_resolveTemp);
      final info = <String, ({String sha256, int size})>{};
      for (final track in sources) {
        final path = track.filePath;
        info[track.id] =
            (sha256: await _hashFile(path), size: await File(path).length());
      }
      final pathById = {for (final t in sources) t.id: t.filePath};
      RoomSongManifest? manifest;
      PackageFailure? refused;
      PackageManifestFactory.fromSong(song, info)
          .when(success: (m) => manifest = m, failure: (f) => refused = f);
      if (refused != null) return Result.failure(refused!);

      final out = p.join(dir.path, SongPackage.fileName(song.name));
      final written = await _archive.write(
        out,
        PackageManifestJson.encode(manifest!),
        {
          for (final t in manifest!.tracks)
            SongPackage.trackEntry(t): pathById[t.trackId]!,
        },
      );
      return written.when<Result<String, PackageFailure>>(
        success: (_) => Result.success(out),
        failure: Result.failure,
      );
    } catch (_) {
      // A missing track file or a full disk (PKG-04).
      return Result.failure(PackageFailure(code: 'package.build-failed'));
    }
  }
}
