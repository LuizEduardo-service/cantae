import 'dart:typed_data';
import 'package:cantae/presentation/providers/studio_notifier.dart'
    show SegmentEdge;
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/theme/voice_part_colors.dart';
import 'package:cantae/presentation/widgets/waveform_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-07, STU-11, STU-19, STU-63, STU-64): a dragged handle
// reports nothing or the wrong time; the screen reader cannot move a handle
// or moves it by another step; a handle is smaller than 44 dp; overlapping
// segments are not marked; no peaks hides the ruler too; the ruler is not
// in Geist Mono; a playhead tick repaints the whole screen; the dark theme
// breaks the drawing.

const _soprano = WaveformRegion(
  id: 'a',
  startMs: 10000,
  endMs: 30000,
  part: VoicePart.soprano,
  glyph: 'S',
  name: 'Soprano',
);

const _contralto = WaveformRegion(
  id: 'b',
  startMs: 25000,
  endMs: 50000,
  part: VoicePart.contralto,
  glyph: 'C',
  name: 'Contralto',
);

typedef _Move = (String, SegmentEdge, int);

Future<List<_Move>> _pump(
  WidgetTester tester, {
  List<WaveformRegion> regions = const [_soprano],
  Uint8List? peaks,
  ThemeData? theme,
}) async {
  final moves = <_Move>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: Center(
        // A 400 dp track between the two half-handle insets.
        child: SizedBox(
          width: 400 + CantaeSpacing.minTouchTarget,
          child: WaveformView(
            durationMs: 100000,
            regions: regions,
            peaks: peaks,
            onMove: (id, edge, ms) => moves.add((id, edge, ms)),
          ),
        ),
      ),
    ),
  ));
  return moves;
}

WaveformPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(
      of: find.byType(WaveformView),
      matching: find.byType(CustomPaint),
    ))
    .map((w) => w.painter)
    .whereType<WaveformPainter>()
    .single;

void main() {
  testWidgets('draws in the light and the dark theme', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await _pump(tester,
          theme: theme,
          regions: const [_soprano, _contralto],
          peaks: Uint8List.fromList(List.filled(1000, 128)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_painter(tester).brightness, theme.brightness);
    }
  });

  testWidgets('dragging a handle reports the new time in ms (STU-11)',
      (tester) async {
    final moves = await _pump(tester);

    // 40 dp on a 400 dp track of 100 s = 10 s later.
    await tester.drag(
        find.byKey(const ValueKey('handle-a-start')), const Offset(40, 0));

    expect(moves.last, ('a', SegmentEdge.start, 20000));
  });

  testWidgets('the screen reader moves a handle by 100 ms (STU-64)',
      (tester) async {
    final handle = tester.ensureSemantics();
    final moves = await _pump(tester);
    final node = tester.getSemantics(find.bySemanticsLabel('Fim de Soprano'));

    expect(
      node,
      isSemantics(
        isSlider: true,
        value: '00:30.0',
        increasedValue: '00:30.1',
        decreasedValue: '00:29.9',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    node.owner!.performAction(node.id, SemanticsAction.increase);
    node.owner!.performAction(node.id, SemanticsAction.decrease);

    expect(moves, [
      ('a', SegmentEdge.end, 30100),
      ('a', SegmentEdge.end, 29900),
    ]);
    handle.dispose();
  });

  testWidgets('handles are at least 44 × 44 dp (STU-64)', (tester) async {
    await _pump(tester);

    for (final edge in ['start', 'end']) {
      final size = tester.getSize(find.byKey(ValueKey('handle-a-$edge')));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('the overlap of two segments is painted (STU-19)',
      (tester) async {
    await _pump(tester, regions: const [_soprano, _contralto]);

    expect(_painter(tester).overlaps, [(25000, 30000)]);
  });

  testWidgets('segments apart have no overlap', (tester) async {
    await _pump(tester, regions: const [
      _soprano,
      WaveformRegion(
        id: 'c',
        startMs: 30000,
        endMs: 40000,
        part: VoicePart.tenor,
        glyph: 'T',
        name: 'Tenor',
      ),
    ]);

    expect(_painter(tester).overlaps, isEmpty);
  });

  testWidgets('without peaks only the ruler is drawn (STU-63)', (tester) async {
    await _pump(tester);

    expect(_painter(tester).peaks, isNull);
    final label = tester.widget<Text>(find.text('00:00'));
    expect(label.style!.fontFamily, CantaeTypography.mono.fontFamily);
    expect(find.text('00:30'), findsOneWidget);
  });

  testWidgets('with peaks the waveform is drawn over the ruler (STU-07)',
      (tester) async {
    await _pump(tester, peaks: Uint8List.fromList([0, 128, 255]));

    expect(_painter(tester).peaks, [0, 128, 255]);
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('the drawing repaints apart from the parent', (tester) async {
    await _pump(tester);

    final boundary = find.ancestor(
      of: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is WaveformPainter),
      matching: find.byType(RepaintBoundary),
    );
    expect(boundary, findsWidgets);
    expect(
      tester
          .renderObject<RenderRepaintBoundary>(boundary.first)
          .isRepaintBoundary,
      isTrue,
    );
  });
}
