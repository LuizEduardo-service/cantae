import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/l10n/l10n.dart';
import 'package:cantae/presentation/widgets/naipe_labels.dart';
import 'package:cantae/presentation/widgets/track_align_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
      theme: theme ?? AppTheme.light, home: Scaffold(body: child));
}

void main() {
  group('TrackAlignRow', () {
    testWidgets('renders selo, nome, atraso formatado e botões M/S', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.soprano,
            startDelayMs: 1500,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: false,
            solo: false,
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
            onSoloChanged: (_) {},
          ),
        ),
      );

      expect(find.text('Soprano'), findsOneWidget);
      expect(find.text('00:01.5'), findsOneWidget);
      expect(find.text('Atraso'), findsOneWidget);
      expect(find.widgetWithText(InkWell, 'M'), findsOneWidget);
      expect(find.widgetWithText(InkWell, 'S'), findsOneWidget);
    });

    TrackAlignRow row(List<int> sent, {int ms = 0}) => TrackAlignRow(
          naipe: Naipe.soprano,
          startDelayMs: ms,
          position: ValueNotifier(0),
          loopStartMs: 0,
          loopEndMs: 15000,
          trackDurationMs: null,
          muted: false,
          solo: false,
          onOffsetChanged: sent.add,
          onMuteChanged: (_) {},
          onSoloChanged: (_) {},
        );

    testWidgets(
        'typing sends nothing; done sends the delay once in ms (TCF-16)',
        (tester) async {
      final sent = <int>[];
      await tester.pumpWidget(_wrap(row(sent)));

      await tester.enterText(find.byType(TextField), '00015');
      await tester.pump();
      expect(sent, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(sent, [1500]);
    });

    testWidgets('an invalid delay reverts without a call (TCF-18)',
        (tester) async {
      final sent = <int>[];
      await tester.pumpWidget(_wrap(row(sent, ms: 1500)));

      await tester.enterText(find.byType(TextField), '00999');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(sent, isEmpty);
      expect(find.text('00:01.5'), findsOneWidget);
      expect(find.text('Tempo inválido.'), findsOneWidget);
    });

    testWidgets('the screen reader says "Atraso de Soprano" (TCF-16)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(row([])));
      expect(find.bySemanticsLabel('Atraso de Soprano'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('tapping M calls onMuteChanged with the toggled value', (
      tester,
    ) async {
      bool? mutedValue;
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.soprano,
            startDelayMs: 0,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: false,
            solo: false,
            onOffsetChanged: (_) {},
            onMuteChanged: (v) => mutedValue = v,
            onSoloChanged: (_) {},
          ),
        ),
      );

      await tester.tap(find.widgetWithText(InkWell, 'M'));

      expect(mutedValue, isTrue);
    });

    testWidgets('tapping S calls onSoloChanged with the toggled value', (
      tester,
    ) async {
      bool? soloValue;
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.soprano,
            startDelayMs: 0,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: false,
            solo: false,
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
            onSoloChanged: (v) => soloValue = v,
          ),
        ),
      );

      await tester.tap(find.widgetWithText(InkWell, 'S'));

      expect(soloValue, isTrue);
    });

    testWidgets('muted renders the waveform at 25% opacity', (tester) async {
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.soprano,
            startDelayMs: 0,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: true,
            solo: false,
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
            onSoloChanged: (_) {},
          ),
        ),
      );

      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, 0.25);
    });

    testWidgets('solo renders the card with an accent border', (tester) async {
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.soprano,
            startDelayMs: 0,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: false,
            solo: true,
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
            onSoloChanged: (_) {},
          ),
        ),
      );

      final container = tester.widget<Container>(find.byType(Container).first);
      final decoration = container.decoration as BoxDecoration;
      expect(
        decoration.border!.top.color,
        AppTheme.light.extension<CantaeColors>()!.accent,
      );
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          TrackAlignRow(
            naipe: Naipe.contralto,
            startDelayMs: 0,
            position: ValueNotifier(0),
            loopStartMs: 0,
            loopEndMs: 15000,
            trackDurationMs: null,
            muted: false,
            solo: false,
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
            onSoloChanged: (_) {},
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Contralto'), findsOneWidget);
    });
  });

  // Time failure modes (ALT-01..06, 09..11): the delay is not subtracted, or
  // subtracted twice; a negative time before the track enters; "entra em"
  // kept after it enters; the song duration shown instead of the file's; a
  // "/ ?" with no duration; a time past the file's end; the time dimmed
  // with a muted wave; a stale time after the delay or the position moves;
  // the screen reader reads the bare digits or chatters as a live region.
  group('track time', () {
    Widget timed(
      ValueNotifier<int> position, {
      int delay = 0,
      int? duration = 195000,
      bool muted = false,
      Naipe naipe = Naipe.tenor,
    }) =>
        TrackAlignRow(
          naipe: naipe,
          startDelayMs: delay,
          position: position,
          loopStartMs: 0,
          loopEndMs: 15000,
          trackDurationMs: duration,
          muted: muted,
          solo: false,
          onOffsetChanged: (_) {},
          onMuteChanged: (_) {},
          onSoloChanged: (_) {},
        );

    Finder rich(String text) => find.text(text, findRichText: true);

    testWidgets('subtracts each track\'s delay (ALT-01, ALT-02)',
        (tester) async {
      final position = ValueNotifier(5100);
      await tester.pumpWidget(_wrap(Column(children: [
        timed(position, naipe: Naipe.soprano),
        timed(position, delay: 1200, duration: 193800),
      ])));

      expect(rich('0:05.1 / 3:15.0'), findsOneWidget);
      expect(rich('0:03.9 / 3:13.8'), findsOneWidget);
    });

    testWidgets('the digits are Geist Mono (ALT-01)', (tester) async {
      await tester.pumpWidget(_wrap(timed(ValueNotifier(5100))));

      final paragraph = tester.widget<RichText>(rich('0:05.1 / 3:15.0'));
      final spans = <TextSpan>[];
      paragraph.text.visitChildren((span) {
        if (span is TextSpan && (span.text ?? '').contains('0:05.1')) {
          spans.add(span);
        }
        return true;
      });
      expect(spans.single.style!.fontFamily, CantaeTypography.mono.fontFamily);
    });

    testWidgets('before the track enters: 0:00.0 and "entra em" (ALT-03)',
        (tester) async {
      await tester.pumpWidget(_wrap(timed(ValueNotifier(400), delay: 1200)));

      expect(rich('0:00.0 / 3:15.0'), findsOneWidget);
      expect(rich('entra em 0:00.8'), findsOneWidget);
    });

    testWidgets('"entra em" goes away once the track enters (ALT-04)',
        (tester) async {
      final position = ValueNotifier(400);
      await tester.pumpWidget(_wrap(timed(position, delay: 1200)));

      position.value = 1200;
      await tester.pump();

      expect(find.textContaining('entra em', findRichText: true), findsNothing);
      expect(rich('0:00.0 / 3:15.0'), findsOneWidget);
    });

    testWidgets('with no duration only the position shows (ALT-05)',
        (tester) async {
      await tester
          .pumpWidget(_wrap(timed(ValueNotifier(5100), duration: null)));

      expect(rich('0:05.1'), findsOneWidget);
      expect(find.textContaining('/', findRichText: true), findsNothing);
    });

    testWidgets('stops at the file duration (ALT-06)', (tester) async {
      await tester
          .pumpWidget(_wrap(timed(ValueNotifier(200000), duration: 190000)));

      expect(rich('3:10.0 / 3:10.0'), findsOneWidget);
    });

    testWidgets('follows each tick', (tester) async {
      final position = ValueNotifier(5100);
      await tester.pumpWidget(_wrap(timed(position)));

      position.value = 6000;
      await tester.pump();

      expect(rich('0:06.0 / 3:15.0'), findsOneWidget);
    });

    testWidgets('a new delay shows at once, with no tick (ALT-09)',
        (tester) async {
      final position = ValueNotifier(5100);
      await tester.pumpWidget(_wrap(timed(position)));

      await tester.pumpWidget(_wrap(timed(position, delay: 6000)));

      expect(rich('0:00.0 / 3:15.0'), findsOneWidget);
      expect(rich('entra em 0:00.9'), findsOneWidget);
    });

    testWidgets('a muted track keeps the time at full opacity (ALT-10)',
        (tester) async {
      await tester.pumpWidget(_wrap(timed(ValueNotifier(5100), muted: true)));

      final faded = find.ancestor(
        of: rich('0:05.1 / 3:15.0'),
        matching: find.byWidgetPredicate((w) =>
            (w is Opacity && w.opacity < 1) ||
            (w is FadeTransition && w.opacity.value < 1)),
      );
      expect(faded, findsNothing);
    });

    testWidgets('the screen reader reads "Tempo de Tenor: …" (ALT-11)',
        (tester) async {
      final handle = tester.ensureSemantics();
      final position = ValueNotifier(5100);
      await tester
          .pumpWidget(_wrap(timed(position, delay: 1200, duration: 193800)));

      expect(
        find.bySemanticsLabel('Tempo de Tenor: 0:03.9 de 3:13.8'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(
            find.bySemanticsLabel('Tempo de Tenor: 0:03.9 de 3:13.8')),
        isSemantics(isLiveRegion: false),
      );

      position.value = 400;
      await tester.pump();
      expect(find.bySemanticsLabel('Tempo de Tenor: entra em 0:00.8'),
          findsOneWidget);

      await tester.pumpWidget(_wrap(timed(position, duration: null)));
      position.value = 5100;
      await tester.pump();
      expect(find.bySemanticsLabel('Tempo de Tenor: 0:05.1'), findsOneWidget);
      handle.dispose();
    });
  });

  group('TrackAlignDuration', () {
    test('format renders mm:ss.s with no leading zero on minutes', () {
      expect(TrackAlignDuration.format(1500), '0:01.5');
      expect(TrackAlignDuration.format(65400), '1:05.4');
    });
  });

  group('with Geist', () {
    setUpAll(loadGeistFonts);

    for (final width in [360.0, 390.0]) {
      testWidgets('at $width dp no naipe name breaks beside the delay (TCF-26)',
          (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_wrap(SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            for (final naipe in Naipe.values)
              TrackAlignRow(
                naipe: naipe,
                startDelayMs: 0,
                position: ValueNotifier(0),
                loopStartMs: 0,
                loopEndMs: 15000,
                trackDurationMs: null,
                muted: false,
                solo: false,
                onOffsetChanged: (_) {},
                onMuteChanged: (_) {},
                onSoloChanged: (_) {},
              ),
          ]),
        )));
        for (final naipe in Naipe.values) {
          final name = tester.renderObject<RenderParagraph>(
              find.text(naipeLabel(l10nPtBr, naipe)));
          expect(name.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(name.size.width + 0.5),
              reason: '${naipe.name} breaks');
        }
      });
    }
  });
}
