// End-to-end flow for "Apagar perfil e tudo deste aparelho" (PRF-32, 33,
// 34, 37).
//
// Real pieces: `CantaeApp` (router, every screen and notifier), the drift
// database in memory, the real eraser and the real space reader on
// temporary "documents" and "temp" folders. For the active room: Ana's
// phone and Marina's phone on loopback TCP with the real handshake
// (`room_phones.dart`). Replaced: mDNS (one in-memory Wi‑Fi), the audio
// engine and the photo picker.
//
// What can go wrong: a row, a track, the photo or a temporary file
// survives; the app stays on Seus dados, or the old screens are still
// one "back" away; the onboarding comes back with the old device id, or
// the Biblioteca still lists the erased song; the erase runs while Ana is
// still in Marina's room, so Marina keeps her as a member.
//
// Artifact: every check prints an `[erase-e2e] ...` line.
import 'dart:io';

import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/data/repositories/drift_rehearsal_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/profile/local_data_eraser.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/files/file_storage_usage_reader.dart';
import 'package:cantae/infrastructure/files/local_data_eraser_impl.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:cantae/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:cantae/presentation/screens/privacy/your_data_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../fixtures/profile_fakes.dart';
import '../fixtures/room_fakes.dart';
import '../fixtures/room_phones.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[erase-e2e] $line');
}

/// The real eraser, noting whether a room was still open when it ran.
class _WatchedEraser implements LocalDataEraser {
  _WatchedEraser(this._inner, this._roomOpen);

  final LocalDataEraser _inner;
  final bool Function() _roomOpen;
  bool? roomOpenAtErase;

  @override
  Future<Result<Unit, StorageFailure>> eraseAll() {
    roomOpenAtErase = _roomOpen();
    return _inner.eraseAll();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Ana erases a phone with a song, tracks, lyrics, history and a photo, '
      'lands on step 1 with no way back and starts over as a new device',
      (tester) async {
    _bigScreen(tester);
    final semantics = tester.ensureSemantics();

    final root = Directory.systemTemp.createTempSync('erase_e2e_');
    addTearDown(() => root.deleteSync(recursive: true));
    final docs = Directory(p.join(root.path, 'docs'))..createSync();
    final temp = Directory(p.join(root.path, 'tmp'))..createSync();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // What Ana's phone holds: a song with tracks and lyrics, a rehearsal,
    // a profile with a photo and two leftovers in temp.
    final song = aveVerumIn(docs);
    final photo = File(p.join(docs.path, 'profile', 'photo-1.png'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(2048, 7));
    File(p.join(temp.path, 'cut.part')).writeAsBytesSync([1, 2, 3]);
    File(p.join(temp.path, 'picker', 'ana.png'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([4, 5, 6]);
    final profiles = DriftLocalProfileRepository(db);
    final before = (await tester.runAsync(() async {
      await DriftSongRepository(db).save(song);
      await DriftRehearsalRepository(db).add(RehearsalLog(
        id: 'log-1',
        songId: song.id,
        startedAt: DateTime(2026, 12, 1, 19),
        endedAt: DateTime(2026, 12, 1, 19, 30),
        durationMs: 1200000,
        mode: RehearsalMode.solo,
        maxParticipants: 1,
        loopCount: 2,
      ));
      return profiles.saveProfile(
        displayName: 'Ana Souza',
        photoFile: p.basename(photo.path),
      );
    }))!
        .when(success: (p) => p, failure: (f) => fail(f.code));
    final rowsBefore = await _rows(tester, db);
    _step('seeded: device ${before.deviceId}, rows $rowsBefore, files '
        '${_files(docs)} + temp ${_files(temp)}');
    expect(rowsBefore['songs'], 1);
    expect(rowsBefore['song_tracks'], 3);
    expect(rowsBefore['lyric_lines'], 2);
    expect(rowsBefore['rehearsal_logs'], 1);

    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FileStorageUsageReader(
        documents: () async => docs,
        temporary: () async => temp,
      )),
      localDataEraserProvider.overrideWithValue(DriftFileLocalDataEraser(
        db,
        documents: () async => docs,
        temporary: () async => temp,
      )),
      initialProfileProvider.overrideWithValue(before),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
    await _settle(tester, () => find.text('Ave Verum Corpus'));
    _step('Biblioteca lists "Ave Verum Corpus"');

    await _openYourData(tester);
    await _settle(tester, () => find.text('Espaço usado'));
    _step('Seus dados measured the space: '
        '${find.textContaining(' MB').evaluate().length} MB figures shown');

    await _eraseWithBothConfirmations(tester);

    // PRF-33: step 1, nothing to go back to.
    await _settle(tester, () => find.text('Passo 1 de 3'));
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(YourDataScreen), findsNothing);
    final router = container.read(routerProvider);
    expect(router.canPop(), isFalse);
    router.goNamed('your-data');
    await tester.pump();
    await tester.pump();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(YourDataScreen), findsNothing);
    _step('erase done → onboarding "Passo 1 de 3"; canPop=${router.canPop()}; '
        'going to Seus dados lands on the onboarding again');

    // PRF-32: every row, the library, the photo and temp are gone.
    final rowsAfter = await _rows(tester, db);
    final leftRows = {
      for (final e in rowsAfter.entries)
        if (e.value > 0) e.key: e.value,
    };
    // Only the new profile row the reload created.
    expect(leftRows, {'local_profile': 1});
    expect(Directory(p.join(docs.path, 'library')).existsSync(), isFalse);
    expect(Directory(p.join(docs.path, 'profile')).existsSync(), isFalse);
    expect(photo.existsSync(), isFalse);
    expect(temp.listSync(), isEmpty);
    _step('rows left $leftRows; docs ${_files(docs)}; temp ${_files(temp)}');

    // PRF-34: a new device and an empty Biblioteca after the onboarding.
    await _onboard(tester, 'Bruno Lima');
    await _settle(tester, () => find.text('Nenhuma música ainda'));
    expect(find.text('Ave Verum Corpus'), findsNothing);
    final after = (await tester.runAsync(() => profiles.load()))!
        .when(success: (p) => p, failure: (f) => fail(f.code));
    expect(after.displayName, 'Bruno Lima');
    expect(after.photoFile, isNull);
    expect(after.deviceId, isNot(before.deviceId));
    _step('onboarding as "${after.displayName}" → empty Biblioteca; device '
        '${before.deviceId} → ${after.deviceId}');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
  });

