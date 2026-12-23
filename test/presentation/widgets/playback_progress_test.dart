import 'dart:ui' show SemanticsAction;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/playback_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(child: child),
        ),
      ),
    );

PlaybackLoopTrackShape _trackShape(WidgetTester tester) => tester
    .widget<SliderTheme>(find.descendant(
      of: find.byType(PlaybackProgress),
      matching: find.byType(SliderTheme),
    ))
    .data
    .trackShape! as PlaybackLoopTrackShape;

void main() {
  group('PlaybackProgress', () {
    testWidgets('shows the current and total time in m:ss.s', (tester) async {
      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 5300,
        durationMs: 185000,
        onSeek: (_) {},
      )));

      expect(find.text('0:05.3'), findsOneWidget);
      expect(find.text('3:05.0'), findsOneWidget);
    });

    testWidgets('dragging seeks once, on release, to the dropped time',
        (tester) async {
      final seeks = <int>[];
      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 0,
        durationMs: 60000,
        onSeek: seeks.add,
      )));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Slider)));
      await gesture.moveBy(const Offset(2000, 0)); // past the right end
      await tester.pump();

      expect(seeks, isEmpty, reason: 'no seek while the finger is down');
      expect(find.text('1:00.0'), findsNWidgets(2),
          reason: 'the current time follows the drag before release');

      await gesture.up();
      await tester.pump();

      expect(seeks, [60000]);
    });

    // Failure modes (REH-27): the singer can drag the room position; the
    // read-only bar loses the accent fill or the time; the screen reader
    // offers to change it.
    testWidgets('without onSeek it follows the position but cannot be moved',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(const PlaybackProgress(
        positionMs: 30000,
        durationMs: 60000,
      )));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Slider)));
      await gesture.moveBy(const Offset(2000, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(find.text('0:30.0'), findsOneWidget);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNull);
      final theme = tester
          .widget<SliderTheme>(find.descendant(
            of: find.byType(PlaybackProgress),
            matching: find.byType(SliderTheme),
          ))
          .data;
      final colors = AppTheme.light.extension<CantaeColors>()!;
      expect(theme.disabledActiveTrackColor, colors.accent);
      expect(theme.disabledThumbColor, colors.accent);
      final data = tester.getSemantics(find.byType(Slider)).getSemanticsData();
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      expect(data.hasAction(SemanticsAction.decrease), isFalse);
      semantics.dispose();
    });

    testWidgets('loop region is set only when both bounds are given',
        (tester) async {
      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 0,
        durationMs: 100000,
        loopStartMs: 41000,
        onSeek: (_) {},
      )));
      expect(_trackShape(tester).loopStart, isNull);
      expect(_trackShape(tester).loopEnd, isNull);

      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 0,
        durationMs: 100000,
        loopStartMs: 41000,
        loopEndMs: 72000,
        onSeek: (_) {},
      )));
      final colors = AppTheme.light.extension<CantaeColors>()!;
      expect(_trackShape(tester).loopStart, closeTo(0.41, 1e-9));
      expect(_trackShape(tester).loopEnd, closeTo(0.72, 1e-9));
      expect(_trackShape(tester).loopColor, colors.accentTrack);
    });

    testWidgets('shows the caption when given', (tester) async {
      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 0,
        durationMs: 100000,
        caption: 'Repetindo trecho 0:41–1:12',
        onSeek: (_) {},
      )));

      expect(find.text('Repetindo trecho 0:41–1:12'), findsOneWidget);
    });

    testWidgets(
        'regression: the caption times are in Geist Mono, the words are '
        'not (CTL-08)', (tester) async {
      await tester.pumpWidget(_wrap(const PlaybackProgress(
        positionMs: 0,
        durationMs: 100000,
        caption: 'Repetindo trecho 0:41–1:12 · Mestre: Marina',
      )));

      final rich = tester.widget<RichText>(find.text(
        'Repetindo trecho 0:41–1:12 · Mestre: Marina',
        findRichText: true,
      ));
      final spans = <TextSpan>[];
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) spans.add(span);
        return true;
      });
      final mono = CantaeTypography.mono.fontFamily;
      for (final time in ['0:41', '1:12']) {
        final span = spans.singleWhere((s) => s.text == time);
        expect(span.style?.fontFamily, mono, reason: time);
      }
      final words = spans.firstWhere((s) => s.text!.startsWith('Repetindo'));
      expect(words.style?.fontFamily, isNot(mono));
    });

    testWidgets('slider is labelled "Posição da música" with the time value',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(PlaybackProgress(
        positionMs: 5300,
        durationMs: 60000,
        onSeek: (_) {},
      )));

      final node = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Posição da música')));
      expect(node.value, '0:05.3');
      handle.dispose();
    });

    testWidgets('renders under the dark theme', (tester) async {
      await tester.pumpWidget(_wrap(
        PlaybackProgress(positionMs: 0, durationMs: 60000, onSeek: (_) {}),
        theme: AppTheme.dark,
      ));

      expect(tester.takeException(), isNull);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(
          slider.activeColor, AppTheme.dark.extension<CantaeColors>()!.accent);
    });

    testWidgets('360 dp at 130% font: lays out without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PlaybackProgress(
                positionMs: 5300,
                durationMs: 185000,
                loopStartMs: 41000,
                loopEndMs: 72000,
                caption: 'Repetindo trecho 0:41–1:12',
                onSeek: (_) {},
              ),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
    });

    // Regression (telas-sala, SAL-11): at 320 dp and 200 % the two times
    // overflowed their row by 56 dp.
    testWidgets('320 dp at 200% font: the times fit, whole', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PlaybackProgress(positionMs: 52000, durationMs: 178000),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      expect(find.text('0:52.0'), findsOneWidget);
      expect(find.text('2:58.0'), findsOneWidget);
    });
  });
}
