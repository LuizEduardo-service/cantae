import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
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
    required Future<Directory> Function() resolveTemp,
  })  : _archive = archive,
        _songs = songs,
        _resolveTemp = resolveTemp;

  final SongPackageArchive _archive;
  final SongRepository _songs;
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
