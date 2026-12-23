import 'dart:async';
import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/repositories/custom_naipe_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/domain/profile/local_data_eraser.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/package_import_notifier.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/room_create/room_create_screen.dart';
import 'package:cantae/presentation/screens/room_join/room_join_screen.dart';
import 'package:cantae/presentation/screens/room_master/master_room_screen.dart';
import 'package:cantae/presentation/screens/room_singer/singer_room_screen.dart';
import 'package:cantae/presentation/screens/coming_soon/coming_soon_screen.dart';
import 'package:cantae/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:cantae/presentation/screens/package_import/package_import_screen.dart';
import 'package:cantae/presentation/screens/rehearse/rehearse_screen.dart';
import 'package:cantae/presentation/screens/privacy/your_data_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_edit_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/screens/history/rehearsal_history_screen.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:cantae/presentation/screens/lyrics_editor/lyrics_editor_screen.dart';
import 'package:cantae/presentation/screens/solo_player/solo_player_screen.dart';
import 'package:cantae/presentation/screens/song_detail/song_detail_screen.dart';
import 'package:cantae/presentation/screens/song_editor/song_editor_screen.dart';
import 'package:cantae/presentation/screens/studio/studio_screen.dart';
import 'package:cantae/presentation/screens/track_align/track_align_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../fixtures/profile_fakes.dart';
import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/wifi_rooms.dart';

class _EmptySongRepository implements SongRepository {
  _EmptySongRepository([this.songs = const []]);

  final List<Song> songs;

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async =>
      Result.success(songs);

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) =>
      throw UnimplementedError();

  @override
  Future<Result<Song, Failure>> getById(String id) async {
    for (final song in songs) {
      if (song.id == id) return Result.success(song);
    }
    return Result.failure(NotFoundFailure(code: 'song_not_found'));
  }

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