  testWidgets(
      'Ana erases while she is in Marina\'s room: she leaves the room '
      'first, then the data goes', (tester) async {
    _bigScreen(tester);
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('erase_room_e2e_');
    final docs = Directory(p.join(tmp.path, 'ana-docs'))..createSync();
    final temp = Directory(p.join(tmp.path, 'ana-tmp'))..createSync();

    late RoomPhone marina;
    late RoomPhone ana;
    late _WatchedEraser eraser;
    late LocalProfile before;
    await tester.runAsync(() async {
      marina = await RoomPhone.start(bus, 'marina', tmp);
      ana = await RoomPhone.start(bus, 'ana', tmp, overrides: [
        // Ana's own profile lives in her database, so the erase clears it.
        localProfileRepositoryProvider.overrideWith(
          (ref) => DriftLocalProfileRepository(ref.watch(appDatabaseProvider)),
        ),
        profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
        storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
        localDataEraserProvider.overrideWith((ref) => eraser = _WatchedEraser(
              DriftFileLocalDataEraser(
                ref.watch(appDatabaseProvider),
                documents: () async => docs,
                temporary: () async => temp,
              ),
              () => ana.room != null,
            )),
        initialProfileProvider.overrideWith((ref) => before),
      ]);
      before = (await ana.container
              .read(localProfileRepositoryProvider)
              .saveDisplayName('Ana'))
          .when(success: (p) => p, failure: (f) => fail(f.code));
      await marina.host();
      await ana.joinRoom(marina, 'Ana');
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await ana.dispose();
        await marina.dispose();
        await bus.close();
        await deleteSoon(tmp);
      });
    });
    List<ParticipantSession> connected() =>
        marina.room!.controller.currentSnapshot!.participants
            .where((p) => p.state == ParticipantState.connected)
            .toList();
    expect(ana.room, isNotNull);
    expect(connected().map((p) => p.displayName), ['Ana']);
    _step('Ana joined Marina\'s room; Marina sees connected '
        '${connected().map((p) => p.displayName)}');

    await tester.pumpWidget(UncontrolledProviderScope(
      container: ana.container,
      child: const CantaeApp(),
    ));
    await _settle(tester, () => find.byType(LibraryScreen));
    await _openYourData(tester);
    await _eraseWithBothConfirmations(tester);
    await _settle(tester, () => find.text('Passo 1 de 3'));

