// Failure modes the edit screen must handle (CLAUDE.md: failure-first):
// 1. The form opens empty instead of with the saved values (PRF-14).
// 2. A blank name can be saved (PRF-14: the step 2 rules).
// 3. The card still shows the old values after saving, or no toast
//    (PRF-15).
// 4. The replaced or removed photo stays on disk after a saved edit
//    (PRF-42/43), or is deleted when the save fails.
// 5. A failed save leaves the screen or loses the typed values.
// 6. The screen breaks in the dark theme or at 360 dp with 130 % font.
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/profile/profile_edit_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';
import '../../../helpers/layout_matrix.dart';
import '../../../helpers/title_scale.dart';

late InMemoryLocalProfiles _profiles;
late FakeProfilePhotoFiles _photos;

Future<void> _open(WidgetTester tester, {ThemeData? theme}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(_profiles),
      profilePhotoFilesProvider.overrideWithValue(_photos),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/profile/edit',
        routes: [
          GoRoute(
            path: '/profile',
            name: 'profile',
            builder: (_, __) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/profile/edit',
            name: 'profile-edit',
            builder: (_, __) => const ProfileEditScreen(),
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Finder _save() => find.widgetWithText(PrimaryButton, 'Salvar perfil');

bool _tileOn(WidgetTester tester, String label) =>
    tester.widget<ChoiceTile>(find.widgetWithText(ChoiceTile, label)).selected;

void main() {
  setUp(() {
    _profiles = InMemoryLocalProfiles('ana', displayName: 'Ana Souza')
      ..defaultNaipe = Naipe.tenor
      ..photoFile = 'photo-saved.png';
    _photos = FakeProfilePhotoFiles();
  });

  testWidgets(
      'opens with the saved name, photo and naipe and "Salvar perfil" as '
      'the one primary action (PRF-14)', (tester) async {
    await _open(tester);

    expect(find.widgetWithText(NavPill, '‹ Perfil'), findsOneWidget);
    expect(find.text('Editar perfil'), findsOneWidget);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(_tileOn(tester, 'Tenor'), isTrue);
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).photoPath,
        FakeProfilePhotoFiles.pathOf('photo-saved.png'));
    expect(find.text('Remover foto'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    expect(tester.widget<PrimaryButton>(_save()).onPressed, isNotNull);
  });

  testWidgets('a blank name keeps "Salvar perfil" off with the hint (PRF-14)',
      (tester) async {
    await _open(tester);

    await tester.enterText(find.byType(TextField), '  ');
    await tester.pump();

    expect(tester.widget<PrimaryButton>(_save()).onPressed, isNull);
    expect(find.text('Digite seu nome para continuar.'), findsOneWidget);
  });

  testWidgets('"‹ Perfil" goes back without saving', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'Outra');

    await _tap(tester, '‹ Perfil');

    expect(_profiles.displayName, 'Ana Souza');
    expect(find.text('Ana Souza'), findsOneWidget);
  });

  testWidgets(
      'saving shows the new values on the card and "Perfil salvo." '
      '(PRF-15)', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'Ana S. Lima');
    await _tap(tester, 'Baixo');

    await _tap(tester, 'Salvar perfil');

    expect(_profiles.displayName, 'Ana S. Lima');
    expect(_profiles.defaultNaipe, Naipe.bass);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Ana S. Lima'), findsOneWidget);
    expect(find.text('Baixo'), findsOneWidget);
    expect(find.text('Perfil salvo.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a new photo deletes the replaced file once saved (PRF-43)',
      (tester) async {
    await _open(tester);
    await _tap(tester, 'Escolher foto (opcional)');
    expect(_photos.deleted, isEmpty);

    await _tap(tester, 'Salvar perfil');

    expect(_profiles.photoFile, 'photo-1.png');
    expect(_photos.deleted, ['photo-saved.png']);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('"Remover foto" deletes the file once saved (PRF-42)',
      (tester) async {
    await _open(tester);
    await _tap(tester, 'Remover foto');

    await _tap(tester, 'Salvar perfil');

    expect(_profiles.photoFile, isNull);
    expect(_photos.deleted, ['photo-saved.png']);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'a failed save stays here with the typed values, keeps the photo and '
      'says "Não deu para salvar. Tente de novo."', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'Ana S. Lima');
    await _tap(tester, 'Remover foto');
    _profiles.failure = StorageFailure(code: 'profile_save_failed');

    await _tap(tester, 'Salvar perfil');

    expect(find.text('Não deu para salvar. Tente de novo.'), findsOneWidget);
    expect(find.text('Editar perfil'), findsOneWidget);
    expect(find.text('Ana S. Lima'), findsOneWidget);
    expect(_photos.deleted, isEmpty);
    expect(tester.widget<PrimaryButton>(_save()).onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 3));
  });

  for (final (label, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        '$label theme, 360 dp at 130 %: no overflow, targets at least 44 dp',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _open(tester, theme: theme);

      expect(tester.takeException(), isNull);
      for (final target in [
        find.widgetWithText(NavPill, '‹ Perfil'),
        _save(),
      ]) {
        expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      }
    });
  }

  // ABA-08, ABA-10: every size, font scale and theme, with "Salvar perfil"
  // in the fixed footer, on screen without scrolling.
  testWidgets(
      'fits every size, font scale and theme; "Salvar perfil" stays on '
      'screen (ABA-08, ABA-10)', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => ProviderScope(
        overrides: [
          localProfileRepositoryProvider.overrideWithValue(
              InMemoryLocalProfiles('ana', displayName: 'Ana Souza')
                ..defaultNaipe = Naipe.tenor
                ..photoFile = 'photo-saved.png'),
          profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
          storageUsageReaderProvider
              .overrideWithValue(FakeStorageUsageReader()),
        ],
        child: const ProfileEditScreen(),
      ),
      settle: true,
      verify: (combination) {
        final save = tester.getRect(_save());
        expect(save.top, greaterThanOrEqualTo(0));
        expect(save.bottom, lessThanOrEqualTo(combination.size.height));
        expectTextNotCut(tester, find.text('Salvar perfil'));
      },
    );
  });

  // ABA-08: the title stops growing like every page title.
  testWidgets(
      'at 200 % "Editar perfil" is as large as the Biblioteca title '
      '(ABA-08)', (tester) async {
    final expected = await scaffoldTitleSize(tester, 2);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester);

    expect(renderedFontSize(tester, find.text('Editar perfil')), expected);
  });
}
