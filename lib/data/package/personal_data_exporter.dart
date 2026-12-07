import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/personal_data_export.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/domain/repositories/rehearsal_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:path/path.dart' as p;

/// Writes "Meus dados" (PKG-31..33) to the emptied share folder (PKG-37).
class PersonalDataExporter {
  PersonalDataExporter({
    required LocalProfileRepository profiles,
    required RehearsalRepository rehearsals,
    required SongRepository songs,
    required Future<Directory> Function() resolveTemp,
    DateTime Function() now = DateTime.now,
  })  : _profiles = profiles,
        _rehearsals = rehearsals,
        _songs = songs,
        _resolveTemp = resolveTemp,
        _now = now;

  final LocalProfileRepository _profiles;
  final RehearsalRepository _rehearsals;
  final SongRepository _songs;
  final Future<Directory> Function() _resolveTemp;
  final DateTime Function() _now;

  /// The file's path, or `package.build-failed` when a read or the write
  /// fails (PKG-34).
  Future<Result<String, PackageFailure>> export() async {
    final profile = (await _profiles.load())
        .when<LocalProfile?>(success: (v) => v, failure: (_) => null);
    final logs = (await _rehearsals.getAll())
        .when<List<RehearsalLog>?>(success: (v) => v, failure: (_) => null);
    final songs = (await _songs.getAll())
        .when<List<Song>?>(success: (v) => v, failure: (_) => null);
    if (profile == null || logs == null || songs == null) return _failed();
    final now = _now();
    final data = PersonalDataExport.build(
      profile,
      logs,
      {for (final s in songs) s.id: s.name},
      now,
    );
    try {
      final dir = await freshShareDir(_resolveTemp);
      final file = File(p.join(dir.path, PersonalDataExport.fileName(now)));
      await file
          .writeAsString(const JsonEncoder.withIndent('  ').convert(data));
      return Result.success(file.path);
    } on FileSystemException {
      return _failed();
    }
  }

  static Result<String, PackageFailure> _failed() =>
      Result.failure(PackageFailure(code: 'package.build-failed'));
}