    // PRF-37: out of the room before a single row went.
    expect(eraser.roomOpenAtErase, isFalse);
    expect(ana.room, isNull);
    await _until(tester, () => connected().isEmpty);
    final profile = (await tester.runAsync(
      () => ana.container.read(localProfileRepositoryProvider).load(),
    ))!
        .when(success: (p) => p, failure: (f) => fail(f.code));
    expect(profile.displayName, isNull);
    expect(profile.deviceId, isNot(before.deviceId));
    _step('erase → room open when the eraser ran: ${eraser.roomOpenAtErase}; '
        'Ana\'s room ${ana.room}; Marina sees connected '
        '${connected().map((p) => p.displayName)}; onboarding step 1 with '
        'device ${before.deviceId} → ${profile.deviceId}');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'a folder that will not go fails the first erase; Ana stays on Seus '
      'dados, tries again and lands on step 1 (PRF-35, PRF-36)',
      (tester) async {
    _bigScreen(tester);
    final root = Directory.systemTemp.createTempSync('erase_retry_e2e_');
    addTearDown(() => root.deleteSync(recursive: true));
    final docs = Directory(p.join(root.path, 'docs'))..createSync();
    final temp = Directory(p.join(root.path, 'tmp'))..createSync();
    final library = Directory(p.join(docs.path, 'library'));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final song = aveVerumIn(docs);
    final before = (await tester.runAsync(() async {
      await DriftSongRepository(db).save(song);
      return DriftLocalProfileRepository(db).saveDisplayName('Ana Souza');
    }))!
        .when(success: (p) => p, failure: (f) => fail(f.code));

    // The library folder is busy once (a file still open), then goes.
    var refusals = 1;
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
      localDataEraserProvider.overrideWithValue(DriftFileLocalDataEraser(
        db,
        documents: () async => docs,
        temporary: () async => temp,
        deleteFolder: (dir) async {
          if (refusals > 0) {
            refusals--;
            throw FileSystemException('busy', dir.path);
          }
          await dir.delete(recursive: true);
        },
      )),
      initialProfileProvider.overrideWithValue(before),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
    await _settle(tester, () => find.byType(LibraryScreen));
    await _openYourData(tester);

    await _eraseWithBothConfirmations(tester);
    await _settle(
        tester, () => find.text('Não deu para apagar tudo. Tente de novo.'));
    expect(find.byType(YourDataScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Apagar perfil e tudo deste aparelho'), findsOneWidget);
    expect(library.existsSync(), isTrue);
    _step('first erase: library folder refused → toast "Não deu para '
        'apagar tudo. Tente de novo.", still on Seus dados, library/ left');

    await tester.pump(const Duration(seconds: 3)); // the toast leaves
    await _eraseWithBothConfirmations(tester);
    await _settle(tester, () => find.text('Passo 1 de 3'));
    expect(find.byType(YourDataScreen), findsNothing);
    expect(container.read(routerProvider).canPop(), isFalse);
    expect(library.existsSync(), isFalse);
    expect((await _rows(tester, db))['songs'], 0);
    _step('retry → onboarding "Passo 1 de 3"; canPop='
        '${container.read(routerProvider).canPop()}; library/ exists='
        '${library.existsSync()}');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Ana erases while she hosts a room with Marina in it: the room ends '
      'first and Marina is told the Mestre ended it (PRF-37)', (tester) async {
    _bigScreen(tester);
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('erase_host_e2e_');
    final docs = Directory(p.join(tmp.path, 'ana-docs'))..createSync();
    final temp = Directory(p.join(tmp.path, 'ana-tmp'))..createSync();

    late RoomPhone marina;
    late RoomPhone ana;
    late _WatchedEraser eraser;
    late LocalProfile before;
    await tester.runAsync(() async {
      marina = await RoomPhone.start(bus, 'marina', tmp);
      ana = await RoomPhone.start(bus, 'ana', tmp, overrides: [
        // Ana's own profile lives in her database, so the erase clears it.
        localProfileRepositoryProvider.overrideWith(
          (ref) => DriftLocalProfileRepository(ref.watch(appDatabaseProvider)),
        ),
        profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
        storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
        localDataEraserProvider.overrideWith((ref) => eraser = _WatchedEraser(
              DriftFileLocalDataEraser(
                ref.watch(appDatabaseProvider),
                documents: () async => docs,
                temporary: () async => temp,
              ),
              () => ana.room != null,
            )),
        initialProfileProvider.overrideWith((ref) => before),
      ]);
      before = (await ana.container
              .read(localProfileRepositoryProvider)
              .saveDisplayName('Ana'))
          .when(success: (p) => p, failure: (f) => fail(f.code));
      (await ana.rooms.host(masterName: 'Ana'))
          .when(success: (_) {}, failure: (f) => fail(f.code));
      await marina.joinRoom(ana, 'Marina');
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await ana.dispose();
        await marina.dispose();
        await bus.close();
        await deleteSoon(tmp);
      });
    });
    marina.container.listen(singerRoomProvider, (_, __) {});
    SingerRoomState atMarina() => marina.container.read(singerRoomProvider);
    expect(ana.room?.role, RoomRole.host);
    expect(atMarina().inRoom, isTrue);
    _step('Ana hosts; Marina is in her room (inRoom=${atMarina().inRoom})');

    await tester.pumpWidget(UncontrolledProviderScope(
      container: ana.container,
      child: const CantaeApp(),
    ));
    await _settle(tester, () => find.byType(LibraryScreen));
    await _openYourData(tester);
    await _eraseWithBothConfirmations(tester);
    await _settle(tester, () => find.text('Passo 1 de 3'));

    expect(eraser.roomOpenAtErase, isFalse);
    expect(ana.room, isNull);
    await _until(tester, () => atMarina().ended);
    expect(atMarina().endedText, 'O Mestre encerrou a sala.');
    _step('erase → room open when the eraser ran: ${eraser.roomOpenAtErase}; '
        'Ana\'s room ${ana.room}; Marina: ended=${atMarina().ended}, '
        '"${atMarina().endedText}"');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Biblioteca → Perfil → Seus dados.
Future<void> _openYourData(WidgetTester tester) async {
  await _tap(tester, find.bySemanticsLabel('Perfil'));
  await _settle(tester, () => find.byType(ProfileScreen));
  await _tap(tester, find.byKey(ProfileScreen.yourDataRowKey));
  await _settle(tester, () => find.byType(YourDataScreen));
}

/// The action, "Continuar", "APAGAR" typed, "Apagar definitivamente".
Future<void> _eraseWithBothConfirmations(WidgetTester tester) async {
  await _tap(tester, find.text('Apagar perfil e tudo deste aparelho'));
  await _settle(tester, () => find.text('Apagar tudo deste aparelho?'));
  await _tap(tester, find.text('Continuar'));
  await _settle(tester, () => find.text('Última confirmação'));
  await tester.enterText(find.byType(TextField).last, 'APAGAR');
  await tester.pump();
  await _tap(tester, find.text('Apagar definitivamente'));
  _step('both confirmations passed with "APAGAR" typed');
}

Future<void> _onboard(WidgetTester tester, String name) async {
  await _tap(tester, find.text('Continuar'));
  await _settle(tester, () => find.text('Passo 2 de 3'));
  await tester.enterText(
      find.widgetWithText(TextField, 'Nome de exibição'), name);
  await _tap(tester, find.text('Continuar'));
  await _settle(tester, () => find.text('Passo 3 de 3'));
  await _tap(tester, find.text('Começar'));
}

/// Row count of every table.
Future<Map<String, int>> _rows(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() async => {
          for (final t in db.allTables)
            t.actualTableName: (await db
                    .customSelect('SELECT COUNT(*) AS c FROM '
                        '${t.actualTableName}')
                    .getSingle())
                .read<int>('c'),
        }))!;

List<String> _files(Directory dir) => dir.existsSync()
    ? (dir
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => p.relative(f.path, from: dir.path).replaceAll('\\', '/'))
        .toList()
      ..sort())
    : const [];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pump();
  await tester.tap(finder.last);
  await tester.pump();
}

/// Lets real sockets, files and isolates run, pumping frames until
/// [finder] shows something.
Future<void> _settle(WidgetTester tester, Finder Function() finder) async {
  for (var i = 0; i < 300 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _until(WidgetTester tester, bool Function() test) async {
  for (var i = 0; i < 300 && !test(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(test(), isTrue);
}
