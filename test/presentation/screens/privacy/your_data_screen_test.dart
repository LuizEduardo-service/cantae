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

import 'package:cantae/data/package/personal_data_exporter.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/personal_data_export.dart';
import 'package:cantae/domain/profile/storage_usage.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/personal_data_export_notifier.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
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
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

const _mb = 1024 * 1024;
const _erase = 'Apagar perfil e tudo deste aparelho';
const _final = 'Apagar definitivamente';

late FakeStorageUsageReader _usage;
late FakeLocalDataEraser _eraser;
late _FakeDataExporter _exporter;
late _FakeSharer _sharer;

const _export = 'Exportar meus dados';

/// Stands in for the "Meus dados" file writer: no disk, today's file name.
class _FakeDataExporter implements PersonalDataExporter {
  var calls = 0;
  Future<Result<String, PackageFailure>> Function() onExport =
      () async => Result.success('/tmp/cantae-share/'
          '${PersonalDataExport.fileName(DateTime.now())}');

  @override
  Future<Result<String, PackageFailure>> export() {
    calls++;
    return onExport();
  }
}

class _FakeSharer implements FileSharer {
  final shared = <String>[];

  @override
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  }) async {
    shared.add(path);
    return const Result.success(ShareOutcome.shared);
  }
}

Future<void> _open(WidgetTester tester, {ThemeData? theme}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localProfileRepositoryProvider.overrideWithValue(
          InMemoryLocalProfiles('ana', displayName: 'Ana Souza')),
      storageUsageReaderProvider.overrideWithValue(_usage),
      localDataEraserProvider.overrideWithValue(_eraser),
      activeRoomProvider
          .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: false)),
      personalDataExporterProvider.overrideWithValue(_exporter),
      fileSharerProvider.overrideWithValue(_sharer),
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
    _exporter = _FakeDataExporter();
    _sharer = _FakeSharer();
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

  group('"Exportar meus dados"', () {
    testWidgets('is a secondary action, not green (PKG-30)', (tester) async {
      await _open(tester);

      final button =
          tester.widget<TonalButton>(find.widgetWithText(TonalButton, _export));
      expect(button.positive, isFalse);
      expect(button.onPressed, isNotNull);
      expect(find.byType(PrimaryButton), findsNothing);
    });

    testWidgets('shares cantae-meus-dados-<hoje>.json (PKG-31)',
        (tester) async {
      await _open(tester);

      await _tap(tester, _export);

      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      expect(_sharer.shared, [
        '/tmp/cantae-share/cantae-meus-dados-'
            '${now.year}-${two(now.month)}-${two(now.day)}.json',
      ]);
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets(
        'while exporting it reads "Exportando…" as a live region and '
        'ignores a second tap (PKG-35)', (tester) async {
      final handle = tester.ensureSemantics();
      final writing = Completer<Result<String, PackageFailure>>();
      _exporter.onExport = () => writing.future;
      await _open(tester);

      await tester.tap(find.text(_export));
      await tester.pump();

      expect(find.text(_export), findsNothing);
      expect(find.text('Exportando…'), findsOneWidget);
      final region = tester.getSemantics(find.ancestor(
        of: find.byType(TonalButton),
        matching: find.byWidgetPredicate(
            (w) => w is Semantics && (w.properties.liveRegion ?? false)),
      ));
      expect(region.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      await tester.tap(find.text('Exportando…'));
      await tester.pump();
      expect(_exporter.calls, 1);

      writing.complete(const Result.success('/tmp/cantae-share/x.json'));
      await tester.pumpAndSettle();
      expect(find.text(_export), findsOneWidget);
      handle.dispose();
    });

    testWidgets(
        'a failure says "Não deu para exportar seus dados. Tente de novo." '
        '(PKG-34)', (tester) async {
      _exporter.onExport = () async =>
          Result.failure(PackageFailure(code: 'package.build-failed'));
      await _open(tester);

      await tester.tap(find.text(_export));
      await tester.pump();

      expect(find.text('Não deu para exportar seus dados. Tente de novo.'),
          findsOneWidget);
      expect(_sharer.shared, isEmpty);
      await tester.pump(const Duration(seconds: 3));
    });

    for (final (label, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets(
          '$label theme, 360 dp at 130 %: fits with a 44 dp target '
          '(PKG-38)', (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await _open(tester, theme: theme);
        _answer();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // The erase button grows with the font and can push this below the fold.
        await tester.scrollUntilVisible(find.text(_export), 200);
        expect(
          tester.getSize(find.widgetWithText(TonalButton, _export)).height,
          greaterThanOrEqualTo(44),
        );
      });
    }
  });

  // LMX-14, LMX-15, LMX-20, LMX-24: 4 sizes x 3 font scales x 2 themes.
  group('layout matrix', () {
    setUpAll(loadGeistFonts);

    Widget screen() => ProviderScope(
          overrides: [
            localProfileRepositoryProvider.overrideWithValue(
                InMemoryLocalProfiles('ana', displayName: 'Ana Souza')),
            storageUsageReaderProvider.overrideWithValue(_usage),
            localDataEraserProvider.overrideWithValue(_eraser),
            activeRoomProvider
                .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: false)),
            personalDataExporterProvider.overrideWithValue(_exporter),
            fileSharerProvider.overrideWithValue(_sharer),
          ],
          child: const YourDataScreen(),
        );

    Future<void> computed(WidgetTester tester) async {
      _answer();
      await tester.pumpAndSettle();
    }

    /// The list builds the actions only once scrolled to at large font;
    /// aligned at the top so no line sits half outside the list.
    Future<void> toActions(WidgetTester tester) async {
      await tester.scrollUntilVisible(find.text(_erase), 100);
      await tester.ensureVisible(find.text(_erase));
      await tester.pumpAndSettle();
    }

    testWidgets('the computed storage fits (LMX-14)', (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => screen(),
        settle: true,
        prepare: (_) async {
          await computed(tester);
          expectTextNotCut(tester, find.text('Seus dados'));
          expectTextNotCut(tester, find.text('Espaço usado'));
          await toActions(tester);
        },
        verify: (_) {
          expectTextNotCut(tester, find.text(_erase));
          expectTextNotCut(tester, find.text('Exportar meus dados'));
        },
      );
    });

    testWidgets('the last step with "APAGAR" typed fits (LMX-15)',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => screen(),
        settle: true,
        prepare: (_) async {
          await computed(tester);
          await toActions(tester);
          await _toFinalStep(tester);
          await tester.enterText(find.byType(TextField), 'APAGAR');
          await tester.pumpAndSettle();
          expect(_finalEnabled(tester), Tristate.isTrue);
        },
        verify: (_) {
          for (final label in ['Última confirmação', 'Cancelar', _final]) {
            expectTextNotCut(tester, find.text(label));
          }
        },
      );
    });
  });
}
