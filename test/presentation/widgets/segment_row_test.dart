import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/studio/segment_rules.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/presentation/providers/studio_notifier.dart'
    show SegmentEdge;
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/segment_row.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-15..19, STU-21, STU-26): a problem shows other words
// than the spec's; the target reads by color only; times are not mm:ss.s in
// Geist Mono or the duration is missing; a typed time is lost or sent with
// the wrong edge; a drag does not reach the field; "Ouvir" and "Parar" call
// the wrong action; a large font at 360 dp overflows; a target is smaller
// than 44 dp.

const _seg = StudioSegment(
  id: 's1',
  startMs: 5000,
  endMs: 65300,
  target: SegmentTarget.naipe(Naipe.soprano),
  order: 0,
);

class _Calls {
  final typed = <(SegmentEdge, String)>[];
  final taps = <String>[];
}

Future<_Calls> _pump(
  WidgetTester tester, {
  StudioSegment segment = _seg,
  List<SegmentIssue> issues = const [],
  bool startInvalid = false,
  bool playing = false,
  ThemeData? theme,
}) async {
  final calls = _Calls();
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SegmentRow(
          segment: segment,
          customNaipes: const [CustomNaipe(id: 'c1', name: 'Solista')],
          issues: issues,
          startInvalid: startInvalid,
          playing: playing,
          onTarget: () => calls.taps.add('target'),
          onType: (edge, text) => calls.typed.add((edge, text)),
          onPreview: () => calls.taps.add('preview'),
          onStop: () => calls.taps.add('stop'),
          onRemove: () => calls.taps.add('remove'),
        ),
      ),
    ),
  ));
  return calls;
}

void main() {
  group('problem messages', () {
    final cases = {
      SegmentIssue.noTarget: 'Escolha o naipe deste trecho.',
      SegmentIssue.tooShort: 'Trecho curto demais (mínimo 0,5 s).',
      SegmentIssue.duplicateTarget:
          'Dois trechos para Soprano. Mude o destino de um deles.',
      SegmentIssue.overlap: 'Trechos sobrepostos',
      SegmentIssue.outOfBounds: 'Tempo inválido.',
    };
    for (final MapEntry(key: issue, value: text) in cases.entries) {
      testWidgets('${issue.name} reads "$text"', (tester) async {
        await _pump(tester, issues: [issue]);
        expect(find.text(text), findsOneWidget);
      });
    }
  });

  testWidgets(
      'an invalid typed time shows "Tempo inválido." under the field '
      '(STU-17)', (tester) async {
    await _pump(tester, startInvalid: true);

    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.decoration!.errorText, 'Tempo inválido.');
    expect(find.text('Tempo inválido.'), findsOneWidget);
  });

  testWidgets('the target reads by its color and its name (STU-21)',
      (tester) async {
    await _pump(tester);

    final badge = tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
    expect(badge.variant, VoicePartBadgeVariant.filled);
    expect(badge.part, VoicePart.soprano);
    expect(find.text('Soprano'), findsOneWidget);
  });

  testWidgets('a division target reads "Soprano 2" with the S2 badge (DIV-17)',
      (tester) async {
    await _pump(tester,
        segment: const StudioSegment(
            id: 's1',
            startMs: 0,
            endMs: 1000,
            target: SegmentTarget.naipe(Naipe.soprano, division: 2),
            order: 0));

    final badge = tester.widget<VoicePartBadge>(find.byType(VoicePartBadge));
    expect(badge.part, VoicePart.soprano);
    expect(badge.division, 2);
    expect(find.text('Soprano 2'), findsOneWidget);
  });

  testWidgets('a custom naipe and the Playback read by name', (tester) async {
    await _pump(tester,
        segment: const StudioSegment(
            id: 's1',
            startMs: 0,
            endMs: 1000,
            target: SegmentTarget.custom('c1'),
            order: 0));
    expect(find.text('Solista'), findsOneWidget);

    await _pump(tester,
        segment: const StudioSegment(
            id: 's1',
            startMs: 0,
            endMs: 1000,
            target: SegmentTarget.playback(),
            order: 0));
    expect(find.text('Playback'), findsOneWidget);
  });

  testWidgets('start, end and duration in mm:ss.s, Geist Mono (STU-21)',
      (tester) async {
    await _pump(tester);

    expect(find.text('00:05.0'), findsOneWidget);
    expect(find.text('01:05.3'), findsOneWidget);
    expect(find.text('01:00.3'), findsOneWidget);
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.style!.fontFamily, CantaeTypography.mono.fontFamily);
    }
    expect(tester.widget<Text>(find.text('01:00.3')).style!.fontFamily,
        CantaeTypography.mono.fontFamily);
  });

  testWidgets('a typed time is sent with its edge (STU-12)', (tester) async {
    final calls = await _pump(tester);

    await tester.enterText(find.byType(TextField).last, '00:09.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);

    expect(calls.typed, [(SegmentEdge.end, '00:09.5')]);
  });

  // Regression #1: a refused time could not be sent again.
  testWidgets('a refused time can be sent again', (tester) async {
    final first = await _pump(tester);
    await tester.enterText(find.byType(TextField).first, '01:10.0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(first.typed, [(SegmentEdge.start, '01:10.0')]);

    final again = await _pump(tester, startInvalid: true);
    await tester.enterText(find.byType(TextField).first, '01:10.0');
    await tester.testTextInput.receiveAction(TextInputAction.done);

    expect(again.typed, [(SegmentEdge.start, '01:10.0')]);
  });

  testWidgets('a dragged limit shows in its field (STU-11)', (tester) async {
    await _pump(tester);
    await _pump(tester,
        segment: const StudioSegment(
          id: 's1',
          startMs: 7200,
          endMs: 65300,
          target: SegmentTarget.naipe(Naipe.soprano),
          order: 0,
        ));

    expect(find.text('00:07.2'), findsOneWidget);
  });

  testWidgets('"Ouvir" previews and "Remover" removes', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.text('Ouvir'));
    await tester.tap(find.text('Remover'));
    await tester.tap(find.text('Soprano'));

    expect(calls.taps, ['preview', 'remove', 'target']);
  });

  testWidgets('while playing, "Parar" stops (STU-26)', (tester) async {
    final calls = await _pump(tester, playing: true);

    expect(find.text('Ouvir'), findsNothing);
    await tester.tap(find.text('Parar'));

    expect(calls.taps, ['stop']);
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
        '360 dp at 130 %, ${theme.brightness.name}: no overflow, '
        'targets at least 44 dp', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester,
          theme: theme, issues: SegmentIssue.values, startInvalid: true);

      expect(tester.takeException(), isNull);
      for (final target in [
        find.widgetWithText(TonalButton, 'Ouvir'),
        find.widgetWithText(TonalButton, 'Remover'),
        find.widgetWithText(InkWell, 'Soprano'),
      ]) {
        final size = tester.getSize(target);
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
      }
    });
  }
}
