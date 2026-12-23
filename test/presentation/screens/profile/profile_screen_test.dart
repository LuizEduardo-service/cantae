// Failure modes the Perfil screen must handle (CLAUDE.md: failure-first):
// 1. The profile cannot be read and the screen is blank or looks empty
//    (PRF-22).
// 2. A theme or "Meu nome" change is not saved, not applied at once, or
//    gives no toast (PRF-17, PRF-20); a failed save keeps the new value.
// 3. The selected theme has no help sentence, or the wrong one (PRF-16).
// 4. No naipe shows nothing instead of "Sem naipe padrão" (PRF-13); the
//    naipe shows only as a color (PRF-45).
// 5. A missing photo file breaks the avatar (PRF-50).
// 6. The space used is not shown in MB with Geist Mono (PRF-21).
// 7. A green primary action, or a broken layout in the dark theme or at
//    360 dp with 130 % font (PRF-51).
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/profile/storage_usage.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/presentation/providers/profile_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/theme/voice_part_colors.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/cantae_switch.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';
import '../../../helpers/layout_matrix.dart';
import '../../../helpers/title_scale.dart';

/// A profile read held by [gate].
class _SlowProfiles extends InMemoryLocalProfiles {
  _SlowProfiles() : super('ana', displayName: 'Ana Souza');

  final gate = Completer<void>();

  @override
  Future<Result<LocalProfile, StorageFailure>> load() async {
    await gate.future;
    return super.load();
  }
}

const _mb = 1024 * 1024;

late InMemoryLocalProfiles _profiles;
late FakeProfilePhotoFiles _photos;
late FakeStorageUsageReader _usage;
late ProviderContainer _container;

Future<void> _open(
  WidgetTester tester, {
  ThemeData? theme,
  LocalProfileRepository? profiles,
  bool settle = true,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(profiles ?? _profiles),
      profilePhotoFilesProvider.overrideWithValue(_photos),
      storageUsageReaderProvider.overrideWithValue(_usage),
    ],
    child: Consumer(builder: (context, ref, _) {
      _container = ProviderScope.containerOf(context);
      return MaterialApp.router(
        theme: theme ?? AppTheme.light,
        routerConfig: GoRouter(
          initialLocation: '/profile',
          routes: [
            GoRoute(
              path: '/profile',
              name: 'profile',
              builder: (_, __) => const ProfileScreen(),
            ),
            GoRoute(
              path: '/',
              name: 'library',
              builder: (_, __) => const Text('route:library'),
            ),
            GoRoute(
              path: '/profile/edit',
              name: 'profile-edit',
              builder: (_, __) => const Text('route:profile-edit'),
            ),
            GoRoute(
              path: '/profile/data',
              name: 'your-data',
              builder: (_, __) => const Text('route:your-data'),
            ),
          ],
        ),
      );
    }),
  ));
  if (settle) await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 3));

SegmentedControl<ThemeChoice> _segments(WidgetTester tester) =>
    tester.widget<SegmentedControl<ThemeChoice>>(
        find.byType(SegmentedControl<ThemeChoice>));

bool _switchOn(WidgetTester tester) =>
    tester.widget<CantaeSwitch>(find.byType(CantaeSwitch)).value;

