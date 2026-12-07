// Failure modes the notifier must handle (CLAUDE.md: failure-first):
// 1. The profile cannot be read at startup or on reload -> error state
//    (PRF-22), never a fake "no name" that would send the person to the
//    onboarding.
// 2. Saving the onboarding fails -> state unchanged, still not onboarded
//    (PRF-10).
// 3. Saving an edit fails -> state unchanged, the old photo is kept.
// 4. Saving the theme or "Meu nome" fails -> the shown value rolls back to
//    the saved one (design: error handling).
// 5. A replaced photo would linger on disk -> deleted after a saved edit
//    (PRF-43), never before.
// 6. The erase runs while a room is active -> the room closes first
//    (PRF-37).
// 7. The erase fails partway -> failure returned, the profile is not
//    reloaded, so the person stays on Seus dados (PRF-35).
// 8. A second tap while erasing -> no second erase (PRF-38).
// 9. Library data cached in providers after the erase -> invalidated
//    (design risk), then the profile reloads with no name and a new id
//    (PRF-33/34).
import 'dart:async';
import 'dart:io';

import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/profile/local_data_eraser.dart';
import 'package:cantae/domain/profile/profile_photo_files.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/infrastructure/files/local_data_eraser_impl.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';

class _FakePhotos implements ProfilePhotoFiles {
  final deleted = <String>[];

  @override
  Future<void> delete(String fileName) async => deleted.add(fileName);

  @override
  Future<Result<PickedPhoto?, StorageFailure>> pick() =>
      throw UnimplementedError();

  @override
  Future<String?> resolve(String fileName) => throw UnimplementedError();

  @override
  Future<Result<String, StorageFailure>> store(PickedPhoto photo) =>
      throw UnimplementedError();
}

class _FakeEraser implements LocalDataEraser {
  _FakeEraser(this.log);

  final List<String> log;
  Completer<Result<Unit, StorageFailure>>? gate;
  StorageFailure? failure;
  var calls = 0;

  @override
  Future<Result<Unit, StorageFailure>> eraseAll() async {
    calls++;
    log.add('erase');
    final g = gate;
    if (g != null) return g.future;
    final f = failure;
    return f == null ? const Result.success(Unit()) : Result.failure(f);
  }
}

class _CountingSongs extends Fake implements SongRepository {
  var reads = 0;

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async {
    reads++;
    return const Result.success([]);
  }
}

class _LoggingRoom extends FakeActiveRoomNotifier {
  _LoggingRoom(this.log) : super(inRoom: false);

  final List<String> log;

  @override
  Future<void> close() async => log.add('close-room');
}

class _BrokenRoom extends FakeActiveRoomNotifier {
  _BrokenRoom() : super(inRoom: false);

  @override
  Future<void> close() async => throw const SocketException('gone');
}

class _Harness {
  _Harness({
    LocalProfileRepository? repo,
    LocalDataEraser? eraser,
    List<Override> overrides = const [],
  }) : profiles = InMemoryLocalProfiles('device-1', displayName: 'Ana Souza') {
    this.eraser = _FakeEraser(log);
    container = ProviderContainer(overrides: [
      localProfileRepositoryProvider.overrideWithValue(repo ?? profiles),
      profilePhotoFilesProvider.overrideWithValue(photos),
      localDataEraserProvider.overrideWithValue(eraser ?? this.eraser),
      activeRoomProvider.overrideWith((ref) => _LoggingRoom(log)),
      songRepositoryProvider.overrideWithValue(songs),
      ...overrides,
    ]);
    addTearDown(container.dispose);
  }

  final InMemoryLocalProfiles profiles;
  final photos = _FakePhotos();
  final songs = _CountingSongs();
  final log = <String>[];
  late final _FakeEraser eraser;
  late final ProviderContainer container;

  ProfileNotifier get notifier => container.read(profileProvider.notifier);
  AsyncValue<LocalProfile> get state => container.read(profileProvider);

  Future<LocalProfile> loaded() async {
    container.read(profileProvider);
    await pumpEventQueue();
    return state.requireValue;
  }
}

