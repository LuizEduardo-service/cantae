import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:cantae/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/profile_fakes.dart';
import 'fixtures/room_fakes.dart';

Brightness _libraryBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(LibraryScreen))).brightness;

void main() {
  testWidgets(
    'CantaeApp boots to the Biblioteca screen with no exception thrown',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: CantaeApp()));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(LibraryScreen), findsOneWidget);
    },
  );

  group('theme from the profile (PRF-17/18)', () {
    late InMemoryLocalProfiles profiles;
    setUp(() =>
        profiles = InMemoryLocalProfiles('ana-phone', displayName: 'Ana')
          ..themeChoice = ThemeChoice.dark);

    Widget app() => ProviderScope(
          overrides: [
            localProfileRepositoryProvider.overrideWithValue(profiles),
            initialProfileProvider.overrideWithValue(const LocalProfile(
              deviceId: 'ana-phone',
              displayName: 'Ana',
              themeChoice: ThemeChoice.dark,
            )),
          ],
          child: const CantaeApp(),
        );

    testWidgets('a saved dark choice paints the first frame dark',
        (tester) async {
      await tester.pumpWidget(app());

      expect(_libraryBrightness(tester), Brightness.dark);
    });

    testWidgets('changing the choice repaints without a restart',
        (tester) async {
      await tester.pumpWidget(app());
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LibraryScreen)),
      );
      expect(_libraryBrightness(tester), Brightness.dark);

      await container.read(profileProvider.notifier).setTheme(
            ThemeChoice.light,
          );
      await tester.pumpAndSettle();

      expect(_libraryBrightness(tester), Brightness.light);
    });

    testWidgets('"Sistema" follows the phone', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      profiles.themeChoice = ThemeChoice.system;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          localProfileRepositoryProvider.overrideWithValue(profiles),
          initialProfileProvider.overrideWithValue(const LocalProfile(
            deviceId: 'ana-phone',
            displayName: 'Ana',
          )),
        ],
        child: const CantaeApp(),
      ));

      expect(_libraryBrightness(tester), Brightness.dark);
    });
  });

  // The real startup path (`main` calls bootstrapContainer): without the
  // profile read before the first frame, a dark choice paints light first.
  testWidgets(
      'bootstrapContainer seeds the saved profile: the first frame is the '
      'dark Biblioteca, no onboarding (PRF-18, PRF-02)', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = (await tester.runAsync(() async {
      final profiles = DriftLocalProfileRepository(db);
      await profiles.saveDisplayName('Ana Souza');
      await profiles.saveThemeChoice(ThemeChoice.dark);
      return bootstrapContainer([
        appDatabaseProvider.overrideWithValue(db),
        profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      ]);
    }))!;
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(_libraryBrightness(tester), Brightness.dark);
    await tester.pumpWidget(const SizedBox());
  });
}
