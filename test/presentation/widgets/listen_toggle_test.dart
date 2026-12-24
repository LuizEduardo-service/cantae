import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/listen_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

// Failure modes (spec LST-02, 03, 05, 06):
// 1. The listening state shows the muted icon/label, or the other way round.
// 2. A state uses the wrong background or text color.
// 3. Switching state changes the width and pushes the rest of the row.
// 4. The button is shorter than minTouchTarget, or overflows at 200 % text.
// 5. The screen reader hears a plain button, the visible text, or the wrong
//    checked state instead of a switch "Som de {naipe}".
// 6. A tap does nothing.

Widget _wrap(Widget child, {ThemeData? theme, double scale = 1}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

ListenToggle _toggle({required bool listening, VoidCallback? onTap}) =>
    ListenToggle(
      naipeName: 'Tenor',
      listening: listening,
      onTap: onTap ?? () {},
    );

BoxDecoration _decoration(WidgetTester tester) => tester
    .widget<Ink>(find.descendant(
      of: find.byType(ListenToggle),
      matching: find.byType(Ink),
    ))
    .decoration! as BoxDecoration;

Color? _textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

Color? _iconColor(WidgetTester tester) =>
    tester.widget<Icon>(find.byType(Icon)).color;

void main() {
  setUpAll(loadGeistFonts);

  for (final dark in [false, true]) {
    final theme = dark ? AppTheme.dark : AppTheme.light;
    final colors = theme.extension<CantaeColors>()!;
    final name = dark ? 'dark' : 'light';

    testWidgets(
        'listening: speaker, "Ouvir", accentSoft / onAccentSoft '
        '(LST-02, $name)', (tester) async {
      await tester.pumpWidget(_wrap(_toggle(listening: true), theme: theme));

      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
      expect(find.byIcon(Icons.volume_off_rounded), findsNothing);
      expect(find.text('Ouvir'), findsOneWidget);
      expect(find.text('Mudo'), findsNothing);
      expect(_decoration(tester).color, colors.accentSoft);
      expect(_textColor(tester, 'Ouvir'), colors.onAccentSoft);
      expect(_iconColor(tester), colors.onAccentSoft);
    });

    testWidgets(
        'muted: speaker off, "Mudo", fillSecondary / text2 '
        '(LST-03, $name)', (tester) async {
      await tester.pumpWidget(_wrap(_toggle(listening: false), theme: theme));

      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
      expect(find.text('Mudo'), findsOneWidget);
      expect(find.text('Ouvir'), findsNothing);
      expect(_decoration(tester).color, colors.fillSecondary);
      expect(_textColor(tester, 'Mudo'), colors.text2);
      expect(_iconColor(tester), colors.text2);
    });
  }

  for (final scale in layoutMatrixScales) {
    testWidgets(
        'same width in both states, height >= minTouchTarget '
        '(LST-05, scale $scale)', (tester) async {
      await tester.pumpWidget(_wrap(_toggle(listening: true), scale: scale));
      final on = tester.getSize(find.byType(ListenToggle));
      await tester.pumpWidget(_wrap(_toggle(listening: false), scale: scale));
      final off = tester.getSize(find.byType(ListenToggle));

      expect(off.width, on.width);
      expect(on.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(off.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    });
  }

  testWidgets('a switch "Som de Tenor", checked only while listening (LST-06)',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(_toggle(listening: true)));

    final on = tester.getSemantics(find.byType(ListenToggle));
    expect(on.label, 'Som de Tenor');
    expect(on.flagsCollection.isToggled.toBoolOrNull(), isTrue);
    expect(on.flagsCollection.isButton, isFalse);

    await tester.pumpWidget(_wrap(_toggle(listening: false)));
    final off = tester.getSemantics(find.byType(ListenToggle));
    expect(off.label, 'Som de Tenor');
    expect(off.flagsCollection.isToggled.toBoolOrNull(), isFalse);
    handle.dispose();
  });

  testWidgets('tapping calls onTap once', (tester) async {
    var taps = 0;
    await tester
        .pumpWidget(_wrap(_toggle(listening: true, onTap: () => taps++)));

    await tester.tap(find.byType(ListenToggle));

    expect(taps, 1);
  });

  testWidgets(
      'fits, contrast and tap target in every size, scale and theme '
      '(LST-05)', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => Scaffold(
        body: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _toggle(listening: true),
              const SizedBox(width: 8),
              _toggle(listening: false),
            ],
          ),
        ),
      ),
    );
  });
}