void main() {
  group('ProfileNotifier load', () {
    test('loads the saved profile', () async {
      final h = _Harness();

      final profile = await h.loaded();

      expect(profile.deviceId, 'device-1');
      expect(profile.displayName, 'Ana Souza');
    });

    test('a read failure is an error state, not an empty profile (PRF-22)',
        () async {
      final h = _Harness();
      h.profiles.failure = StorageFailure(code: 'local_profile_read_failed');

      h.container.read(profileProvider);
      await pumpEventQueue();

      expect(h.state.hasError, isTrue);
      expect(h.state.hasValue, isFalse);
    });

    test('reload after a failure shows the profile ("Tentar de novo")',
        () async {
      final h = _Harness();
      h.profiles.failure = StorageFailure(code: 'local_profile_read_failed');
      h.container.read(profileProvider);
      await pumpEventQueue();

      h.profiles.failure = null;
      await h.notifier.reload();

      expect(h.state.requireValue.displayName, 'Ana Souza');
    });

    test('starts from the profile loaded before runApp, without loading',
        () async {
      final h = _Harness(overrides: [
        initialProfileProvider.overrideWithValue(const LocalProfile(
          deviceId: 'device-1',
          displayName: 'Ana',
          themeChoice: ThemeChoice.dark,
        )),
      ]);
      h.profiles.failure = StorageFailure(code: 'not-read');

      expect(h.state.requireValue.themeChoice, ThemeChoice.dark);
      await pumpEventQueue();
      expect(h.state.requireValue.themeChoice, ThemeChoice.dark);
    });
  });

  group('completeOnboarding (PRF-09/10)', () {
    test('saves name, naipe and the switch, and the profile is onboarded',
        () async {
      final h = _Harness();
      h.profiles.displayName = null;
      await h.loaded();

      final failure = await h.notifier.completeOnboarding(
        name: 'Ana Souza',
        naipe: Naipe.contralto,
        photoFile: 'photo-1.jpg',
        showName: false,
      );

      expect(failure, isNull);
      final p = h.state.requireValue;
      expect(p.onboarded, isTrue);
      expect(p.displayName, 'Ana Souza');
      expect(p.defaultNaipe, Naipe.contralto);
      expect(p.photoFile, 'photo-1.jpg');
      expect(p.showNameInRooms, isFalse);
      expect(h.profiles.displayName, 'Ana Souza');
      expect(h.profiles.showNameInRooms, isFalse);
    });

    test('a failed save keeps the state and returns the failure', () async {
      final h = _Harness();
      h.profiles.displayName = null;
      await h.loaded();
      h.profiles.failure = StorageFailure(code: 'local_profile_write_failed');

      final failure = await h.notifier.completeOnboarding(
        name: 'Ana Souza',
        naipe: null,
        photoFile: null,
        showName: true,
      );

      expect(failure?.code, 'local_profile_write_failed');
      expect(h.state.requireValue.onboarded, isFalse);
    });
  });

  group('saveEdit (PRF-15/43)', () {
    test('shows the new values and deletes the replaced photo', () async {
      final h = _Harness();
      h.profiles.photoFile = 'photo-old.jpg';
      await h.loaded();

      final failure = await h.notifier.saveEdit(
        name: 'Ana Lima',
        naipe: Naipe.tenor,
        photoFile: 'photo-new.jpg',
      );

      expect(failure, isNull);
      final p = h.state.requireValue;
      expect(p.displayName, 'Ana Lima');
      expect(p.defaultNaipe, Naipe.tenor);
      expect(p.photoFile, 'photo-new.jpg');
      expect(h.photos.deleted, ['photo-old.jpg']);
    });

    test('removing the photo deletes its file (PRF-42)', () async {
      final h = _Harness();
      h.profiles.photoFile = 'photo-old.jpg';
      await h.loaded();

      await h.notifier.saveEdit(name: 'Ana', naipe: null, photoFile: null);

      expect(h.state.requireValue.photoFile, isNull);
      expect(h.photos.deleted, ['photo-old.jpg']);
    });

    test('keeping the same photo deletes nothing', () async {
      final h = _Harness();
      h.profiles.photoFile = 'photo-old.jpg';
      await h.loaded();

      await h.notifier
          .saveEdit(name: 'Ana', naipe: null, photoFile: 'photo-old.jpg');

      expect(h.photos.deleted, isEmpty);
    });

    test('a failed save keeps the state and the old photo', () async {
      final h = _Harness();
      h.profiles.photoFile = 'photo-old.jpg';
      await h.loaded();
      h.profiles.failure = StorageFailure(code: 'local_profile_write_failed');

      final failure = await h.notifier
          .saveEdit(name: 'Ana Lima', naipe: null, photoFile: 'photo-new.jpg');

      expect(failure?.code, 'local_profile_write_failed');
      expect(h.state.requireValue.displayName, 'Ana Souza');
      expect(h.state.requireValue.photoFile, 'photo-old.jpg');
      expect(h.photos.deleted, isEmpty);
    });
  });

  group('setTheme (PRF-17)', () {
    test('applies the choice at once and saves it', () async {
      final h = _Harness();
      await h.loaded();

      final pending = h.notifier.setTheme(ThemeChoice.dark);
      expect(h.state.requireValue.themeChoice, ThemeChoice.dark);

      expect(await pending, isNull);
      expect(h.profiles.themeChoice, ThemeChoice.dark);
      expect(h.state.requireValue.themeChoice, ThemeChoice.dark);
    });

    test('a failed save rolls back to the saved theme', () async {
      final h = _Harness();
      await h.loaded();
      h.profiles.failure = StorageFailure(code: 'local_profile_write_failed');

      final failure = await h.notifier.setTheme(ThemeChoice.dark);

      expect(failure?.code, 'local_profile_write_failed');
      expect(h.state.requireValue.themeChoice, ThemeChoice.system);
      expect(h.state.requireValue.displayName, 'Ana Souza');
    });
  });

  group('setShowName (PRF-20)', () {
    test('saves the choice', () async {
      final h = _Harness();
      await h.loaded();

      expect(await h.notifier.setShowName(false), isNull);

      expect(h.state.requireValue.showNameInRooms, isFalse);
      expect(h.profiles.showNameInRooms, isFalse);
    });

    test('a failed save rolls back to the saved value', () async {
      final h = _Harness();
      await h.loaded();
      h.profiles.failure = StorageFailure(code: 'local_profile_write_failed');

      final failure = await h.notifier.setShowName(false);

      expect(failure?.code, 'local_profile_write_failed');
      expect(h.state.requireValue.showNameInRooms, isTrue);
    });
  });

  group('eraseEverything (PRF-32..38)', () {
    test('closes the room, erases, invalidates the library, then reloads',
        () async {
      final h = _Harness();
      await h.loaded();
      h.container.listen(songsProvider, (_, __) {});
      await pumpEventQueue();
      expect(h.songs.reads, 1);
      h.eraser.gate = Completer();

      final pending = h.notifier.eraseEverything();
      await pumpEventQueue();
      expect(h.log, ['close-room', 'erase']);
      expect(h.state.requireValue.onboarded, isTrue);
      h.profiles.displayName = null;
      h.eraser.gate!.complete(const Result.success(Unit()));

      expect(await pending, isNull);
      await pumpEventQueue();
      expect(h.songs.reads, 2);
      expect(h.state.requireValue.onboarded, isFalse);
    });

    test('a failed erase returns it and keeps the profile (PRF-35)', () async {
      final h = _Harness();
      await h.loaded();
      h.eraser.failure = StorageFailure(code: 'erase.files-failed');

      final failure = await h.notifier.eraseEverything();

      expect(failure?.code, 'erase.files-failed');
      expect(h.state.requireValue.displayName, 'Ana Souza');
    });

    test('a retry after a failure erases again (PRF-36)', () async {
      final h = _Harness();
      await h.loaded();
      h.eraser.failure = StorageFailure(code: 'erase.files-failed');
      await h.notifier.eraseEverything();

      h.eraser.failure = null;
      final failure = await h.notifier.eraseEverything();

      expect(failure, isNull);
      expect(h.eraser.calls, 2);
    });

    // Regression (phase 4 review): an error while leaving the room made
    // the erase fail with an exception instead of erasing.
    test('a room that fails to close does not block the erase (PRF-37)',
        () async {
      final h = _Harness(overrides: [
        activeRoomProvider.overrideWith((ref) => _BrokenRoom()),
      ]);
      await h.loaded();

      final failure = await h.notifier.eraseEverything();

      expect(failure, isNull);
      expect(h.eraser.calls, 1);
    });

    test('a second call while erasing does not erase twice (PRF-38)', () async {
      final h = _Harness();
      await h.loaded();
      h.eraser.gate = Completer();

      final first = h.notifier.eraseEverything();
      await pumpEventQueue();
      final second = h.notifier.eraseEverything();
      h.eraser.gate!.complete(const Result.success(Unit()));

      expect(await first, isNull);
      expect(await second, isNull);
      expect(h.eraser.calls, 1);
      expect(h.log.where((e) => e == 'close-room'), hasLength(1));
    });

    test('after a real erase: no name and a new device id (PRF-33/34)',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final docs = Directory.systemTemp.createTempSync('erase_docs');
      final temp = Directory.systemTemp.createTempSync('erase_temp');
      addTearDown(() {
        if (docs.existsSync()) docs.deleteSync(recursive: true);
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      });
      final repo = DriftLocalProfileRepository(db);
      await repo.saveDisplayName('Ana Souza');
      final container = _Harness(
        repo: repo,
        eraser: DriftFileLocalDataEraser(
          db,
          documents: () async => docs,
          temporary: () async => temp,
        ),
      ).container;
      container.read(profileProvider);
      await pumpEventQueue();
      final before = container.read(profileProvider).requireValue;
      expect(before.onboarded, isTrue);

      final failure =
          await container.read(profileProvider.notifier).eraseEverything();

      expect(failure, isNull);
      final after = container.read(profileProvider).requireValue;
      expect(after.onboarded, isFalse);
      expect(after.deviceId, isNot(before.deviceId));
    });
  });
}
