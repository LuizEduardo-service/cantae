import 'dart:io';

import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/files/local_data_eraser_impl.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (PRF-32, PRF-34..36, RNF-SEC-09):
// - a table keeps rows (a child table blocks the delete through its foreign
//   key, or a table added later is forgotten);
// - foreign keys stay off after the erase, so later deletes stop cascading;
// - the tracks, the photo or the temporary files survive;
// - the temp directory itself is removed, so later temp writes fail;
// - after the erase the old device id comes back instead of a new one;
// - a folder that cannot be deleted is reported as success, or the error
//   escapes as an exception;
// - a second run after a partial failure fails on what is already gone
//   instead of finishing the job;
// - erasing an app with nothing stored fails;
// - a database error is reported as success.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory docs;
  late Directory temp;
  late AppDatabase db;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('cantae_erase_docs');
    temp = Directory.systemTemp.createTempSync('cantae_erase_temp');
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await db.close();
      docs.deleteSync(recursive: true);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
  });

  void write(String path) {
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
  }

  Future<void> seed() async {
    await DriftLocalProfileRepository(db, newId: () => 'old-device')
        .saveDisplayName('Ana Souza');
    await db
        .customStatement('INSERT INTO songs (id, name, author, version) VALUES '
            "('ave-1', 'Ave Verum Corpus', 'Mozart', 'SATB')");
    await db.customStatement('INSERT INTO custom_naipes (id, name, name_key) '
        "VALUES ('n-solista', 'Solista', 'solista')");
    await db.customStatement(
        'INSERT INTO song_tracks (id, song_id, file_path, naipe, '
        'start_delay_ms, is_playback, custom_naipe_id) VALUES '
        "('t-1', 'ave-1', '/library/tracks/a.mp3', 'custom', 0, 0, "
        "'n-solista')");
    await db.customStatement('INSERT INTO lyric_lines (song_id, text) VALUES '
        "('ave-1', 'Ave verum corpus')");
    await db.customStatement(
        'INSERT INTO rehearsal_logs (id, song_id, started_at, ended_at, '
        'duration_ms, mode, max_participants, loop_count) VALUES '
        "('log-1', 'ave-1', 1764100800, 1764101700, 900000, 'solo', 1, 0)");
    write(p.join(docs.path, 'library', 'tracks', 'a.mp3'));
    write(p.join(docs.path, 'profile', 'photo-1.png'));
    write(p.join(temp.path, 'metronome_ave-1.wav'));
    write(p.join(temp.path, 'file_picker', 'tenor.mp3'));
  }

  Future<int> rowCount() async {
    var total = 0;
    for (final table in db.allTables) {
      total += (await db.select(table).get()).length;
    }
    return total;
  }

  DriftFileLocalDataEraser eraser({
    Future<void> Function(Directory dir)? deleteFolder,
  }) =>
      DriftFileLocalDataEraser(
        db,
        documents: () async => docs,
        temporary: () async => temp,
        deleteFolder: deleteFolder,
      );

  String? code(Result<Unit, StorageFailure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  test('empties every table and the app folders, keeping the temp dir',
      () async {
    await seed();
    expect(await rowCount(), greaterThan(0));

    expect(code(await eraser().eraseAll()), isNull);

    expect(await rowCount(), 0);
    expect(Directory(p.join(docs.path, 'library')).existsSync(), isFalse);
    expect(Directory(p.join(docs.path, 'profile')).existsSync(), isFalse);
    expect(temp.existsSync(), isTrue);
    expect(temp.listSync(), isEmpty);
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.data.values.single, 1);
  });

  test('the next load creates a different device id and no name', () async {
    await seed();
    await eraser().eraseAll();

    final profile = (await DriftLocalProfileRepository(
      db,
      newId: () => 'new-device',
    ).load())
        .when(success: (v) => v, failure: (f) => fail(f.code));

    expect(profile.deviceId, 'new-device');
    expect(profile.displayName, isNull);
    expect(profile.onboarded, isFalse);
  });

  test('a folder that cannot be deleted fails; a second run finishes',
      () async {
    await seed();
    final libraryPath = p.join(docs.path, 'library');

    final first = await eraser(
      deleteFolder: (dir) async {
        if (dir.path == libraryPath) {
          throw const FileSystemException('locked');
        }
        await dir.delete(recursive: true);
      },
    ).eraseAll();

    expect(code(first), 'erase.files-failed');
    expect(await rowCount(), 0);
    expect(Directory(libraryPath).existsSync(), isTrue);

    expect(code(await eraser().eraseAll()), isNull);
    expect(Directory(libraryPath).existsSync(), isFalse);
    expect(Directory(p.join(docs.path, 'profile')).existsSync(), isFalse);
    expect(temp.listSync(), isEmpty);
  });

  test('erasing an app with nothing stored succeeds', () async {
    expect(code(await eraser().eraseAll()), isNull);
    expect(await rowCount(), 0);
  });

  // Regression (phase 2 review): deleted rows stayed readable in the
  // database file's free pages, so the erased name and lyrics could be
  // recovered from the file.
  test('erased text does not stay readable in the database file', () async {
    final file = File(p.join(docs.path, 'cantae.sqlite'));
    final fileDb = AppDatabase(NativeDatabase(file));
    const secret = 'Segredo de Ana Souza';
    await DriftLocalProfileRepository(fileDb).saveDisplayName(secret);
    for (var i = 0; i < 200; i++) {
      await fileDb.customStatement(
          'INSERT INTO songs (id, name, author, version) VALUES '
          "('s-$i', '$secret $i', 'Mozart', 'SATB')");
    }

    final r = await DriftFileLocalDataEraser(
      fileDb,
      documents: () async => Directory(p.join(docs.path, 'none')),
      temporary: () async => temp,
    ).eraseAll();
    await fileDb.close();

    expect(code(r), isNull);
    final bytes = String.fromCharCodes(file.readAsBytesSync());
    expect(bytes.contains(secret), isFalse);
  });

  test('a database error fails with erase.database-failed', () async {
    await seed();
    await db.close();

    expect(code(await eraser().eraseAll()), 'erase.database-failed');
  });
}
