// Failure modes the onboarding must handle (CLAUDE.md: failure-first):
// 1. "Continuar" lets a blank name through (PRF-05).
// 2. "Voltar" loses the typed name, naipe or photo (PRF-07).
// 3. "Começar" saves only the name, or drops the switch or the naipe
//    (PRF-09).
// 4. A failed save leaves step 3 or ends the onboarding anyway (PRF-10).
// 5. A second tap while saving saves twice.
// 6. A step shows two primary actions, or breaks in the dark theme or at
//    360 dp with 130 % font (PRF-51).
import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/cantae_switch.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:cantae/presentation/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

/// Holds "Começar" until [gate] completes and counts the saves.
class _SlowProfiles extends InMemoryLocalProfiles {
  _SlowProfiles() : super('ana');

  final gate = Completer<void>();
  var saves = 0;

  @override
  Future<Result<LocalProfile, StorageFailure>> saveProfile({
    required String displayName,
    Naipe? defaultNaipe,
    String? photoFile,
  }) async {
    saves++;
    await gate.future;
    return super.saveProfile(
      displayName: displayName,
      defaultNaipe: defaultNaipe,
      photoFile: photoFile,
    );
  }
}

late InMemoryLocalProfiles _profiles;
late FakeProfilePhotoFiles _photos;