/// A system chooser that stays open, so the screen stays on its route.
class _OpenChooser implements SongPackagePicker {
  @override
  Future<Result<PickedPackage?, PackageFailure>> pick() =>
      Completer<Result<PickedPackage?, PackageFailure>>().future;

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _NoCustomNaipes implements CustomNaipeRepository {
  @override
  Future<Result<List<CustomNaipe>, StorageFailure>> getAll() async =>
      const Result.success(<CustomNaipe>[]);
}

/// Without [profiles] the profile read fails as before this feature (no
/// path_provider in tests), which never redirects.
Future<GoRouter> _pumpRouter(
  WidgetTester tester, {
  InMemoryLocalProfiles? profiles,
  List<Override> overrides = const [],
  List<Song> songs = const [],
}) async {
  final container = ProviderContainer(
    overrides: [
      if (profiles != null)
        localProfileRepositoryProvider.overrideWithValue(profiles),
      ...overrides,
      songRepositoryProvider.overrideWithValue(_EmptySongRepository(songs)),
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
      customNaipeRepositoryProvider.overrideWithValue(_NoCustomNaipes()),
      // Not in a room; the Ensaiar tab searches this fake Wi‑Fi.
      activeRoomProvider.overrideWith((ref) => _OffWifi()),
      roomRehearsalsProvider.overrideWithValue(RoomRehearsals(
        engine: RecordingAudioEngine(),
        store: ReceivedSongStore(
          songs: _EmptySongRepository(),
          customNaipes: _NoCustomNaipes(),
        ),
        storageRoot: () async => throw UnimplementedError(),
      )),
    ],
  );
  addTearDown(container.dispose);
  _container = container;

  final router = container.read(routerProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

late ProviderContainer _container;

/// Erases by forgetting the name, as the real eraser empties the row.
class _NameEraser implements LocalDataEraser {
  _NameEraser(this.profiles);

  final InMemoryLocalProfiles profiles;

  @override
  Future<Result<Unit, StorageFailure>> eraseAll() async {
    profiles.displayName = null;
    return const Result.success(Unit());
  }
}

/// Not in a room, on a Wi‑Fi with no rooms, where hosting fails: no
/// screen here touches the network.
class _OffWifi extends WifiRooms {
  @override
  Future<Result<ActiveRoom, Failure>> host({
    required String masterName,
    String? songName,
    Song? song,
  }) async =>
      Result.failure(NetworkFailure(code: 'test.no-network'));
}

NavigationBar _bar(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar));

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// System back, as Android's back button sends it.
Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  // NAV-17, NAV-20, NAV-24: system back and "‹" go to the screen that
  // opened a second-level screen, also when it was opened directly.
  group('back from a second-level screen', () {
    InMemoryLocalProfiles named() =>
        InMemoryLocalProfiles('ana-phone', displayName: 'Ana');
    const ave = {'id': 'ave'};

    for (final (name, params, parent) in <(String, Map<String, String>, Type)>[
      ('song-detail', ave, LibraryScreen),
      ('track-upload', ave, SongDetailScreen),
      ('track-align', ave, SongDetailScreen),
      ('lyrics-editor', ave, SongDetailScreen),
      ('song-history', ave, SongDetailScreen),
      ('solo-player', ave, SongDetailScreen),
      ('studio', ave, SongDetailScreen),
      ('song-create', {}, LibraryScreen),
      ('package-import', {}, LibraryScreen),
      ('profile-edit', {}, ProfileScreen),
      ('your-data', {}, ProfileScreen),
      ('room-create', {}, RehearseScreen),
      ('room-join', {}, RehearseScreen),
    ]) {
      testWidgets('system back from $name shows $parent', (tester) async {
        final router = await _pumpRouter(tester, profiles: named());
        router.goNamed(name, pathParameters: params);
        await tester.pumpAndSettle();

        await _systemBack(tester);

        expect(find.byType(parent), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
      });
    }

    for (final name in ['room-create', 'room-join']) {
      testWidgets('"‹" on $name goes where system back goes (NAV-20)',
          (tester) async {
        final router = await _pumpRouter(tester, profiles: named());
        router.goNamed(name);
        await tester.pumpAndSettle();

        await tester.tap(find.byType(NavPill));
        await tester.pumpAndSettle();

        expect(find.byType(RehearseScreen), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
      });
    }

    testWidgets('Entrar em sala\'s "‹" names where it goes: Ensaiar (§6.8)',
        (tester) async {
      final router = await _pumpRouter(tester, profiles: named());
      router.goNamed('room-join');
      await tester.pumpAndSettle();

      expect(find.widgetWithText(NavPill, '‹ Ensaiar'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('Detalhe → Criar sala → back → back: the Biblioteca tab',
        (tester) async {
      final router = await _pumpRouter(tester, profiles: named(), songs: const [
        Song(id: 'ave', name: 'Ave Verum Corpus', author: 'Mozart'),
      ]);
      router.goNamed('song-detail', pathParameters: ave);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ensaiar em grupo'));
      await tester.pumpAndSettle();

      await _systemBack(tester);
      await _systemBack(tester);

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('Criar sala opened from the Detalhe goes back to it',
        (tester) async {
      final router = await _pumpRouter(tester, profiles: named(), songs: const [
        Song(id: 'ave', name: 'Ave Verum Corpus', author: 'Mozart'),
      ]);
      router.goNamed('song-detail', pathParameters: ave);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ensaiar em grupo'));
      await tester.pumpAndSettle();
      expect(find.byType(RoomCreateScreen), findsOneWidget);

      await _systemBack(tester);

      expect(find.byType(SongDetailScreen), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
    });
  });

  // NAV-01..07, NAV-18, NAV-19, NAV-22: the three tabs in the bottom bar.
  group('bottom bar', () {
    InMemoryLocalProfiles named() =>
        InMemoryLocalProfiles('ana-phone', displayName: 'Ana');

    testWidgets('opens on the Biblioteca tab, with the bar (NAV-07)',
        (tester) async {
      await _pumpRouter(tester, profiles: named());

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
    });

    testWidgets('each destination shows its tab root (NAV-02)', (tester) async {
      await _pumpRouter(tester, profiles: named());

      await _tapTab(tester, 'Perfil');
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 2);

      await _tapTab(tester, 'Ensaiar');
      expect(find.byType(RehearseScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 1);

      await _tapTab(tester, 'Biblioteca');
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
    });

    testWidgets('the Biblioteca search survives a trip to Perfil (NAV-03)',
        (tester) async {
      await _pumpRouter(tester, profiles: named(), songs: const [
        Song(id: 'ave', name: 'Ave Verum Corpus', author: 'Mozart'),
      ]);
      await tester.enterText(
          find.descendant(
              of: find.byType(LibraryScreen), matching: find.byType(TextField)),
          'ave');
      await tester.pumpAndSettle();

      await _tapTab(tester, 'Perfil');
      await _tapTab(tester, 'Biblioteca');

      final field = tester.widget<TextField>(find.descendant(
          of: find.byType(LibraryScreen), matching: find.byType(TextField)));
      expect(field.controller!.text, 'ave');
    });

    for (final (name, params, query) in [
      ('song-detail', {'id': 'abc'}, <String, String>{}),
      ('room-create', <String, String>{}, <String, String>{}),
      ('room-join', <String, String>{}, <String, String>{}),
      ('studio', {'id': 'abc'}, <String, String>{}),
      ('profile-edit', <String, String>{}, <String, String>{}),
    ]) {
      testWidgets('no bar on $name (NAV-05)', (tester) async {
        final router = await _pumpRouter(tester, profiles: named());

        router.goNamed(name, pathParameters: params, queryParameters: query);
        await tester.pump();
        await tester.pump();

        expect(find.byType(NavigationBar), findsNothing);
        // Lets Entrar em sala's search time run out before the test ends.
        await tester.pump(const Duration(minutes: 1));
      });
    }

    testWidgets('no bar on a room screen (NAV-05)', (tester) async {
      final router = await _pumpRouter(tester, profiles: named());

      router.goNamed('room-host');
      await tester.pump();

      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets(
        'no bar on the onboarding; after it, the Biblioteca tab '
        '(NAV-22)', (tester) async {
      await _pumpRouter(tester, profiles: InMemoryLocalProfiles('ana-phone'));
      expect(find.byType(NavigationBar), findsNothing);

      await _container.read(profileProvider.notifier).completeOnboarding(
            name: 'Ana Souza',
            naipe: null,
            photoFile: null,
            showName: true,
          );
      await tester.pumpAndSettle();

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
    });

    testWidgets(
        'the Ensaiar tab searches only while it shows: a screen over it '
        'stops the search, coming back starts it again (NAV-13)',
        (tester) async {
      final router = await _pumpRouter(tester, profiles: named());
      final wifi = _container.read(activeRoomProvider.notifier) as WifiRooms;
      await _tapTab(tester, 'Ensaiar');
      expect(wifi.wifi.hasListener, isTrue);

      router.goNamed('room-create');
      await tester.pumpAndSettle();
      expect(wifi.wifi.hasListener, isFalse);

      await _systemBack(tester);
      expect(find.byType(RehearseScreen), findsOneWidget);
      expect(wifi.wifi.hasListener, isTrue);

      await _tapTab(tester, 'Perfil');
      expect(wifi.wifi.hasListener, isFalse);
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets(
        'system back at the Ensaiar root opens the Biblioteca '
        '(NAV-18)', (tester) async {
      await _pumpRouter(tester, profiles: named());
      await _tapTab(tester, 'Ensaiar');

      await _systemBack(tester);

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
    });

    testWidgets(
        'system back at the Perfil root opens the Biblioteca '
        '(NAV-18)', (tester) async {
      await _pumpRouter(tester, profiles: named());
      await _tapTab(tester, 'Perfil');

      await _systemBack(tester);

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(_bar(tester).selectedIndex, 0);
    });

    testWidgets('system back at the Biblioteca root leaves the app (NAV-19)',
        (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await _pumpRouter(tester, profiles: named());

      await _systemBack(tester);

      expect(calls, contains('SystemNavigator.pop'));
    });
  });

  group('onboarding redirect (PRF-01/02/33)', () {
    testWidgets('no saved name: opens the onboarding, not the Biblioteca',
        (tester) async {
      await _pumpRouter(tester, profiles: InMemoryLocalProfiles('ana-phone'));

      expect(find.byType(LibraryScreen), findsNothing);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('no saved name: any route goes back to the onboarding',
        (tester) async {
      final router = await _pumpRouter(
        tester,
        profiles: InMemoryLocalProfiles('ana-phone'),
      );

      router.goNamed('room-join');
      await tester.pumpAndSettle();

      expect(find.byType(RoomJoinScreen), findsNothing);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('finishing the onboarding opens the Biblioteca',
        (tester) async {
      await _pumpRouter(tester, profiles: InMemoryLocalProfiles('ana-phone'));

      await _container.read(profileProvider.notifier).completeOnboarding(
            name: 'Ana Souza',
            naipe: null,
            photoFile: null,
            showName: true,
          );
      await tester.pumpAndSettle();

      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('with a saved name the onboarding sends to the Biblioteca',
        (tester) async {
      final router = await _pumpRouter(
        tester,
        profiles: InMemoryLocalProfiles('ana-phone', displayName: 'Ana'),
      );

      router.goNamed('onboarding');
      await tester.pumpAndSettle();

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
    });

    testWidgets('after the erase: step 1, with nothing to go back to',
        (tester) async {
      final profiles = InMemoryLocalProfiles('ana-phone', displayName: 'Ana');
      final router = await _pumpRouter(
        tester,
        profiles: profiles,
        overrides: [
          localDataEraserProvider.overrideWithValue(_NameEraser(profiles)),
        ],
      );
      router.goNamed('your-data');
      await tester.pumpAndSettle();

      await _container.read(profileProvider.notifier).eraseEverything();
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(router.canPop(), isFalse);
    });
  });

  group('AppRouter', () {
    testWidgets('"/" (library) renders LibraryScreen', (tester) async {
      await _pumpRouter(tester);

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.byType(ComingSoonScreen), findsNothing);
    });

    testWidgets('song-detail renders SongDetailScreen with the route id', (
      tester,
    ) async {
      final router = await _pumpRouter(tester);

      router.goNamed('song-detail', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(SongDetailScreen), findsOneWidget);
      expect(
        tester.widget<SongDetailScreen>(find.byType(SongDetailScreen)).songId,
        equals('abc'),
      );
    });

    testWidgets('room-create renders RoomCreateScreen with the song id',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('room-create', queryParameters: {'songId': 'ave'});
      await tester.pump();

      expect(
        tester.widget<RoomCreateScreen>(find.byType(RoomCreateScreen)).songId,
        'ave',
      );
    });

    testWidgets('room-join renders RoomJoinScreen', (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('room-join');
      await tester.pump();

      expect(find.byType(RoomJoinScreen), findsOneWidget);
    });

    // REH-58: the room routes open the real rooms, not the temporary ones.
    // With no room on this phone both go back to the Biblioteca.
    testWidgets('room-host renders the Sala do Mestre (REH-58)',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('room-host');
      await tester.pump();

      expect(find.byType(MasterRoomScreen), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('room-member renders the Tela do Cantor (REH-58)',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('room-member');
      await tester.pump();

      expect(find.byType(SingerRoomScreen), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('profile renders ProfileScreen', (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('profile');
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byType(ComingSoonScreen), findsNothing);
    });

    testWidgets('profile-edit and your-data render their screens',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('profile-edit');
      await tester.pumpAndSettle();
      expect(find.byType(ProfileEditScreen), findsOneWidget);

      router.goNamed('your-data');
      await tester.pumpAndSettle();
      expect(find.byType(YourDataScreen), findsOneWidget);
    });

    testWidgets('package-import renders PackageImportScreen', (tester) async {
      final router = await _pumpRouter(tester, overrides: [
        songPackagePickerProvider.overrideWithValue(_OpenChooser()),
      ]);

      router.goNamed('package-import');
      await tester.pumpAndSettle();

      expect(find.byType(PackageImportScreen), findsOneWidget);
    });

    testWidgets('track-align renders TrackAlignScreen with the route id', (
      tester,
    ) async {
      final router = await _pumpRouter(tester);

      router.goNamed('track-align', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(TrackAlignScreen), findsOneWidget);
      expect(
        tester.widget<TrackAlignScreen>(find.byType(TrackAlignScreen)).songId,
        equals('abc'),
      );
    });

    testWidgets('lyrics-editor renders LyricsEditorScreen with the route id', (
      tester,
    ) async {
      final router = await _pumpRouter(tester);

      router.goNamed('lyrics-editor', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(LyricsEditorScreen), findsOneWidget);
      expect(
        tester
            .widget<LyricsEditorScreen>(find.byType(LyricsEditorScreen))
            .songId,
        equals('abc'),
      );
    });

    testWidgets('solo-player renders SoloPlayerScreen with the route id', (
      tester,
    ) async {
      final router = await _pumpRouter(tester);

      router.goNamed('solo-player', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(SoloPlayerScreen), findsOneWidget);
      expect(
        tester.widget<SoloPlayerScreen>(find.byType(SoloPlayerScreen)).songId,
        equals('abc'),
      );
    });

    testWidgets('song-history renders RehearsalHistoryScreen with the route id',
        (
      tester,
    ) async {
      final router = await _pumpRouter(tester);

      router.goNamed('song-history', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(RehearsalHistoryScreen), findsOneWidget);
      expect(
        tester
            .widget<RehearsalHistoryScreen>(
              find.byType(RehearsalHistoryScreen),
            )
            .songId,
        equals('abc'),
      );
    });

    testWidgets('song-create renders SongEditorScreen for a new song',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed('song-create');
      await tester.pumpAndSettle();

      final screen =
          tester.widget<SongEditorScreen>(find.byType(SongEditorScreen));
      expect(screen.songId, isNull);
      expect(screen.initialNaipe, isNull);
    });

    testWidgets('track-upload renders SongEditorScreen with id and naipe',
        (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed(
        'track-upload',
        pathParameters: {'id': 'abc'},
        queryParameters: {'naipe': 'tenor'},
      );
      await tester.pumpAndSettle();

      final screen =
          tester.widget<SongEditorScreen>(find.byType(SongEditorScreen));
      expect(screen.songId, 'abc');
      expect(screen.initialNaipe, Naipe.tenor);
    });

    testWidgets('track-upload ignores an unknown naipe', (tester) async {
      final router = await _pumpRouter(tester);

      router.goNamed(
        'track-upload',
        pathParameters: {'id': 'abc'},
        queryParameters: {'naipe': 'mezzo'},
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<SongEditorScreen>(find.byType(SongEditorScreen))
            .initialNaipe,
        isNull,
      );
    });

    // Approved change (studio T22): `studio` takes the song id.
    Future<GoRouter> pumpWithStudio(WidgetTester tester) {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      return _pumpRouter(tester,
          profiles: InMemoryLocalProfiles('ana-phone', displayName: 'Ana'),
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            studioRootProvider
                .overrideWithValue(() async => Directory.systemTemp),
          ]);
    }

    testWidgets('studio renders StudioScreen with the route id (STU-01)',
        (tester) async {
      final router = await pumpWithStudio(tester);

      router.goNamed('studio', pathParameters: {'id': 'abc'});
      await tester.pumpAndSettle();

      expect(find.byType(StudioScreen), findsOneWidget);
      expect(
        tester.widget<StudioScreen>(find.byType(StudioScreen)).songId,
        equals('abc'),
      );
    });

    testWidgets('studio with an unknown id shows "Música não encontrada"',
        (tester) async {
      final router = await pumpWithStudio(tester);

      router.goNamed('studio', pathParameters: {'id': 'nao-existe'});
      await tester.pumpAndSettle();

      expect(find.text('Música não encontrada'), findsOneWidget);
    });
  });
}
