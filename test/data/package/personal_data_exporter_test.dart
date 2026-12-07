// Failure modes (written before the code, CLAUDE.md rule 3):
// PKG-31: the file is not named `cantae-meus-dados-AAAA-MM-DD.json` for
//         today, or is not written in the share folder.
// PKG-32: a profile field or a rehearsal field is missing, or the
//         rehearsal's song name is not resolved.
// PKG-33: the device id or the photo file name leaks into the file.
// PKG-37: the previous shared file stays in the share folder.
// PKG-34: a failed read throws, or still writes a file.

import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/package/personal_data_exporter.dart';
import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/data/repositories/drift_rehearsal_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/repositories/rehearsal_repository.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _deviceId = 'device-7f3a9c21';
const _photo = 'photo-ana-2026.png';

T _valueOf<T>(Result<T, Failure> r) =>
    r.when(success: (v) => v, failure: (f) => fail(f.code));

class _UnreadableRehearsals extends Fake implements RehearsalRepository {
  @override
  Future<Result<List<RehearsalLog>, StorageFailure>> getAll() async =>
      Result.failure(StorageFailure(code: 'rehearsal_read_failed'));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory temp;
  late AppDatabase db;
  late DriftLocalProfileRepository profiles;
  late DriftRehearsalRepository rehearsals;
  late DriftSongRepository songs;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('cantae_mydata');
    db = AppDatabase(NativeDatabase.memory());
    profiles = DriftLocalProfileRepository(db, newId: () => _deviceId);
    rehearsals = DriftRehearsalRepository(db);
    songs = DriftSongRepository(db);
    addTearDown(() async {
      await db.close();
      temp.deleteSync(recursive: true);
    });

    _valueOf(await profiles.saveProfile(
      displayName: 'Ana Souza',
      defaultNaipe: Naipe.contralto,
      photoFile: _photo,
    ));
    _valueOf(await profiles.saveShowNameInRooms(false));
    _valueOf(await profiles.saveThemeChoice(ThemeChoice.dark));
    _valueOf(await songs.save(
      const Song(id: 'song-ave', name: 'Ave Verum', author: 'W. A. Mozart'),
    ));
    _valueOf(await rehearsals.add(RehearsalLog(
      id: 'log-1',
      songId: 'song-ave',
      startedAt: DateTime.utc(2026, 12, 1, 19, 30),
      endedAt: DateTime.utc(2026, 12, 1, 19, 45),
      durationMs: 750000,
      mode: RehearsalMode.solo,
      maxParticipants: 1,
      loopCount: 8,
    )));
    _valueOf(await rehearsals.add(RehearsalLog(
      id: 'log-2',
      songId: 'song-ave',
      startedAt: DateTime.utc(2026, 12, 5, 20),
      endedAt: DateTime.utc(2026, 12, 5, 20, 40),
      durationMs: 2100000,
      mode: RehearsalMode.room,
      localRole: RehearsalRole.singer,
      maxParticipants: 6,
      loopCount: 2,
    )));
  });

  PersonalDataExporter exporter({RehearsalRepository? logs}) =>
      PersonalDataExporter(
        profiles: profiles,
        rehearsals: logs ?? rehearsals,
        songs: songs,
        resolveTemp: () async => temp,
        now: () => DateTime(2026, 12, 7, 19, 40),
      );

  Directory shareDir() => Directory(p.join(temp.path, 'cantae-share'));

  String pathOf(Result<String, PackageFailure> r) =>
      r.when(success: (v) => v, failure: (f) => fail(f.code));

  test('writes cantae-meus-dados-<today>.json in the share folder', () async {
    final path = pathOf(await exporter().export());

    expect(p.basename(path), 'cantae-meus-dados-2026-12-07.json');
    expect(p.dirname(path), shareDir().path);
    expect(File(path).existsSync(), isTrue);
  });

  test('the file holds every profile and rehearsal field', () async {
    final path = pathOf(await exporter().export());

    final json = jsonDecode(File(path).readAsStringSync()) as Map;
    expect(json['profile'], {
      'displayName': 'Ana Souza',
      'defaultNaipe': 'contralto',
      'showNameInRooms': false,
      'theme': 'dark',
    });
    expect(json['exportedAt'],
        DateTime(2026, 12, 7, 19, 40).toUtc().toIso8601String());
    expect(json['rehearsals'], [
      {
        'song': 'Ave Verum',
        'startedAt': '2026-12-05T20:00:00.000Z',
        'durationMs': 2100000,
        'mode': 'room',
        'role': 'singer',
        'participants': 6,
        'loops': 2,
      },
      {
        'song': 'Ave Verum',
        'startedAt': '2026-12-01T19:30:00.000Z',
        'durationMs': 750000,
        'mode': 'solo',
        'role': null,
        'participants': 1,
        'loops': 8,
      },
    ]);
  });

  test('the device id and the photo appear nowhere in the file bytes',
      () async {
    expect(_valueOf(await profiles.load()).deviceId, _deviceId);

    final path = pathOf(await exporter().export());

    final text = utf8.decode(File(path).readAsBytesSync());
    expect(text, isNot(contains(_deviceId)));
    expect(text, isNot(contains(_photo)));
    expect(text, isNot(contains('song-ave')));
    expect(text, isNot(contains('log-1')));
  });

  test('the previous shared file is deleted', () async {
    final previous = File(p.join(shareDir().path, 'Ave Verum.cantae'))
      ..createSync(recursive: true);

    pathOf(await exporter().export());

    expect(previous.existsSync(), isFalse);
    expect(shareDir().listSync().length, 1);
  });

  test('a failing repository fails and writes no file', () async {
    final result = await exporter(logs: _UnreadableRehearsals()).export();

    expect(result.isFailure, isTrue);
    final files = shareDir().existsSync()
        ? shareDir().listSync().where((e) => e.path.endsWith('.json'))
        : const <FileSystemEntity>[];
    expect(files, isEmpty);
  });
}