Future<void> _open(
  WidgetTester tester, {
  ThemeData? theme,
  LocalProfileRepository? profiles,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(profiles ?? _profiles),
      profilePhotoFilesProvider.overrideWithValue(_photos),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/onboarding',
        routes: [
          GoRoute(
            path: '/onboarding',
            name: 'onboarding',
            builder: (_, __) => const OnboardingScreen(),
          ),
          GoRoute(
            path: '/',
            name: 'library',
            builder: (_, __) => const Text('route:library'),
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  // Six naipe tiles push the rest of step 2 below the fold.
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _toStep2(WidgetTester tester) => _tap(tester, 'Continuar');

Future<void> _toStep3(WidgetTester tester, {String name = 'Ana Souza'}) async {
  await _toStep2(tester);
  await tester.enterText(find.byType(TextField), name);
  await tester.pump();
  await _tap(tester, 'Continuar');
}

Finder _primary(String label) => find.widgetWithText(PrimaryButton, label);

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<PrimaryButton>(_primary(label)).onPressed != null;

Color? _barColor(WidgetTester tester, int i) =>
    (tester.widget<Container>(find.byKey(OnboardingScreen.barKey(i))).decoration
            as BoxDecoration?)
        ?.color;

void main() {
  setUp(() {
    _profiles = InMemoryLocalProfiles('ana');
    _photos = FakeProfilePhotoFiles();
  });

  testWidgets(
      'step 1: 3 progress bars, "Passo 1 de 3", "Tudo fica neste aparelho" '
      'and only "Continuar" (PRF-01, PRF-03)', (tester) async {
    await _open(tester);
    final colors = AppTheme.light.extension<CantaeColors>()!;

    expect(find.text('Passo 1 de 3'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(OnboardingScreen.barKey(i)), findsOneWidget);
    }
    expect(_barColor(tester, 0), colors.accent);
    expect(_barColor(tester, 1), colors.fillField);
    expect(find.text('Tudo fica neste aparelho'), findsOneWidget);
    expect(
      find.text('Você não precisa de conta nem de nuvem. Suas músicas e seu '
          'perfil ficam só neste celular, e a sua foto não sai dele.'),
      findsOneWidget,
    );
    expect(find.byType(PrimaryButton), findsOneWidget);
    expect(_enabled(tester, 'Continuar'), isTrue);
    expect(find.text('Voltar'), findsNothing);
  });

  testWidgets(
      'step 2: "Passo 2 de 3", "Como o grupo vai te chamar?", the form, '
      '"Voltar" and "Continuar" (PRF-04)', (tester) async {
    await _open(tester);
    await _toStep2(tester);
    final colors = AppTheme.light.extension<CantaeColors>()!;

    expect(find.text('Passo 2 de 3'), findsOneWidget);
    expect(_barColor(tester, 1), colors.accent);
    expect(_barColor(tester, 2), colors.fillField);
    expect(find.text('Como o grupo vai te chamar?'), findsOneWidget);
    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(find.text('Escolher foto (opcional)'), findsOneWidget);
    expect(find.text('Nome de exibição'), findsOneWidget);
    expect(find.byType(ChoiceTile), findsNWidgets(6)); // NAI-02
    expect(find.widgetWithText(SecondaryButton, 'Voltar'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    expect(_primary('Continuar'), findsOneWidget);
  });

  testWidgets(
      '"Continuar" stays off with the hint while the name is blank '
      '(PRF-05)', (tester) async {
    await _open(tester);
    await _toStep2(tester);

    expect(_enabled(tester, 'Continuar'), isFalse);
    expect(find.text('Digite seu nome para continuar.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(_enabled(tester, 'Continuar'), isFalse);

    await tester.enterText(find.byType(TextField), 'Ana Souza');
    await tester.pump();
    expect(_enabled(tester, 'Continuar'), isTrue);
    expect(find.text('Digite seu nome para continuar.'), findsNothing);
  });

  testWidgets('"Voltar" on step 2 keeps the name, naipe and photo (PRF-07)',
      (tester) async {
    await _open(tester);
    await _toStep2(tester);
    await tester.enterText(find.byType(TextField), 'Ana Souza');
    await _tap(tester, 'Contralto');
    await _tap(tester, 'Escolher foto (opcional)');

    await _tap(tester, 'Voltar');
    expect(find.text('Passo 1 de 3'), findsOneWidget);
    await _toStep2(tester);

    expect(find.text('Ana Souza'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceTile>(find.widgetWithText(ChoiceTile, 'Contralto'))
          .selected,
      isTrue,
    );
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).photoPath,
        FakeProfilePhotoFiles.pathOf('photo-1.png'));
  });

  testWidgets(
      'step 3: "Passo 3 de 3", "Nas salas", "Mostrar meu nome nas salas" on, '
      '"Voltar" and "Começar" (PRF-08)', (tester) async {
    await _open(tester);
    await _toStep3(tester);

    expect(find.text('Passo 3 de 3'), findsOneWidget);
    expect(find.text('Nas salas'), findsOneWidget);
    final sw = tester.widget<CantaeSwitch>(find.byType(CantaeSwitch));
    expect(sw.label, 'Mostrar meu nome nas salas');
    expect(sw.value, isTrue);
    expect(find.widgetWithText(SecondaryButton, 'Voltar'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    expect(_primary('Começar'), findsOneWidget);

    await _tap(tester, 'Voltar');
    expect(find.text('Passo 2 de 3'), findsOneWidget);
    expect(find.text('Ana Souza'), findsOneWidget);
  });

  testWidgets(
      'system back on steps 2 and 3 goes one step back with the input kept '
      '(PRF-07)', (tester) async {
    await _open(tester);
    await _toStep3(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Passo 2 de 3'), findsOneWidget);
    expect(find.text('Ana Souza'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Passo 1 de 3'), findsOneWidget);
  });

  testWidgets(
      '"Começar" saves the name, naipe, photo and switch, then opens the '
      'Biblioteca (PRF-09)', (tester) async {
    await _open(tester);
    await _toStep2(tester);
    await tester.enterText(find.byType(TextField), '  Ana Souza ');
    await _tap(tester, 'Contralto');
    await _tap(tester, 'Escolher foto (opcional)');
    await _tap(tester, 'Continuar');
    await _tap(tester, 'Mostrar meu nome nas salas');

    await _tap(tester, 'Começar');

    expect(_profiles.displayName, 'Ana Souza');
    expect(_profiles.defaultNaipe, Naipe.contralto);
    expect(_profiles.photoFile, 'photo-1.png');
    expect(_profiles.showNameInRooms, isFalse);
    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('"Começar" without a naipe saves none (PRF-09)', (tester) async {
    await _open(tester);
    await _toStep3(tester);

    await _tap(tester, 'Começar');

    expect(_profiles.displayName, 'Ana Souza');
    expect(_profiles.defaultNaipe, isNull);
    expect(_profiles.showNameInRooms, isTrue);
    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets(
      'a failed save stays on step 3 with "Não deu para salvar. Tente de '
      'novo." (PRF-10)', (tester) async {
    await _open(tester);
    await _toStep3(tester);
    _profiles.failure = StorageFailure(code: 'profile_save_failed');

    await _tap(tester, 'Começar');

    expect(find.text('Não deu para salvar. Tente de novo.'), findsOneWidget);
    expect(find.text('Passo 3 de 3'), findsOneWidget);
    expect(find.text('route:library'), findsNothing);
    expect(_enabled(tester, 'Começar'), isTrue);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a second tap while saving does not save twice', (tester) async {
    final slow = _SlowProfiles();
    await _open(tester, profiles: slow);
    await _toStep3(tester);

    await tester.tap(find.text('Começar'));
    await tester.pump();
    await tester.tap(find.text('Começar'));
    await tester.pump();
    expect(tester.widget<PrimaryButton>(_primary('Começar')).loading, isTrue);

    slow.gate.complete();
    await tester.pumpAndSettle();
    expect(slow.saves, 1);
    expect(find.text('route:library'), findsOneWidget);
  });

  for (final (label, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        '$label theme, 360 dp at 130 %: every step fits, targets at least '
        '44 dp (PRF-51)', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _open(tester, theme: theme);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_primary('Continuar')).height,
          greaterThanOrEqualTo(44));

      await _toStep3(tester);
      expect(tester.takeException(), isNull);
      for (final target in [
        _primary('Começar'),
        find.widgetWithText(SecondaryButton, 'Voltar'),
        find.byType(CantaeSwitch),
      ]) {
        expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      }

      await _tap(tester, 'Voltar');
      expect(tester.takeException(), isNull);
      expect(find.text('Passo 2 de 3'), findsOneWidget);
    });
  }

  // Real glyph widths: the default test font would cut every label.
  group('with Geist', () {
    setUpAll(loadGeistFonts);

    // LMX-01, LMX-20, LMX-25: each step in 4 sizes x 3 font scales x 2 themes,
    // title and footer labels whole, the primary action on screen unscrolled.
    for (final (step, title, footer, reach) in [
      (
        1,
        'Tudo fica neste aparelho',
        ['Continuar'],
        (WidgetTester _) async {},
      ),
      (
        2,
        'Como o grupo vai te chamar?',
        ['Voltar', 'Continuar'],
        (WidgetTester tester) async {
          await _toStep2(tester);
          await tester.enterText(find.byType(TextField), 'Ana Paula Souza');
          await tester.pump();
        },
      ),
      (
        3,
        'Nas salas',
        ['Voltar', 'Começar'],
        (WidgetTester tester) => _toStep3(tester, name: 'Ana Paula Souza'),
      ),
    ]) {
      testWidgets('step $step fits every size, font scale and theme (LMX-01)',
          (tester) async {
        await expectLayoutMatrix(
          tester,
          (_) => ProviderScope(
            overrides: [
              localProfileRepositoryProvider.overrideWithValue(_profiles),
              profilePhotoFilesProvider.overrideWithValue(_photos),
            ],
            child: const OnboardingScreen(),
          ),
          settle: true,
          prepare: (_) => reach(tester),
          verify: (combination) {
            expect(find.text('Passo $step de 3'), findsOneWidget);
            expectTextNotCut(tester, find.text(title));
            // A step opens at its top, not at the previous step's scroll.
            expect(
                tester.getRect(find.text(title)).top, greaterThanOrEqualTo(0),
                reason: 'title scrolled above the screen');
            for (final label in footer) {
              expectTextNotCut(tester, find.text(label));
            }
            final primary = tester.getRect(_primary(footer.last));
            expect(primary.bottom, lessThanOrEqualTo(combination.size.height),
                reason: 'primary action below the screen');
          },
        );
      });
    }
  });
}
