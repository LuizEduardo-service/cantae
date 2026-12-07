// End-to-end flow for the profile (PRF-01, 02, 09, 11, 18).
//
// Real pieces: `CantaeApp` (router, theme, every screen and notifier) and
// the drift profile repository on one in-memory database. Each launch
// does what `main` does: it reads the profile before the first frame and
// hands it to `initialProfileProvider`. Replaced: the photo picker (needs
// a person) and the space reader (needs path_provider).
//
// What can go wrong: a new phone opens the Biblioteca instead of the
// onboarding; "Começar" saves nothing, part of it, or does not reach the
// Biblioteca; the theme picked in Perfil is lost on the next launch, or the
// first frame paints light before turning dark; a named phone sees the
// onboarding again.
//
// Artifact: every check prints a `[profile-e2e] ...` line.
import 'package:cantae/data/repositories/drift_local_profile_repository.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:cantae/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/widgets/cantae_switch.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/profile_fakes.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[profile-e2e] $line');
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'a new phone goes through the onboarding as Ana Souza, picks Escuro '
      'in Perfil and opens straight into a dark Biblioteca next time',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The phone is light, so a dark app can only come from the profile.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final semantics = tester.ensureSemantics();

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final profiles = DriftLocalProfileRepository(db, newId: () => 'ana-phone');
    Future<LocalProfile> saved() async => (await tester.runAsync(
          () => profiles.load(),
        ))!
            .when(success: (p) => p, failure: (f) => fail(f.code));

    // First launch on an empty database (PRF-01).
    var container = await _launch(tester, db, await saved());
    await _settle(tester, () => find.text('Passo 1 de 3'));
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(LibraryScreen), findsNothing);
    expect(find.text('Tudo fica neste aparelho'), findsOneWidget);
    _step('launch 1, empty database → onboarding "Passo 1 de 3", no '
        'Biblioteca');

    await _tap(tester, find.text('Continuar'));
    await _settle(tester, () => find.text('Passo 2 de 3'));
    await tester.enterText(
        find.widgetWithText(TextField, 'Nome de exibição'), 'Ana Souza');
    await _tap(tester, find.text('Contralto'));
    await _tap(tester, find.text('Continuar'));
    await _settle(tester, () => find.text('Passo 3 de 3'));
    expect(_switch(tester, 'Mostrar meu nome nas salas').value, isTrue);
    await _tap(tester, find.text('Mostrar meu nome nas salas'));
    expect(_switch(tester, 'Mostrar meu nome nas salas').value, isFalse);
    _step('step 2: "Ana Souza" + Contralto; step 3: name in rooms turned off');

    // "Começar" saves everything and opens the Biblioteca (PRF-09).
    await _tap(tester, find.text('Começar'));
    await _settle(tester, () => find.byType(LibraryScreen));
    expect(find.byType(OnboardingScreen), findsNothing);
    var stored = await saved();
    expect(stored.displayName, 'Ana Souza');
    expect(stored.defaultNaipe, Naipe.contralto);
    expect(stored.showNameInRooms, isFalse);
    expect(stored.themeChoice, ThemeChoice.system);
    _step('"Começar" → Biblioteca; saved name="${stored.displayName}" '
        'naipe=${stored.defaultNaipe?.name} '
        'showName=${stored.showNameInRooms} '
        'theme=${stored.themeChoice.name}');
    expect(_brightness(tester), Brightness.light);

    // Perfil → Escuro: the whole app turns dark at once.
    await _tap(tester, find.bySemanticsLabel('Perfil'));
    await _settle(tester, () => find.byType(ProfileScreen));
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('Contralto'), findsOneWidget);
    expect(_switch(tester, 'Meu nome').value, isFalse);
    await _tap(tester, find.text('Escuro'));
    await _settle(tester, () => find.text('Tema escuro aplicado.'));
    expect(Theme.of(tester.element(find.byType(ProfileScreen))).brightness,
        Brightness.dark);
    stored = await saved();
    expect(stored.themeChoice, ThemeChoice.dark);
    _step('Perfil shows "Ana Souza", Contralto, "Meu nome" off; Escuro → '
        'toast "Tema escuro aplicado.", saved theme=${stored.themeChoice.name}');

    // Close the app: the same database, a new container (PRF-11, PRF-18).
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    container = await _launch(tester, db, await saved());
    // The very first frame is already the dark Biblioteca.
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(_brightness(tester), Brightness.dark);
    _step('launch 2 → first frame is the Biblioteca (no onboarding), '
        'brightness=${_brightness(tester).name}');

    await _tap(tester, find.bySemanticsLabel('Perfil'));
    await _settle(tester, () => find.byType(ProfileScreen));
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('Contralto'), findsOneWidget);
    expect(_switch(tester, 'Meu nome').value, isFalse);
    _step('launch 2 Perfil: "Ana Souza", Contralto, "Meu nome" off');

    await tester.pump(const Duration(seconds: 3)); // the toast leaves
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    semantics.dispose();
  });
}

/// Starts the app like `main`: the profile read before the first frame.
Future<ProviderContainer> _launch(
  WidgetTester tester,
  AppDatabase db,
  LocalProfile profile,
) async {
  final container = ProviderContainer(overrides: [
    appDatabaseProvider.overrideWithValue(db),
    localProfileRepositoryProvider.overrideWith(
      (ref) => DriftLocalProfileRepository(db, newId: () => 'ana-phone'),
    ),
    profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
    // Never answers: Perfil shows the row without a size.
    storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
    initialProfileProvider.overrideWithValue(profile),
  ]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const CantaeApp(),
  ));
  return container;
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(LibraryScreen))).brightness;

CantaeSwitch _switch(WidgetTester tester, String label) =>
    tester.widget<CantaeSwitch>(find.widgetWithText(CantaeSwitch, label));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pump();
  await tester.tap(finder.last);
  await tester.pump();
}

/// Lets the database answer, pumping frames until [finder] shows something.
Future<void> _settle(WidgetTester tester, Finder Function() finder) async {
  for (var i = 0; i < 200 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}
