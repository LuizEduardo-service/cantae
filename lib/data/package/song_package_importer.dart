import 'dart:io';

import 'package:cantae/data/library/device_naipes.dart';
import 'package:cantae/data/library/library_file_releaser.dart';
import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/library/track_file_inspector.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/manifest_planner.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/repositories/custom_naipe_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:path/path.dart' as p;

/// A pack checked whole and extracted to staging, waiting for the
/// person's choice. Nothing of it is in the library yet (PKG-16).
class StagedImport {
  final RoomSongManifest manifest;

  /// Extracted file of each track entry (`tracks/<sha256>.<ext>`).
  final Map<String, String> staged;

  /// The device's song with the pack's song id, or null.
  final Song? existing;
  final PackageArrival arrival;

  const StagedImport({
    required this.manifest,
    required this.staged,
    required this.existing,
    required this.arrival,
  });
}

/// Opens a `.cantae` into `<temp>/cantae-import/` and classifies it
/// against the library (PKG-12..17, PKG-20, PKG-28, PKG-29).
class SongPackageImporter {
  SongPackageImporter({
    required SongPackageArchive archive,
    required SongRepository songs,
    required CustomNaipeRepository customNaipes,
    required TrackFileImporter trackFiles,
    required LibraryFileReleaser releaser,
    required String Function() newId,
    required Future<Directory> Function() resolveTemp,
  })  : _archive = archive,
        _songs = songs,
        _customNaipes = customNaipes,
        _trackFiles = trackFiles,
        _releaser = releaser,
        _newId = newId,
        _resolveTemp = resolveTemp;

  final SongPackageArchive _archive;
  final SongRepository _songs;
  final CustomNaipeRepository _customNaipes;
  final TrackFileImporter _trackFiles;
  final LibraryFileReleaser _releaser;
  final String Function() _newId;
  final Future<Directory> Function() _resolveTemp;

  /// `package.corrupt` or `package.newer-version` when the pack is refused,
  /// `package.save-failed` when the library cannot be read. An identical
  /// pack needs nothing more, so its staging is cleaned here.
  Future<Result<StagedImport, PackageFailure>> open(String packagePath) async {
    final Directory staging;
    try {
      staging = await _staging();
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
    } on FileSystemException {
      return Result.failure(PackageFailure(code: 'package.save-failed'));
    }
    OpenedPackage? package;
    PackageFailure? refused;
    (await _archive.open(packagePath, staging.path))
        .when(success: (o) => package = o, failure: (f) => refused = f);
    if (refused != null) return Result.failure(refused!);
    final manifest = package!.manifest;

    final found = await _songs.getById(manifest.songId);
    final existing = found.when<Song?>(success: (s) => s, failure: (_) => null);
    final unreadable = found.when<bool>(
      success: (_) => false,
      failure: (f) => f is! NotFoundFailure,
    );
    if (unreadable) {
      await _clean();
      return Result.failure(PackageFailure(code: 'package.save-failed'));
    }
    final arrival = PackageConflictRule.classify(existing, manifest);
    if (arrival == PackageArrival.identical) await _clean();
    return Result.success(StagedImport(
      manifest: manifest,
      staged: package!.stagedPathByEntry,
      existing: existing,
      arrival: arrival,
    ));
  }

  /// Saves the staged pack with [choice] (null for a new song) and returns
  /// the id of the song now in the library. Tracks move into the
  /// content-addressed library, reusing identical files (PKG-19); the song
  /// is saved as created here (PKG-14, PKG-15). On any failure the files
  /// this import created are removed: `package.save-failed` (PKG-40). The
  /// staging is always cleaned.
  Future<Result<String, PackageFailure>> commit(
    StagedImport staged,
    PackageChoice? choice,
  ) async {
    final existing = staged.existing;
    final imported = <ImportedTrackFile>[];
    try {
      // A conflict with no choice keeps the library as it is.
      if (choice == PackageChoice.ignore ||
          (existing != null && choice == null)) {
        return Result.success(staged.manifest.songId);
      }
      final pathByTrackId = await _importTracks(staged, imported);
      final song = pathByTrackId == null
          ? null
          : await _songOf(staged.manifest, pathByTrackId, existing, choice);
      final saved = song == null ? null : await _songs.save(song);
      if (saved == null || saved.isFailure) return await _rollBack(imported);
      if (choice == PackageChoice.replace) {
        await _releaser.release([
          for (final t in existing!.tracks) t.filePath,
          if (existing.playbackTrack case final playback?) playback.filePath,
        ]);
      }
      return Result.success(song!.id);
    } catch (_) {
      return _rollBack(imported);
    } finally {
      await _clean();
    }
  }

