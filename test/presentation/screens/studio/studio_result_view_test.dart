import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/presentation/screens/studio/studio_result_view.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-41..46): a created track or a failed segment is not
// listed with its target and duration; there is more than one primary or
// "Alinhar entradas" is missing; the source choice shows with no track
// created or stays after the choice; with no track the screen does not say
// so or has no "Tentar de novo"; a button calls the wrong action; a large
// font at 360 dp overflows in either theme.

const _soprano = StudioSegment(
  id: 's',
  startMs: 0,
  endMs: 300000,
  target: SegmentTarget.naipe(Naipe.soprano),
  order: 0,
);
const _tenor = StudioSegment(
  id: 't',
  startMs: 300000,
  endMs: 545500,
  target: SegmentTarget.naipe(Naipe.tenor),
  order: 1,
);
const _playback = StudioSegment(
  id: 'p',
  startMs: 600000,
  endMs: 612300,
  target: SegmentTarget.playback(),
  order: 2,
);

Future<List<String>> _pump(
  WidgetTester tester, {
  List<StudioSegment> created = const [_soprano, _tenor],
  List<StudioSegment> failed = const [_playback],
  bool? sourceKept,
  ThemeData? theme,
}) async {
  final taps = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: StudioResultView(
          created: created,
          failed: failed,
          customNaipes: const [],
          sourceKept: sourceKept,
          onAlign: () => taps.add('align'),
          onDeleteSource: () => taps.add('delete'),
          onKeepSource: () => taps.add('keep'),
          onRetry: () => taps.add('retry'),
        ),
      ),
    ),
  ));
  return taps;
}

void main() {
  testWidgets('lists the created tracks with target and duration (STU-41)',
      (tester) async {
    await _pump(tester);

    expect(find.text('Faixas criadas'), findsOneWidget);
    expect(find.text('Soprano'), findsOneWidget);
    expect(find.text('05:00.0'), findsOneWidget);
    expect(find.text('Tenor'), findsOneWidget);
    expect(find.text('04:05.5'), findsOneWidget);
  });

  testWidgets('lists the failed segments with target and duration (STU-41)',
      (tester) async {
    await _pump(tester);

    expect(find.text('Trechos que falharam'), findsOneWidget);
    expect(find.text('Playback'), findsOneWidget);
    expect(find.text('00:12.3'), findsOneWidget);
  });

  testWidgets('"Alinhar entradas" is the only primary action (STU-42)',
      (tester) async {
    final taps = await _pump(tester);

    expect(find.byType(PrimaryButton), findsOneWidget);
    await tester.tap(find.widgetWithText(PrimaryButton, 'Alinhar entradas'));
    expect(taps, ['align']);
  });

  testWidgets('with a track created it asks about the source (STU-43)',
      (tester) async {
    final taps = await _pump(tester);

    await tester.tap(find.text('Guardar para recortar depois'));
    await tester.tap(find.text('Apagar arquivo-fonte'));

    expect(taps, ['keep', 'delete']);
  });

  testWidgets('the source choice goes away once made', (tester) async {
    await _pump(tester, sourceKept: true);

    expect(find.text('Guardar para recortar depois'), findsNothing);
    expect(find.text('Apagar arquivo-fonte'), findsNothing);
  });

  testWidgets(
      'with no track created: the message, "Tentar de novo" and no '
      'source choice (STU-46)', (tester) async {
    final taps = await _pump(tester, created: const []);

    expect(find.text('Nenhuma faixa foi criada.'), findsOneWidget);
    expect(find.text('Apagar arquivo-fonte'), findsNothing);
    expect(find.text('Guardar para recortar depois'), findsNothing);
    expect(find.byType(PrimaryButton), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(taps, ['retry']);
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('360 dp at 130 %, ${theme.brightness.name}: no overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, theme: theme);

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(PrimaryButton)).height,
        greaterThanOrEqualTo(44),
      );
    });
  }
}
