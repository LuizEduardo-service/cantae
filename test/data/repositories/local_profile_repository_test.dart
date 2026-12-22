import 'dart:io';

import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (ROOM-03, ROOM-48):
// - each load makes a new device id, so the master sees a new device every
//   time;
// - the device id changes when the app is opened again;
// - the room name is not kept, so the sheet asks again next time;
// - a database error escapes as an exception instead of a StorageFailure.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  LocalProfile profile(Result<LocalProfile, StorageFailure> r) =>
      r.when(success: (v) => v, failure: (f) => fail(f.code));

  test('two loads return the same device id and no name yet', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    final repo = DriftLocalProfileRepository(db, newId: () => 'id-${ids++}');

    final first = profile(await repo.load());
    final second = profile(await repo.load());

    expect(first.deviceId, 'id-0');
    expect(second.deviceId, 'id-0');
    expect(first.displayName, isNull);
  });

  test('the device id and the name survive reopening the database', () async {
    final dir = Directory.systemTemp.createTempSync('cantae_profile');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'cantae.db'));

    final db1 = AppDatabase(NativeDatabase(file));
    final repo1 = DriftLocalProfileRepository(db1, newId: () => 'first');
    final created = profile(await repo1.load());
    expect(
        profile(await repo1.saveDisplayName('Marina')).displayName, 'Marina');
    await db1.close();

    final db2 = AppDatabase(NativeDatabase(file));
    addTearDown(db2.close);
    final reopened = profile(
        await DriftLocalProfileRepository(db2, newId: () => 'x').load());

    expect(reopened.deviceId, created.deviceId);
    expect(reopened.displayName, 'Marina');
  });

  test('saving a name before any load still keeps one device id', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftLocalProfileRepository(db, newId: () => 'only');

    final saved = profile(await repo.saveDisplayName('Bruno'));
    final loaded = profile(await repo.load());

    expect(saved.deviceId, 'only');
    expect(loaded.deviceId, 'only');
    expect(loaded.displayName, 'Bruno');
  });

  test('a closed database fails with a StorageFailure', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftLocalProfileRepository(db);
    profile(await repo.load());
    await db.close();

    final code = (await repo.saveDisplayName('Ana'))
        .when(success: (_) => null, failure: (f) => f.code);

    expect(code, isNotNull);
    expect(code, isNotEmpty);
  });

  // Failure modes (PRF-09, PRF-11, PRF-15, PRF-18, PRF-20):
  // - a save overwrites columns it does not own (the theme resets when the
  //   name is saved, or the name is lost when the theme changes);
  // - a save returns the old profile instead of the saved one;
  // - the preferences are lost when the app opens again;
  // - a `custom` or unknown naipe text comes back as a default naipe;
  // - an unknown theme text breaks the load;
  // - a database error escapes as an exception, or with an unexpected code.
  group('profile preferences (schema v7)', () {
    test('a new profile has the defaults', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final loaded = profile(await DriftLocalProfileRepository(db).load());

      expect(loaded.photoFile, isNull);
      expect(loaded.defaultNaipe, isNull);
      expect(loaded.showNameInRooms, isTrue);
      expect(loaded.themeChoice, ThemeChoice.system);
      expect(loaded.onboarded, isFalse);
    });

    test('saveProfile writes name, naipe and photo only', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftLocalProfileRepository(db, newId: () => 'dev');
      profile(await repo.saveThemeChoice(ThemeChoice.dark));
      profile(await repo.saveShowNameInRooms(false));

      final saved = profile(await repo.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.contralto,
        photoFile: 'photo-1.png',
      ));

      expect(saved.deviceId, 'dev');
      expect(saved.displayName, 'Ana Souza');
      expect(saved.defaultNaipe, Naipe.contralto);
      // NAI-19: the new naipes are a valid default too.
      final baritone = profile(await repo.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.baritone,
        photoFile: 'photo-1.png',
      ));
      expect(baritone.defaultNaipe, Naipe.baritone);
      expect(profile(await repo.load()).defaultNaipe, Naipe.baritone);
      profile(await repo.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.contralto,
        photoFile: 'photo-1.png',
      ));
      expect(saved.photoFile, 'photo-1.png');
      expect(saved.onboarded, isTrue);
      expect(saved.themeChoice, ThemeChoice.dark);
      expect(saved.showNameInRooms, isFalse);
    });

    test('saveProfile with no naipe and no photo clears both', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftLocalProfileRepository(db);
      profile(await repo.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.tenor,
        photoFile: 'photo-1.png',
      ));

      final saved = profile(await repo.saveProfile(displayName: 'Ana'));

      expect(saved.displayName, 'Ana');
      expect(saved.defaultNaipe, isNull);
      expect(saved.photoFile, isNull);
    });

    test('saveShowNameInRooms and saveThemeChoice write only their column',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftLocalProfileRepository(db);
      profile(await repo.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.soprano,
        photoFile: 'photo-1.png',
      ));

      final hidden = profile(await repo.saveShowNameInRooms(false));
      expect(hidden.showNameInRooms, isFalse);
      expect(hidden.themeChoice, ThemeChoice.system);
      expect(hidden.displayName, 'Ana Souza');

      final light = profile(await repo.saveThemeChoice(ThemeChoice.light));
      expect(light.themeChoice, ThemeChoice.light);
      expect(light.showNameInRooms, isFalse);
      expect(light.displayName, 'Ana Souza');
      expect(light.defaultNaipe, Naipe.soprano);
      expect(light.photoFile, 'photo-1.png');

      final shown = profile(await repo.saveShowNameInRooms(true));
      expect(shown.showNameInRooms, isTrue);
      expect(shown.themeChoice, ThemeChoice.light);
    });

    test('the preferences survive a new repository on the same database',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final first = DriftLocalProfileRepository(db, newId: () => 'dev');
      profile(await first.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.bass,
        photoFile: 'photo-2.heic',
      ));
      profile(await first.saveShowNameInRooms(false));
      profile(await first.saveThemeChoice(ThemeChoice.dark));

      final reopened = profile(
          await DriftLocalProfileRepository(db, newId: () => 'x').load());

      expect(reopened.deviceId, 'dev');
      expect(reopened.displayName, 'Ana Souza');
      expect(reopened.defaultNaipe, Naipe.bass);
      expect(reopened.photoFile, 'photo-2.heic');
      expect(reopened.showNameInRooms, isFalse);
      expect(reopened.themeChoice, ThemeChoice.dark);
    });

    test('a custom or unknown naipe and an unknown theme read as defaults',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftLocalProfileRepository(db);
      profile(await repo.load());

      for (final text in ['custom', 'alto']) {
        await db.customStatement(
          "UPDATE local_profile SET default_naipe = '$text', "
          "theme_choice = 'sepia'",
        );
        final loaded = profile(await repo.load());
        expect(loaded.defaultNaipe, isNull, reason: text);
        expect(loaded.themeChoice, ThemeChoice.system, reason: text);
      }
    });

    test('each save on a closed database fails with local_profile_save_failed',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftLocalProfileRepository(db);
      profile(await repo.load());
      await db.close();

      String? code(Result<LocalProfile, StorageFailure> r) =>
          r.when(success: (_) => null, failure: (f) => f.code);

      expect(code(await repo.saveProfile(displayName: 'Ana')),
          'local_profile_save_failed');
      expect(code(await repo.saveShowNameInRooms(false)),
          'local_profile_save_failed');
      expect(code(await repo.saveThemeChoice(ThemeChoice.dark)),
          'local_profile_save_failed');
      expect(code(await repo.load()), 'local_profile_read_failed');
    });
  });
}