  /// Library path of each manifest track, or null when a copy failed.
  /// [imported] collects every file moved in, for a rollback.
  Future<Map<String, String>?> _importTracks(
    StagedImport staged,
    List<ImportedTrackFile> imported,
  ) async {
    final pathByEntry = <String, String>{};
    final pathByTrackId = <String, String>{};
    for (final track in staged.manifest.tracks) {
      final entry = SongPackage.trackEntry(track);
      var path = pathByEntry[entry];
      if (path == null) {
        final result = await _trackFiles.import(InspectedTrackFile(
          sourcePath: staged.staged[entry]!,
          name: p.basename(entry),
          sizeBytes: track.sizeBytes,
          sha256: track.sha256,
          format: AudioFormat.values
              .firstWhere((f) => f.extension == track.extension),
        ));
        final file = result.when<ImportedTrackFile?>(
          success: (f) => f,
          failure: (_) => null,
        );
        if (file == null) return null;
        imported.add(file);
        path = pathByEntry[entry] = file.path;
      }
      pathByTrackId[track.trackId] = path;
    }
    return pathByTrackId;
  }

  /// The song to save: created here, with the device's custom naipes, as a
  /// copy for "Manter as duas" (PKG-25) or keeping the last rehearsal for
  /// "Substituir" (PKG-27). Null when it cannot be built.
  Future<Song?> _songOf(
    RoomSongManifest manifest,
    Map<String, String> pathByTrackId,
    Song? existing,
    PackageChoice? choice,
  ) async {
    final planned = ManifestPlanner.toSong(manifest, pathByTrackId)
        .when<Song?>(success: (s) => s, failure: (_) => null);
    final naipes = (await _customNaipes.getAll())
        .when<List<CustomNaipe>?>(success: (n) => n, failure: (_) => null);
    if (planned == null || naipes == null) return null;
    // Default origin: created on this device, editable (PKG-14, PKG-15).
    final song = withDeviceNaipes(
      Song(
        id: planned.id,
        name: planned.name,
        author: planned.author,
        version: planned.version,
        tracks: planned.tracks,
        lyrics: planned.lyrics,
        metronomeConfig: planned.metronomeConfig,
        playbackTrack: planned.playbackTrack,
        lastRehearsedAt:
            choice == PackageChoice.replace ? existing?.lastRehearsedAt : null,
      ),
      naipes,
    );
    return choice == PackageChoice.keepBoth
        ? PackageConflictRule.asCopy(song, _newId)
        : song;
  }

  Future<Result<String, PackageFailure>> _rollBack(
    List<ImportedTrackFile> imported,
  ) async {
    for (final file in imported) {
      await _trackFiles.discard(file);
    }
    return Result.failure(PackageFailure(code: 'package.save-failed'));
  }

  /// "Cancelar" or the sheet closed: nothing changes (PKG-28).
  Future<void> cancel(StagedImport staged) => _clean();

  Future<Directory> _staging() async =>
      Directory(p.join((await _resolveTemp()).path, 'cantae-import'));

  Future<void> _clean() async {
    try {
      final staging = await _staging();
      if (await staging.exists()) await staging.delete(recursive: true);
    } on FileSystemException {
      // Lives in the temp folder, which "Apagar tudo" also empties.
    }
  }
}
