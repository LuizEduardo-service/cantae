// Failure modes Seus dados must handle (CLAUDE.md: failure-first):
// 1. One tap, a closed sheet or "Cancelar" at either step erases
//    (PRF-28, PRF-31).
// 2. "Apagar definitivamente" works without exactly "APAGAR" ("apagar",
//    " APAGAR") (PRF-30).
// 3. A second tap while erasing erases twice, or nothing says it is
//    erasing (PRF-38).
// 4. A failed erase hides the action or says nothing (PRF-35).
// 5. While the space is measured, or when it cannot be, the erase is
//    blocked or the card is blank (PRF-47/48).
// 6. A green primary action on the screen (PRF-27), or a broken layout in
//    the dark theme or at 360 dp with 130 % font (PRF-51).
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/profile/storage_usage.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/screens/privacy/your_data_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/storage_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/profile_fakes.dart';
import '../../../fixtures/room_fakes.dart';

const _mb = 1024 * 1024;
const _erase = 'Apagar perfil e tudo deste aparelho';
const _final = 'Apagar definitivamente';

late FakeStorageUsageReader _usage;
late FakeLocalDataEraser _eraser;

Future<void> _open(WidgetTester tester, {ThemeData? theme}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(
          InMemoryLocalProfiles('ana', displayName: 'Ana Souza')),
      storageUsageReaderProvider.overrideWithValue(_usage),
      localDataEraserProvider.overrideWithValue(_eraser),
      activeRoomProvider
          .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: false)),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/profile/data',
        routes: [
          GoRoute(
            path: '/profile/data',
            name: 'your-data',
            builder: (_, __) => const YourDataScreen(),
          ),
          GoRoute(
            path: '/profile',
            name: 'profile',
            builder: (_, __) => const Text('route:profile'),
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _toFinalStep(WidgetTester tester) async {
  await _tap(tester, _erase);
  await _tap(tester, 'Continuar');
}

Tristate _finalEnabled(WidgetTester tester) =>
    tester.getSemantics(find.text(_final)).flagsCollection.isEnabled;

Finder _eraseButton(String label) =>
    find.widgetWithText(DestructiveButton, label);

void _answer() => _usage.answer(StorageUsage(
      tracksBytes: (12.4 * _mb).round(),
      databaseBytes: (0.3 * _mb).round(),
      photoBytes: 0,
      tempBytes: 0,
    ));

void main() {
  setUp(() {
    _usage = FakeStorageUsageReader();
    _eraser = FakeLocalDataEraser();
  });

  testWidgets(
      '"‹ Perfil", "Seus dados" and the tonal destructive action, with no '
      'green primary action (PRF-27)', (tester) async {
    await _open(tester);

    expect(find.widgetWithText(NavPill, '‹ Perfil'), findsOneWidget);
    expect(find.text('Seus dados'), findsOneWidget);
    final erase = tester.widget<DestructiveButton>(_eraseButton(_erase));
    expect(erase.variant, DestructiveButtonVariant.tonal);
    expect(find.byType(PrimaryButton), findsNothing);

    await _tap(tester, '‹ Perfil');
    expect(find.text('route:profile'), findsOneWidget);
  });

  testWidgets('while measuring: "Calculando…", the erase available (PRF-47)',
      (tester) async {
    await _open(tester);

    expect(find.text('Calculando…'), findsOneWidget);
    expect(find.byType(StorageBar), findsNothing);
    expect(tester.widget<DestructiveButton>(_eraseButton(_erase)).onPressed,
        isNotNull);
  });

  testWidgets(
      'measured: the total in MB with one decimal in Geist Mono and the bar '
      'with the four categories (PRF-46)', (tester) async {
    await _open(tester);
    _answer();
    await tester.pumpAndSettle();

    final total = tester.widget<Text>(find.text('12,7 MB'));
    expect(total.style!.fontFamily, CantaeTypography.mono.fontFamily);
    final bar = tester.widget<StorageBar>(find.byType(StorageBar));
    expect(
      bar.segments.map((s) => (s.label, s.bytes)).toList(),
      [
        ('Faixas de áudio', (12.4 * _mb).round()),
        ('Letras e histórico', (0.3 * _mb).round()),
        ('Foto', 0),
        ('Temporários', 0),
      ],
    );
    expect(find.text('Calculando…'), findsNothing);
  });

  testWidgets(
      'a failed measure: "Não deu para calcular o espaço.", the erase '
      'available (PRF-48)', (tester) async {
    await _open(tester);
    _usage.fail();
    await tester.pumpAndSettle();

    expect(find.text('Não deu para calcular o espaço.'), findsOneWidget);
    expect(find.byType(StorageBar), findsNothing);
    expect(tester.widget<DestructiveButton>(_eraseButton(_erase)).onPressed,
        isNotNull);
  });

  testWidgets(
      'the first confirmation: "Apagar tudo deste aparelho?", the '
      'consequence, "Cancelar" and "Continuar" (PRF-28)', (tester) async {
    await _open(tester);

    await _tap(tester, _erase);

    expect(find.text('Apagar tudo deste aparelho?'), findsOneWidget);
    expect(
      find.text('Seu perfil, suas músicas e tudo que o Cantaê guardou neste '
          'aparelho vão sumir. Não dá para desfazer.'),
      findsOneWidget,
    );
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);
    expect(_eraser.calls, 0);
  });

  testWidgets(
      'the second confirmation: "Última confirmação", what goes, "Digite '
      'APAGAR" and "Apagar definitivamente" off (PRF-29)', (tester) async {
    await _open(tester);

    await _toFinalStep(tester);

    expect(find.text('Última confirmação'), findsOneWidget);
    expect(
      find.text('Isto some deste aparelho:\n'
          '• Perfil e foto\n'
          '• Preferências\n'
          '• Músicas e faixas\n'
          '• Letras\n'
          '• Histórico de ensaios\n'
          '• Temporários'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Digite APAGAR'), findsOneWidget);
    expect(_finalEnabled(tester), Tristate.isFalse);
  });

  testWidgets('"Apagar definitivamente" needs exactly "APAGAR" (PRF-30)',
      (tester) async {
    await _open(tester);
    await _toFinalStep(tester);

    for (final wrong in ['apagar', ' APAGAR', 'APAGA']) {
      await tester.enterText(find.byType(TextField), wrong);
      await tester.pump();
      expect(_finalEnabled(tester), Tristate.isFalse, reason: wrong);
    }
    await tester.enterText(find.byType(TextField), 'APAGAR');
    await tester.pump();
    expect(_finalEnabled(tester), Tristate.isTrue);
  });

  testWidgets('"Cancelar" at the first step erases nothing (PRF-31)',
      (tester) async {
    await _open(tester);
    await _tap(tester, _erase);

    await _tap(tester, 'Cancelar');

    expect(find.text('Apagar tudo deste aparelho?'), findsNothing);
    expect(find.text('Última confirmação'), findsNothing);
    expect(_eraser.calls, 0);
  });

  testWidgets('closing the first sheet erases nothing (PRF-31)',
      (tester) async {
    await _open(tester);
    await _tap(tester, _erase);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    expect(find.text('Apagar tudo deste aparelho?'), findsNothing);
    expect(find.text('Última confirmação'), findsNothing);
    expect(_eraser.calls, 0);
  });

  testWidgets(
      '"Cancelar" or closing at the second step erases nothing '
      '(PRF-31)', (tester) async {
    await _open(tester);
    await _toFinalStep(tester);
    await tester.enterText(find.byType(TextField), 'APAGAR');
    await _tap(tester, 'Cancelar');
    expect(_eraser.calls, 0);

    await _toFinalStep(tester);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Última confirmação'), findsNothing);
    expect(_eraser.calls, 0);
  });

  testWidgets(
      '"Apagar definitivamente" erases once; meanwhile "Apagando…" ignores '
      'taps (PRF-32, PRF-38)', (tester) async {
    _eraser.gate = Completer<void>();
    await _open(tester);
    await _toFinalStep(tester);
    await tester.enterText(find.byType(TextField), 'APAGAR');
    await tester.pump();

    await _tap(tester, _final);

    expect(_eraser.calls, 1);
    expect(find.text('Apagando…'), findsOneWidget);
    final busy = tester.widget<DestructiveButton>(_eraseButton('Apagando…'));
    expect(busy.onPressed, isNull);
    await tester.tap(find.text('Apagando…'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Apagar tudo deste aparelho?'), findsNothing);

    _eraser.gate!.complete();
    await tester.pumpAndSettle();
    expect(_eraser.calls, 1);
  });

  testWidgets(
      'a failed erase says "Não deu para apagar tudo. Tente de novo." and '
      'keeps the action (PRF-35)', (tester) async {
    _eraser.failure = StorageFailure(code: 'erase.files-failed');
    await _open(tester);
    await _toFinalStep(tester);
    await tester.enterText(find.byType(TextField), 'APAGAR');
    await tester.pump();

    await _tap(tester, _final);

    expect(
        find.text('Não deu para apagar tudo. Tente de novo.'), findsOneWidget);
    expect(tester.widget<DestructiveButton>(_eraseButton(_erase)).onPressed,
        isNotNull);
    await tester.pump(const Duration(seconds: 3));

    _eraser.failure = null;
    await _toFinalStep(tester);
    await tester.enterText(find.byType(TextField), 'APAGAR');
    await tester.pump();
    await _tap(tester, _final);
    expect(_eraser.calls, 2);
  });

  for (final (label, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        '$label theme, 360 dp at 130 %: the screen and both sheets fit, '
        'targets at least 44 dp (PRF-51)', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _open(tester, theme: theme);
      _answer();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final target in [
        find.widgetWithText(NavPill, '‹ Perfil'),
        _eraseButton(_erase),
      ]) {
        expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      }

      await _tap(tester, _erase);
      expect(tester.takeException(), isNull);
      await _tap(tester, 'Continuar');
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(tester.getSize(_eraseButton(_final)).height,
          greaterThanOrEqualTo(44));
    });
  }
}
