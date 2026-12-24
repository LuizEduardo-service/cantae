import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/l10n/l10n.dart';
import 'package:cantae/presentation/widgets/listen_toggle.dart';
import 'package:cantae/presentation/widgets/mute_solo_toggle.dart';
import 'package:cantae/presentation/widgets/naipe_labels.dart';
import 'package:cantae/presentation/widgets/time_code_field.dart';
import 'package:cantae/presentation/widgets/track_align_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

/// Paint stores colours as 8-bit ints; compare them that way.
Color _opaque(Color c) => Color(c.toARGB32());

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
      theme: theme ?? AppTheme.light, home: Scaffold(body: child));
}

void main() {
  group('TrackAlignRow', () {
    // Failure modes (LST-01, 04, 07, 10): the old M/S buttons remain; a tap
    // sends the current state instead of the opposite; the name keeps the
    // full-contrast color while muted, or goes gray while listening; the
    // card border changes with the state.
    TrackAlignRow sound({required bool muted, ValueChanged<bool>? onMute}) =>
        TrackAlignRow(
          naipe: Naipe.soprano,
          startDelayMs: 1500,
          position: ValueNotifier(0),
          loopStartMs: 0,
          loopEndMs: 15000,
          trackDurationMs: null,
          muted: muted,
          onOffsetChanged: (_) {},
          onMuteChanged: onMute ?? (_) {},
        );

    testWidgets('renders selo, nome, atraso and one sound button (LST-01)', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(sound(muted: false)));

      expect(find.text('Soprano'), findsOneWidget);
      expect(find.text('00:01.5'), findsOneWidget);
      expect(find.text('Atraso'), findsOneWidget);
      expect(find.byType(ListenToggle), findsOneWidget);
      expect(find.text('Ouvir'), findsOneWidget);
      expect(find.byType(MuteSoloToggle), findsNothing);
      expect(find.text('M'), findsNothing);
    });

    TrackAlignRow row(List<int> sent, {int ms = 0}) => TrackAlignRow(
          naipe: Naipe.soprano,
          startDelayMs: ms,
          position: ValueNotifier(0),
          loopStartMs: 0,
          loopEndMs: 15000,
          trackDurationMs: null,
          muted: false,
          onOffsetChanged: sent.add,
          onMuteChanged: (_) {},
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

    for (final muted in [false, true]) {
      testWidgets(
          'one tap asks for the opposite state, muted: $muted '
          '(LST-04)', (tester) async {
        final sent = <bool>[];
        await tester.pumpWidget(_wrap(sound(muted: muted, onMute: sent.add)));

        await tester.tap(find.byType(ListenToggle));

        expect(sent, [!muted]);
      });
    }

    testWidgets('the button reads the row state: listening or muted',
        (tester) async {
      await tester.pumpWidget(_wrap(sound(muted: true)));
      expect(tester.widget<ListenToggle>(find.byType(ListenToggle)).listening,
          isFalse);
      expect(find.text('Mudo'), findsOneWidget);

      await tester.pumpWidget(_wrap(sound(muted: false)));
      expect(tester.widget<ListenToggle>(find.byType(ListenToggle)).listening,
          isTrue);
    });

    testWidgets('muted renders the waveform at 25% opacity', (tester) async {
      await tester.pumpWidget(_wrap(sound(muted: true)));

      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, 0.25);
    });

    for (final dark in [false, true]) {
      final theme = dark ? AppTheme.dark : AppTheme.light;
      final colors = theme.extension<CantaeColors>()!;
      testWidgets(
          'name in text2 when muted, text when listening (LST-07, '
          '${dark ? 'dark' : 'light'})', (tester) async {
        Color? nameColor() =>
            tester.widget<Text>(find.text('Soprano')).style?.color;

        await tester.pumpWidget(_wrap(sound(muted: true), theme: theme));
        expect(nameColor(), colors.text2);

        await tester.pumpWidget(_wrap(sound(muted: false), theme: theme));
        expect(nameColor(), colors.text);
      });
    }

    for (final muted in [false, true]) {
      testWidgets(
          'the card border is always divider, 1 dp, muted: $muted '
          '(LST-10)', (tester) async {
        await tester.pumpWidget(_wrap(sound(muted: muted)));

        final container =
            tester.widget<Container>(find.byType(Container).first);
        final border = (container.decoration as BoxDecoration).border!;
        expect(border.top.color,
            AppTheme.light.extension<CantaeColors>()!.divider);
        expect(border.top.width, 1);
      });
    }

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
            onOffsetChanged: (_) {},
            onMuteChanged: (_) {},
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
          onOffsetChanged: (_) {},
          onMuteChanged: (_) {},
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

  // Waveform failure modes (ALT-12..16, 19): the needle ignores the range
  // (or runs past it); the bars keep the old fixed shift instead of where
  // the track enters in the range; a delay before the Início still leaves a
  // gap; a delay past the Fim still draws bars; played and unplayed bars
  // share a colour; a muted row's needle stays bright; a range or delay
  // change keeps the old bars; a tick rebuilds the row's header.
  group('waveform', () {
    final colors = AppTheme.light.extension<CantaeColors>()!;

    Widget waved(
      ValueNotifier<int> position, {
      int delay = 0,
      int start = 0,
      int end = 15000,
      bool muted = false,
    }) =>
        TrackAlignRow(
          naipe: Naipe.tenor,
          startDelayMs: delay,
          position: position,
          loopStartMs: start,
          loopEndMs: end,
          trackDurationMs: 195000,
          muted: muted,
          onOffsetChanged: (_) {},
          onMuteChanged: (_) {},
        );

    final wave = find.byKey(const ValueKey('trackWave'));

    /// Bars (rounded rects) and the needle (plain rect) as painted, in the
    /// waveform's own coordinates.
    ({List<(Rect, Color)> bars, Rect? needle, Color? needleColor, double width})
        painted(WidgetTester tester) {
      final box = tester.renderObject<RenderCustomPaint>(wave);
      final canvas = TestRecordingCanvas();
      box.painter!.paint(canvas, box.size);
      final bars = <(Rect, Color)>[];
      Rect? needle;
      Color? needleColor;
      for (final call in canvas.invocations) {
        final args = call.invocation.positionalArguments;
        if (call.invocation.memberName == #drawRRect) {
          bars.add((
            (args[0] as RRect).outerRect,
            _opaque((args[1] as Paint).color)
          ));
        } else if (call.invocation.memberName == #drawRect) {
          needle = args[0] as Rect;
          needleColor = _opaque((args[1] as Paint).color);
        }
      }
      return (
        bars: bars,
        needle: needle,
        needleColor: needleColor,
        width: box.size.width
      );
    }

    testWidgets('the needle sits at its place in the range (ALT-12)',
        (tester) async {
      final position = ValueNotifier(9000);
      await tester.pumpWidget(_wrap(waved(position, start: 3000)));

      var p = painted(tester);
      expect(p.needle!.center.dx, closeTo(p.width / 2, 1.5));
      expect(p.needleColor, _opaque(colors.text));

      position.value = 20000;
      await tester.pump();
      p = painted(tester);
      expect(p.needle!.right, lessThanOrEqualTo(p.width + 0.01));
      expect(p.needle!.center.dx, closeTo(p.width, 1.5));

      position.value = 1000;
      await tester.pump();
      p = painted(tester);
      expect(p.needle!.left, greaterThanOrEqualTo(0));
      expect(p.needle!.center.dx, closeTo(0, 1.5));
    });

    testWidgets('the bars start where the track enters (ALT-13)',
        (tester) async {
      await tester.pumpWidget(_wrap(waved(ValueNotifier(0), delay: 1200)));
      var p = painted(tester);
      final firstLeft =
          p.bars.map((b) => b.$1.left).reduce((a, b) => a < b ? a : b);
      expect(firstLeft, greaterThanOrEqualTo(p.width * 0.08 - 0.01));
      expect(firstLeft, lessThan(p.width * 0.08 + p.width / 32 + 0.01));

      await tester.pumpWidget(
          _wrap(waved(ValueNotifier(2000), delay: 1200, start: 2000)));
      p = painted(tester);
      expect(p.bars.map((b) => b.$1.left).reduce((a, b) => a < b ? a : b),
          lessThan(p.width / 32));

      await tester.pumpWidget(_wrap(waved(ValueNotifier(0), delay: 15000)));
      expect(painted(tester).bars, isEmpty);
    });

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets(
          'played bars are accent, the rest text3 (ALT-14, '
          '${theme.brightness.name})', (tester) async {
        final palette = theme.extension<CantaeColors>()!;
        await tester
            .pumpWidget(_wrap(waved(ValueNotifier(7500)), theme: theme));

        final p = painted(tester);
        final needleX = p.needle!.center.dx;
        for (final (rect, color) in p.bars) {
          expect(
              color,
              _opaque(
                  rect.center.dx <= needleX ? palette.accent : palette.text3));
        }
        expect(
            p.bars.where((b) => b.$2 == _opaque(palette.accent)), isNotEmpty);
        expect(p.bars.where((b) => b.$2 == _opaque(palette.text3)), isNotEmpty);
      });
    }

    testWidgets('the waveform repaints on its own layer', (tester) async {
      await tester.pumpWidget(_wrap(waved(ValueNotifier(0))));

      expect(
        find.ancestor(
          of: wave,
          matching: find.descendant(
              of: find.byType(TrackAlignRow),
              matching: find.byType(RepaintBoundary)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('muted: waveform and needle at 25% (ALT-15)', (tester) async {
      await tester.pumpWidget(_wrap(waved(ValueNotifier(7500), muted: true)));

      final opacity = tester.widget<Opacity>(
          find.ancestor(of: wave, matching: find.byType(Opacity)));
      expect(opacity.opacity, 0.25);
    });

    testWidgets('a new range or delay moves the bars (ALT-16)', (tester) async {
      final position = ValueNotifier(0);
      await tester.pumpWidget(_wrap(waved(position, delay: 3000)));
      double first() => painted(tester)
          .bars
          .map((b) => b.$1.left)
          .reduce((a, b) => a < b ? a : b);
      final at3000 = first();

      await tester.pumpWidget(_wrap(waved(position, delay: 6000)));
      expect(first(), greaterThan(at3000));

      await tester.pumpWidget(_wrap(waved(position, delay: 6000, end: 30000)));
      expect(first(), lessThan(at3000 + 0.01 + painted(tester).width / 32));
    });

    // Behind its RepaintBoundary the idle wave gets no ticks: only
    // shouldRepaint makes a new delay or range reach the screen (ALT-16).
    testWidgets('a new delay, Início or Fim repaints the wave (ALT-16)',
        (tester) async {
      final position = ValueNotifier(0);
      CustomPainter painter() =>
          tester.renderObject<RenderCustomPaint>(wave).painter!;
      Future<void> expectRepaint(Widget row) async {
        final before = painter();
        await tester.pumpWidget(_wrap(row));
        expect(painter().shouldRepaint(before), isTrue);
      }

      await tester.pumpWidget(_wrap(waved(position, delay: 3000)));
      await expectRepaint(waved(position, delay: 6000));
      await expectRepaint(waved(position, delay: 6000, start: 1000));
      await expectRepaint(
          waved(position, delay: 6000, start: 1000, end: 30000));

      final before = painter();
      await tester.pumpWidget(
          _wrap(waved(position, delay: 6000, start: 1000, end: 30000)));
      expect(painter().shouldRepaint(before), isFalse);
    });

    testWidgets('a tick redraws the time but not the header (ALT-19)',
        (tester) async {
      final position = ValueNotifier(0);
      await tester.pumpWidget(_wrap(waved(position)));
      final badge = tester.widget(find.byType(NaipeBadge));
      final waveWidget = tester.widget(wave);

      for (var ms = 100; ms <= 1000; ms += 100) {
        position.value = ms;
        await tester.pump();
      }

      expect(identical(tester.widget(find.byType(NaipeBadge)), badge), isTrue);
      expect(identical(tester.widget(wave), waveWidget), isTrue);
      expect(find.text('0:01.0 / 3:15.0', findRichText: true), findsOneWidget);
      expect(painted(tester).needle!.center.dx,
          closeTo(painted(tester).width * 1000 / 15000, 1.5));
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

    // Failure modes (LST-08): delay and button split, one beside the name and
    // the other below; they leave the right edge; they overlap when stacked;
    // a layout overflow; on a common phone at 100 % they drop below for no
    // reason (spec: no visual change at the common width).
    for (final width in [320.0, 390.0]) {
      for (final scale in layoutMatrixScales) {
        testWidgets(
            'delay and button move together, right-aligned, at '
            '$width dp, font $scale (LST-08)', (tester) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = Size(width, 4000);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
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
                      muted: naipe.index.isEven,
                      onOffsetChanged: (_) {},
                      onMuteChanged: (_) {},
                    ),
                ]),
              ),
            ),
          ));
          expect(tester.takeException(), isNull);

          for (final naipe in Naipe.values) {
            final row = find.ancestor(
                of: find.text(naipeLabel(l10nPtBr, naipe)),
                matching: find.byType(TrackAlignRow));
            Rect rectOf(Type type) => tester
                .getRect(find.descendant(of: row, matching: find.byType(type)));
            final card = tester.getRect(row);
            final name = tester.getRect(find.text(naipeLabel(l10nPtBr, naipe)));
            final delay = rectOf(TimeCodeField);
            final toggle = rectOf(ListenToggle);
            final below = toggle.top >= name.bottom;
            final why = '${naipe.name} at $width dp, font $scale';

            expect(delay.top >= name.bottom, below, reason: '$why: split');
            // Card padding (space3) plus its 1 dp border.
            expect(toggle.right, closeTo(card.right - 13, 0.5), reason: why);
            if (delay.bottom <= toggle.top) {
              expect(delay.right, closeTo(toggle.right, 0.5), reason: why);
            } else {
              expect(delay.right, lessThanOrEqualTo(toggle.left), reason: why);
            }
            // "Mezzo-soprano" already dropped below with M/S (its name needs
            // more than the old 76 dp and the new 92 dp).
            if (width == 390 && scale == 1.0 && naipe != Naipe.mezzoSoprano) {
              expect(below, isFalse, reason: '$why: dropped at common width');
            }
          }
        });
      }
    }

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
                onOffsetChanged: (_) {},
                onMuteChanged: (_) {},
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