void main() {
  setUp(() {
    _profiles = InMemoryLocalProfiles('ana', displayName: 'Ana Souza');
    _photos = FakeProfilePhotoFiles();
    _usage = FakeStorageUsageReader();
  });

  testWidgets('a tab root: no "‹" at the top (NAV-16)', (tester) async {
    await _open(tester);

    expect(find.text('Perfil'), findsOneWidget);
    expect(find.byType(NavPill), findsNothing);
  });

  testWidgets(
      'the card shows the avatar, the name, "Sem naipe padrão" and "Editar", '
      'which opens the edit (PRF-13)', (tester) async {
    await _open(tester);

    final avatar = tester.widget<ProfileAvatar>(find.byType(ProfileAvatar));
    expect(avatar.name, 'Ana Souza');
    expect(avatar.photoPath, isNull);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('Sem naipe padrão'), findsOneWidget);

    await _tap(tester, 'Editar');
    expect(find.text('route:profile-edit'), findsOneWidget);
  });

  testWidgets('the naipe padrão shows as its color and name (PRF-45)',
      (tester) async {
    _profiles.defaultNaipe = Naipe.tenor;
    await _open(tester);

    expect(find.text('Tenor'), findsOneWidget);
    expect(find.text('Sem naipe padrão'), findsNothing);
    final dot = tester.widget<Container>(find.byKey(ProfileScreen.naipeDotKey));
    expect(
      (dot.decoration! as BoxDecoration).color,
      VoicePartColors.of(VoicePart.tenor, Brightness.light).background,
    );
  });

  testWidgets(
      'the photo shows in the avatar; a missing file shows the '
      'initial (PRF-50)', (tester) async {
    _profiles.photoFile = 'photo-1.png';
    await _open(tester);
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).photoPath,
        FakeProfilePhotoFiles.pathOf('photo-1.png'));

    _photos.missing.add('photo-2.png');
    _profiles.photoFile = 'photo-2.png';
    await _container.read(profileProvider.notifier).reload();
    await tester.pumpAndSettle();
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).photoPath,
        isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '"Aparência": Claro / Escuro / Sistema, Sistema when never chosen, '
      'with its help sentence (PRF-16)', (tester) async {
    await _open(tester);

    expect(find.text('Aparência'), findsOneWidget);
    expect(_segments(tester).options.map((o) => o.label),
        ['Claro', 'Escuro', 'Sistema']);
    expect(_segments(tester).selected, ThemeChoice.system);
    expect(find.text('Segue o tema do celular.'), findsOneWidget);
  });

  testWidgets('a saved choice is selected with its help sentence (PRF-16)',
      (tester) async {
    _profiles.themeChoice = ThemeChoice.dark;
    await _open(tester);

    expect(_segments(tester).selected, ThemeChoice.dark);
    expect(find.text('Fundo escuro, bom para ensaiar com pouca luz.'),
        findsOneWidget);
  });

  for (final (label, choice, help, toast) in [
    ('Claro', ThemeChoice.light, 'Fundo claro sempre.', 'Tema claro aplicado.'),
    (
      'Escuro',
      ThemeChoice.dark,
      'Fundo escuro, bom para ensaiar com pouca luz.',
      'Tema escuro aplicado.'
    ),
  ]) {
    testWidgets('"$label" applies at once, saves and shows "$toast" (PRF-17)',
        (tester) async {
      await _open(tester);

      await _tap(tester, label);

      expect(_container.read(profileProvider).value!.themeChoice, choice);
      expect(_profiles.themeChoice, choice);
      expect(_segments(tester).selected, choice);
      expect(find.text(help), findsOneWidget);
      expect(find.text(toast), findsOneWidget);
      await _toastGone(tester);
    });
  }

  testWidgets('"Sistema" shows "Tema do sistema aplicado." (PRF-17)',
      (tester) async {
    _profiles.themeChoice = ThemeChoice.dark;
    await _open(tester);

    await _tap(tester, 'Sistema');

    expect(_profiles.themeChoice, ThemeChoice.system);
    expect(find.text('Tema do sistema aplicado.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets('a theme that cannot be saved goes back, with the save toast',
      (tester) async {
    await _open(tester);
    _profiles.failure = StorageFailure(code: 'profile_save_failed');

    await _tap(tester, 'Escuro');

    expect(_segments(tester).selected, ThemeChoice.system);
    expect(find.text('Não deu para salvar. Tente de novo.'), findsOneWidget);
    expect(find.text('Tema escuro aplicado.'), findsNothing);
    await _toastGone(tester);
  });

  testWidgets(
      '"Nas salas, mostrar" has "Meu nome" with the saved value '
      '(PRF-19)', (tester) async {
    _profiles.showNameInRooms = false;
    await _open(tester);

    expect(find.text('Nas salas, mostrar'), findsOneWidget);
    expect(tester.widget<CantaeSwitch>(find.byType(CantaeSwitch)).label,
        'Meu nome');
    expect(_switchOn(tester), isFalse);
  });

  testWidgets('"Meu nome" saves each way with its toast (PRF-20)',
      (tester) async {
    await _open(tester);
    expect(_switchOn(tester), isTrue);

    await _tap(tester, 'Meu nome');
    expect(_profiles.showNameInRooms, isFalse);
    expect(_switchOn(tester), isFalse);
    expect(find.text('Meu nome oculto nas salas.'), findsOneWidget);
    await _toastGone(tester);

    await _tap(tester, 'Meu nome');
    expect(_profiles.showNameInRooms, isTrue);
    expect(find.text('Meu nome visível nas salas.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets('"Meu nome" that cannot be saved goes back, with the save toast',
      (tester) async {
    await _open(tester);
    _profiles.failure = StorageFailure(code: 'profile_save_failed');

    await _tap(tester, 'Meu nome');

    expect(_switchOn(tester), isTrue);
    expect(find.text('Não deu para salvar. Tente de novo.'), findsOneWidget);
    await _toastGone(tester);
  });

  testWidgets(
      '"Seus dados" has "Privacidade e exclusão" with the MB in Geist Mono, '
      'which opens Seus dados (PRF-21)', (tester) async {
    await _open(tester);
    expect(find.text('Seus dados'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Privacidade e exclusão'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Privacidade e exclusão'), findsOneWidget);

    _usage.answer(const StorageUsage(
      tracksBytes: 12 * _mb,
      databaseBytes: _mb ~/ 2,
      photoBytes: _mb ~/ 5,
      tempBytes: 0,
    ));
    await tester.pumpAndSettle();
    final mb = tester.widget<Text>(find.text('12,7 MB'));
    expect(mb.style!.fontFamily, CantaeTypography.mono.fontFamily);

    await tester.ensureVisible(find.text('Privacidade e exclusão'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Privacidade e exclusão');
    expect(find.text('route:your-data'), findsOneWidget);
  });

  testWidgets('loading: "Carregando seu perfil…" until the profile is read',
      (tester) async {
    final slow = _SlowProfiles();
    await _open(tester, profiles: slow, settle: false);
    await tester.pump();

    expect(find.text('Carregando seu perfil…'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);

    slow.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ana Souza'), findsOneWidget);
  });

  testWidgets(
      'a profile that cannot be read shows "Não deu para abrir seu perfil." '
      'and "Tentar de novo" reads it again (PRF-22)', (tester) async {
    _profiles.failure = StorageFailure(code: 'profile_read_failed');
    await _open(tester);

    expect(find.text('Não deu para abrir seu perfil.'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);

    _profiles.failure = null;
    await _tap(tester, 'Tentar de novo');

    expect(find.text('Não deu para abrir seu perfil.'), findsNothing);
    expect(find.text('Ana Souza'), findsOneWidget);
  });

  testWidgets('no green primary action on the screen', (tester) async {
    await _open(tester);

    expect(find.byType(PrimaryButton), findsNothing);
  });

  testWidgets(
      'screen readers hear the segments and the switch with their '
      'state (PRF-51)', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);

    final sistema = tester.getSemantics(find.bySemanticsLabel('Sistema'));
    expect(sistema.flagsCollection.isSelected, Tristate.isTrue);
    final claro = tester.getSemantics(find.bySemanticsLabel('Claro'));
    expect(claro.flagsCollection.isSelected, Tristate.isFalse);
    final name = tester.getSemantics(find.bySemanticsLabel('Meu nome'));
    expect(name.flagsCollection.isToggled, Tristate.isTrue);
    semantics.dispose();
  });

  for (final (label, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        '$label theme, 360 dp at 130 %: no overflow, targets at least 44 dp '
        '(PRF-51)', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      _profiles.defaultNaipe = Naipe.contralto;

      await _open(tester, theme: theme);
      _usage.answer(const StorageUsage(
        tracksBytes: 436 * _mb,
        databaseBytes: _mb,
        photoBytes: _mb,
        tempBytes: _mb,
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Privacidade e exclusão'), 100,
          scrollable: find.byType(Scrollable).first);
      for (final target in [
        find.widgetWithText(TonalButton, 'Editar'),
        find.byType(CantaeSwitch),
        find.byKey(ProfileScreen.yourDataRowKey),
      ]) {
        expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      }
    });
  }

  // ABA-07, ABA-10: the Perfil in every size, font scale and theme. The
  // test font draws every glyph 1 em wide (about twice Geist), so the words
  // checked for cuts are short ones a real name and naipe would hold.
  testWidgets('fits every size, font scale and theme (ABA-07, ABA-10)',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => ProviderScope(
        overrides: [
          localProfileRepositoryProvider.overrideWithValue(
              InMemoryLocalProfiles('ana', displayName: 'Ana Paula Souza')
                ..defaultNaipe = Naipe.bass),
          profilePhotoFilesProvider.overrideWithValue(_photos),
          storageUsageReaderProvider.overrideWithValue(_usage),
        ],
        child: const ProfileScreen(),
      ),
      settle: true,
      verify: (_) {
        expectTextNotCut(tester, find.text('Ana Paula Souza'));
        expectTextNotCut(tester, find.text('Baixo'));
        expectTextNotCut(tester, find.text('Editar'));
        expectTextNotCut(tester, find.text('Aparência'));
      },
    );
  });

  // ABA-07: the title stops growing like every page title.
  testWidgets('at 200 % "Perfil" is as large as the Biblioteca title (ABA-07)',
      (tester) async {
    final expected = await scaffoldTitleSize(tester, 2);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester);

    expect(renderedFontSize(tester, find.text('Perfil')), expected);
  });
}
