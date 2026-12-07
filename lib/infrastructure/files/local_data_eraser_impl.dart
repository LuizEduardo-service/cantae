import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/profile/local_data_eraser.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// [LocalDataEraser] (AD-021): every row of every table in one transaction,
/// then `<docs>/library`, `<docs>/profile` and the temp directory's
/// contents. The database file stays open, so the app keeps working.
class DriftFileLocalDataEraser implements LocalDataEraser {
  DriftFileLocalDataEraser(
    this._db, {
    Future<Directory> Function() documents = getApplicationDocumentsDirectory,
    Future<Directory> Function() temporary = getTemporaryDirectory,
    Future<void> Function(Directory dir)? deleteFolder,
  })  : _documents = documents,
        _temporary = temporary,
        _deleteFolder = deleteFolder ?? _deleteRecursively;

  final AppDatabase _db;
  final Future<Directory> Function() _documents;
  final Future<Directory> Function() _temporary;
  final Future<void> Function(Directory dir) _deleteFolder;

  static Future<void> _deleteRecursively(Directory dir) =>
      dir.delete(recursive: true);

  @override
  Future<Result<Unit, StorageFailure>> eraseAll() async {
    try {
      await _deleteRows();
    } catch (_) {
      return Result.failure(StorageFailure(code: 'erase.database-failed'));
    }
    return await _deleteFiles()
        ? const Result.success(Unit())
        : Result.failure(StorageFailure(code: 'erase.files-failed'));
  }

  Future<void> _deleteRows() async {
    // SQLite ignores this pragma inside a transaction, so it wraps it.
    await _db.customStatement('PRAGMA foreign_keys = OFF;');
    try {
      await _db.transaction(() async {
        for (final table in _db.allTables) {
          await _db.delete(table).go();
        }
      });
    } finally {
      await _db.customStatement('PRAGMA foreign_keys = ON;');
    }
    // Deleted rows stay readable in free pages until the file is rebuilt.
    await _db.customStatement('VACUUM;');
  }

  /// Tries every target, so one failure does not keep the rest; true when
  /// nothing is left.
  Future<bool> _deleteFiles() async {
    try {
      final docs = (await _documents()).path;
      final temp = await _temporary();
      final targets = <FileSystemEntity>[
        Directory(p.join(docs, 'library')),
        Directory(p.join(docs, 'profile')),
        if (await temp.exists()) ...await temp.list().toList(),
      ];
      var ok = true;
      for (final target in targets) {
        try {
          // A missing target counts as done (PRF-36).
          if (!await target.exists()) continue;
          target is Directory
              ? await _deleteFolder(target)
              : await target.delete();
        } catch (_) {
          ok = false;
        }
      }
      return ok;
    } catch (_) {
      return false;
    }
  }
}
