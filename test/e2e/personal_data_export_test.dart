// End-to-end flow for "Exportar meus dados" (PKG-30..33).
//
// Real pieces: `CantaeApp`, the drift profile, rehearsal and song
// repositories on one in-memory database, and the personal data exporter
// writing to a temporary folder. Replaced: the share sheet (keeps a copy
// of the file), the photo store and the space reader (need a device).
//
// What can go wrong: the action is missing from Seus dados; the file has
// the wrong name, or misses the profile, the preferences or a rehearsal;
// the device id, the photo or a path leaks into it.
//
// Artifact: every check prints a `[mydata-e2e] ...` line.
import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/package/personal_data_exporter.dart';
import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/personal_data_export_notifier.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/rehearsal_providers.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../fixtures/package_phones.dart';
import '../fixtures/profile_fakes.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[mydata-e2e] $line');
}

const _deviceId = 'ana-device-7f3a9c';
const _photo = 'perfil-ana-souza.jpg';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Ana Souza with 2 rehearsals exports her data from Seus dados and the '
      'file holds her profile and history, not the device id or the photo',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final root = Directory.systemTemp.createTempSync('cantae_e2e_mydata');
    addTearDown(() => root.deleteSync(recursive: true));
    final temp = Directory(p.join(root.path, 'tmp'))..createSync();
    final sharer =
        CapturingSharer(Directory(p.join(root.path, 'outbox'))..createSync());

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final profiles = DriftLocalProfileRepository(db, newId: () => _deviceId);
    final ave = aveVerum(Directory(p.join(root.path, 'library')));
    final profile = (await tester.runAsync(() async {
      await profiles.saveProfile(
        displayName: 'Ana Souza',
        defaultNaipe: Naipe.contralto,
        photoFile: _photo,
      );
      await profiles.saveShowNameInRooms(false);
      return (await profiles.saveThemeChoice(ThemeChoice.dark))
          .when(success: (p) => p, failure: (f) => fail(f.code));
    }))!;

    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      localProfileRepositoryProvider.overrideWithValue(profiles),
      initialProfileProvider.overrideWithValue(profile),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
      personalDataExporterProvider.overrideWith(
        (ref) => PersonalDataExporter(
          profiles: ref.watch(localProfileRepositoryProvider),
          rehearsals: ref.watch(rehearsalRepositoryProvider),
          songs: ref.watch(songRepositoryProvider),
          resolveTemp: () async => temp,
        ),
      ),
      fileSharerProvider.overrideWithValue(sharer),
    ]);
    addTearDown(container.dispose);

    // "Ave Verum", rehearsed twice: solo, then in a room as Cantor.
    await tester.runAsync(() async {
      await container.read(songRepositoryProvider).save(ave.song);
      final rehearsals = container.read(rehearsalRepositoryProvider);
      await rehearsals.add(RehearsalLog(
        id: 'log-1',
        songId: ave.song.id,
        startedAt: DateTime.utc(2026, 11, 25, 22, 40),
        endedAt: DateTime.utc(2026, 11, 25, 22, 52, 30),
        durationMs: 750000,
        mode: RehearsalMode.solo,
        maxParticipants: 1,
        loopCount: 8,
      ));
      await rehearsals.add(RehearsalLog(
        id: 'log-2',
        songId: ave.song.id,
        startedAt: DateTime.utc(2026, 12, 2, 23),
        endedAt: DateTime.utc(2026, 12, 2, 23, 30),
        durationMs: 1800000,
        mode: RehearsalMode.room,
        localRole: RehearsalRole.singer,
        maxParticipants: 6,
        loopCount: 0,
      ));
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
    await settlePackageE2e(tester, () => find.text('Ave Verum'));

    // Biblioteca → Perfil → Seus dados (PKG-30).
    await tapPackageE2e(tester, find.bySemanticsLabel('Perfil'));
    await settlePackageE2e(
        tester, () => find.byKey(ProfileScreen.yourDataRowKey));
    await tapPackageE2e(tester, find.byKey(ProfileScreen.yourDataRowKey));
    await settlePackageE2e(tester, () => find.text('Exportar meus dados'));
    expect(
      tester
          .widget<TonalButton>(
              find.widgetWithText(TonalButton, 'Exportar meus dados'))
          .positive,
      isFalse,
    );
    _step('Seus dados shows the secondary "Exportar meus dados"');

    await tapPackageE2e(tester, find.text('Exportar meus dados'));
    for (var i = 0; i < 300 && sharer.shared.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await settlePackageE2e(tester, () => find.text('Exportar meus dados'));

    // PKG-31: today's file name.
    expect(sharer.shared, hasLength(1));
    final file = sharer.shared.single;
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(p.basename(file.path),
        'cantae-meus-dados-${now.year}-${two(now.month)}-${two(now.day)}.json');
    _step('shared ${p.basename(file.path)} (${file.lengthSync()} B)');

    // PKG-32: profile, preferences and every rehearsal.
    final text = file.readAsStringSync();
    final json = jsonDecode(text) as Map<String, Object?>;
    expect(json['profile'], {
      'displayName': 'Ana Souza',
      'defaultNaipe': 'contralto',
      'showNameInRooms': false,
      'theme': 'dark',
    });
    final rehearsals = (json['rehearsals']! as List).cast<Map>();
    expect(rehearsals, hasLength(2));
    final byStart = {for (final r in rehearsals) r['startedAt']: r};
    expect(byStart['2026-11-25T22:40:00.000Z'], {
      'song': 'Ave Verum',
      'startedAt': '2026-11-25T22:40:00.000Z',
      'durationMs': 750000,
      'mode': 'solo',
      'role': null,
      'participants': 1,
      'loops': 8,
    });
    expect(byStart['2026-12-02T23:00:00.000Z'], {
      'song': 'Ave Verum',
      'startedAt': '2026-12-02T23:00:00.000Z',
      'durationMs': 1800000,
      'mode': 'room',
      'role': 'singer',
      'participants': 6,
      'loops': 0,
    });
    _step('profile: ${jsonEncode(json['profile'])}');
    for (final r in rehearsals) {
      _step('rehearsal: ${jsonEncode(r)}');
    }

    // PKG-33: no device id, photo or path.
    for (final secret in [
      _deviceId,
      _photo,
      'deviceId',
      'photo',
      root.path.replaceAll(r'\', r'\\'),
      '.mp3',
    ]) {
      expect(text.contains(secret), isFalse, reason: secret);
    }
    _step('file has no device id ($_deviceId), photo ($_photo) or path');

    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
  });
}
