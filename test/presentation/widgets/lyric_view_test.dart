import 'package:cantae/domain/audio/lyric_cursor.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/voice_part_colors.dart';
import 'package:cantae/presentation/widgets/lyric_view.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';

const _lines = [
  LyricLine(text: 'Ave verum corpus', onsetMs: 2000),
  LyricLine(
    text: 'natum de Maria Virgine',
    onsetMs: 5000,
    naipe: Naipe.tenor,
    dynamics: 'piano',
  ),
  LyricLine(text: 'vere passum immolatum', onsetMs: 9000),
];

Widget _view(
  List<LyricLine> lines,
  int positionMs, {
  ThemeData? theme,
  Naipe? userVoicePart,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: LyricView(
          lines: lines,
          cursor: LyricCursor.at(lines, positionMs),
          userVoicePart: userVoicePart,
        ),
      ),
    );

void main() {
  group('LyricView', () {
    testWidgets('before the first line: only "Próxima" and the first line',
        (tester) async {
      await tester.pumpWidget(_view(_lines, 1000));

      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('Ave verum corpus'), findsOneWidget);
      expect(find.text('natum de Maria Virgine'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Linha atual')), findsNothing);
    });

    testWidgets('middle: past line, active card and the next line',
        (tester) async {
      await tester.pumpWidget(_view(_lines, 6000));

      expect(find.text('Ave verum corpus'), findsOneWidget);
      expect(find.text('natum de Maria Virgine'), findsOneWidget);
      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('vere passum immolatum'), findsOneWidget);
    });

    testWidgets('on the last line there is no "Próxima"', (tester) async {
      await tester.pumpWidget(_view(_lines, 60000));

      expect(find.text('vere passum immolatum'), findsOneWidget);
      expect(find.text('Próxima'), findsNothing);
    });

    testWidgets('active line with naipe and dinâmica: selo + "Tenor · piano"',
        (tester) async {
      await tester.pumpWidget(_view(_lines, 6000));

      expect(find.byType(VoicePartBadge), findsOneWidget);
      expect(find.text('Tenor · piano'), findsOneWidget);
    });

    testWidgets('naipe only: selo + naipe name; dinâmica only: its text',
        (tester) async {
      const naipeOnly = [
        LyricLine(text: 'Ave', onsetMs: 0, naipe: Naipe.soprano),
      ];
      await tester.pumpWidget(_view(naipeOnly, 100));
      expect(find.byType(VoicePartBadge), findsOneWidget);
      expect(find.text('Soprano'), findsOneWidget);

      const dynamicsOnly = [
        LyricLine(text: 'Ave', onsetMs: 0, dynamics: 'forte')
      ];
      await tester.pumpWidget(_view(dynamicsOnly, 100));
      expect(find.byType(VoicePartBadge), findsNothing);
      expect(find.text('forte'), findsOneWidget);
    });

    testWidgets('the active line is a live region labelled "Linha atual"',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_view(_lines, 6000));

      final node =
          tester.getSemantics(find.bySemanticsLabel(RegExp('Linha atual')));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      expect(node.label, contains('natum de Maria Virgine'));
      handle.dispose();
    });

    // Failure modes (REH-37): "Próxima é sua" shows for another naipe's
    // line, or without a chosen naipe; it is missing when the next line is
    // the person's; it is told by color only.
    testWidgets(
        '"Próxima é sua" when the next line is in the person naipe (REH-37)',
        (tester) async {
      await tester.pumpWidget(_view(_lines, 2500, userVoicePart: Naipe.tenor));

      expect(find.text('Próxima é sua'), findsOneWidget);
      expect(find.text('Próxima'), findsNothing);
      final label = tester.widget<Text>(find.text('Próxima é sua'));
      expect(
        label.style?.color,
        VoicePartColors.of(VoicePart.tenor, Brightness.light).background,
      );
    });

    testWidgets('plain "Próxima" for another naipe or with none chosen',
        (tester) async {
      await tester
          .pumpWidget(_view(_lines, 2500, userVoicePart: Naipe.soprano));
      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('Próxima é sua'), findsNothing);

      await tester.pumpWidget(_view(_lines, 2500));
      expect(find.text('Próxima'), findsOneWidget);
      expect(find.text('Próxima é sua'), findsNothing);
    });

    testWidgets('"Próxima é sua" in the dark theme', (tester) async {
      await tester.pumpWidget(_view(_lines, 2500,
          theme: AppTheme.dark, userVoicePart: Naipe.tenor));

      expect(tester.takeException(), isNull);
      expect(find.text('Próxima é sua'), findsOneWidget);
    });

    testWidgets('renders under the dark theme', (tester) async {
      await tester.pumpWidget(_view(_lines, 6000, theme: AppTheme.dark));

      expect(tester.takeException(), isNull);
      expect(find.text('Tenor · piano'), findsOneWidget);
    });

    testWidgets('360 dp at 130% font: long lines wrap without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const long = [
        LyricLine(text: 'Ave verum corpus natum de Maria Virgine', onsetMs: 0),
        LyricLine(
          text: 'vere passum immolatum in cruce pro homine',
          onsetMs: 4000,
          naipe: Naipe.contralto,
          dynamics: 'crescendo até o forte',
        ),
        LyricLine(text: 'cuius latus perforatum fluxit aqua', onsetMs: 8000),
      ];

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            // The screen puts LyricView in its scrollable body.
            body: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LyricView(lines: long, cursor: LyricCursor.at(long, 5000)),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
    });
    // SAL-09: in a lyrics area shorter than its content, the current line
    // stays fully in view as the song advances; off, nothing scrolls.
    group('keepCurrentInView', () {
      const viewport = 200.0;

      Widget scrolled(int positionMs, {required bool keep}) => MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  height: viewport,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // Banners above the lyrics push them out of view.
                        const SizedBox(height: 2 * viewport),
                        LyricView(
                          lines: _lines,
                          cursor: LyricCursor.at(_lines, positionMs),
                          keepCurrentInView: keep,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );

      // The current line's card.
      void expectInView(WidgetTester tester, String text) {
        final line = tester.getRect(find
            .ancestor(of: find.text(text), matching: find.byType(Container))
            .first);
        expect(line.top, greaterThanOrEqualTo(0), reason: text);
        expect(line.bottom, lessThanOrEqualTo(viewport), reason: text);
      }

      testWidgets('on: each new current line ends fully in view',
          (tester) async {
        for (final (ms, text) in [
          (3000, 'Ave verum corpus'),
          (6000, 'natum de Maria Virgine'),
          (9500, 'vere passum immolatum'),
        ]) {
          await tester.pumpWidget(scrolled(ms, keep: true));
          await tester.pump();
          expectInView(tester, text);
        }
      });

      testWidgets('off (the default): the scroll position does not move',
          (tester) async {
        await tester.pumpWidget(scrolled(6000, keep: false));
        await tester.pump();

        final position =
            tester.state<ScrollableState>(find.byType(Scrollable)).position;
        expect(position.pixels, 0);
      });
    });
  });
  // SAL-09: the lyrics area a room keeps is the current-line card's real
  // height, at each scale, roomy or compact, with the real Geist font.
  group('currentLineHeight, real font', () {
    setUpAll(loadGeistFonts);

    for (final scale in [1.0, 1.3, 2.0]) {
      for (final compact in [false, true]) {
        testWidgets(
            'matches the card of a line with a naipe at $scale '
            '${compact ? 'compact' : 'roomy'}', (tester) async {
          const line = LyricLine(
              text: 'natum de Maria Virgine',
              onsetMs: 1000,
              naipe: Naipe.tenor);
          late BuildContext context;
          await tester.pumpWidget(MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 280,
                    child: Builder(builder: (c) {
                      context = c;
                      return LyricView(
                        lines: const [line],
                        cursor: LyricCursor.at(const [line], 1500),
                        compact: compact,
                      );
                    }),
                  ),
                ),
              ),
            ),
          ));

          final text = find.text(line.text);
          final paragraph = tester.renderObject<RenderParagraph>(text);
          final lines = (paragraph.size.height /
                  paragraph.getMaxIntrinsicHeight(double.infinity))
              .round();
          expect(lines, greaterThanOrEqualTo(2));
          final card =
              find.ancestor(of: text, matching: find.byType(Container)).first;
          expect(
              tester.getSize(card).height,
              closeTo(
                  LyricView.currentLineHeight(context,
                      lines: lines, compact: compact),
                  0.5));
        });
      }
    }
  });
}
