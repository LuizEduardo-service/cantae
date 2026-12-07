import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
