import 'dart:ui' show CheckedState;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/voice_part_colors.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child, {ThemeData? theme}) =>
    tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    ));

BoxDecoration _card(WidgetTester tester, String label) => tester
    .widget<Container>(find
        .descendant(
          of: find.widgetWithText(ChoiceTile, label),
          matching: find.byType(Container),
        )
        .first)
    .decoration! as BoxDecoration;

Color? _borderColor(WidgetTester tester, String label) =>
    (_card(tester, label).border! as Border).top.color;

/// The onboarding's 2×2 naipe grid (PRF-04).
Widget _grid(String? selected) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          for (final row in const [
            [
              ('Soprano', VoicePart.soprano),
              ('Contralto', VoicePart.contralto)
            ],
            [('Tenor', VoicePart.tenor), ('Baixo', VoicePart.baixo)],
          ])
            Row(
              children: [
                for (final (label, part) in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ChoiceTile(
                        label: label,
                        voicePart: part,
                        selected: selected == label,
                        onChanged: (_) {},
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

void main() {
  group('ChoiceTile', () {
    testWidgets('unselected: surface card without the accent border',
        (tester) async {
      await _pump(
        tester,
        ChoiceTile(label: 'Tenor', selected: false, onChanged: (_) {}),
      );
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(find.text('Tenor'), findsOneWidget);
      expect(_card(tester, 'Tenor').color, colors.surface);
      expect(_borderColor(tester, 'Tenor'), isNot(colors.accent));
    });

    testWidgets('selected: 2 px accent border', (tester) async {
      await _pump(
        tester,
        ChoiceTile(label: 'Tenor', selected: true, onChanged: (_) {}),
      );
      final colors = AppTheme.light.extension<CantaeColors>()!;
      final border = _card(tester, 'Tenor').border! as Border;

      expect(border.top.color, colors.accent);
      expect(border.top.width, 2);
    });

    testWidgets('shows the naipe color dot next to the name (PRF-04)',
        (tester) async {
      await _pump(
        tester,
        ChoiceTile(
          label: 'Tenor',
          voicePart: VoicePart.tenor,
          selected: false,
          onChanged: (_) {},
        ),
      );

      final dots = tester.widgetList<Container>(find.byType(Container)).where(
          (c) =>
              c.decoration is BoxDecoration &&
              (c.decoration! as BoxDecoration).shape == BoxShape.circle &&
              (c.decoration! as BoxDecoration).color ==
                  VoicePartColors.of(VoicePart.tenor, Brightness.light)
                      .background);
      expect(dots, hasLength(1));
    });

    testWidgets('tap on an unselected tile asks to select it', (tester) async {
      final calls = <bool>[];
      await _pump(
        tester,
        ChoiceTile(label: 'Tenor', selected: false, onChanged: calls.add),
      );

      await tester.tap(find.byType(ChoiceTile));

      expect(calls, [true]);
    });

    testWidgets('tap on the selected tile clears it (PRF-44)', (tester) async {
      final calls = <bool>[];
      await _pump(
        tester,
        ChoiceTile(label: 'Tenor', selected: true, onChanged: calls.add),
      );

      await tester.tap(find.byType(ChoiceTile));

      expect(calls, [false]);
    });

    testWidgets('reads as a radio with its checked state (PRF-51)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _grid('Tenor'));

      final tenor = tester.getSemantics(find.bySemanticsLabel('Tenor'));
      expect(tenor.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(tenor.flagsCollection.isChecked, CheckedState.isTrue);
      final baixo = tester.getSemantics(find.bySemanticsLabel('Baixo'));
      expect(baixo.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(baixo.flagsCollection.isChecked, CheckedState.isFalse);
      handle.dispose();
    });

    testWidgets(
        'a destructive tile marks its choice in dangerSolid and its '
        'label in onDanger (PKG-21)', (tester) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final colors = theme.extension<CantaeColors>()!;
        await _pump(
          tester,
          ChoiceTile(
            label: 'Substituir a minha',
            selected: true,
            destructive: true,
            onChanged: (_) {},
          ),
          theme: theme,
        );
        await tester.pumpAndSettle();

        expect(_borderColor(tester, 'Substituir a minha'), colors.dangerSolid);
        expect(
          tester.widget<Text>(find.text('Substituir a minha')).style!.color,
          colors.onDanger,
        );
      }
    });

    testWidgets('is at least 56 dp high, above the 44 dp target',
        (tester) async {
      await _pump(
        tester,
        ChoiceTile(label: 'Tenor', selected: false, onChanged: (_) {}),
      );

      final size = tester.getSize(find.byType(ChoiceTile));
      expect(size.height, greaterThanOrEqualTo(56));
      expect(size.width, greaterThanOrEqualTo(44));
    });

    // Regression (phase 3 review): the selection border animated even when
    // the system asks to reduce motion (AGENTS.md).
    testWidgets('selection changes without animation under reduce motion',
        (tester) async {
      Widget app(bool selected) => MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: ChoiceTile(
                  label: 'Tenor',
                  selected: selected,
                  onChanged: (_) {},
                ),
              ),
            ),
          );
      await tester.pumpWidget(app(false));

      await tester.pumpWidget(app(true));

      expect(
        tester
            .widget<AnimatedContainer>(find.byType(AnimatedContainer))
            .duration,
        Duration.zero,
      );
    });

    testWidgets('renders under the dark theme with its tokens', (tester) async {
      await _pump(
        tester,
        ChoiceTile(
          label: 'Contralto',
          voicePart: VoicePart.contralto,
          selected: true,
          onChanged: (_) {},
        ),
        theme: AppTheme.dark,
      );
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      expect(_card(tester, 'Contralto').color, colors.surface);
      expect(_borderColor(tester, 'Contralto'), colors.accent);
    });

    testWidgets('the 2×2 grid fits 360 dp at 130 % font', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, _grid('Contralto'));

      expect(tester.takeException(), isNull);
      expect(find.text('Contralto'), findsOneWidget);
    });
  });
}
