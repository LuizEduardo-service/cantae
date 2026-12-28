// Failure modes the footer pair must handle (CLAUDE.md: failure-first):
// 1. At normal font it stacks anyway and wastes the footer's height.
// 2. It stays side by side when a one-word label would be cut (LMX-01:
//    "Voltar" at 320 dp and 200 %).
// 3. Stacked, the primary ends on top, away from the thumb.
// 4. Side by side, the split is not the 1:2 of the footers it replaces.
// 5. A tap misses a button in either arrangement.
// 6. Its reported height is wrong, so the footer overlaps the content.
// 7. Two equal buttons (Modo solo: loop · Metrônomo, LMX-07) get 1:2, or
//    stay side by side when "Metrônomo" would be cut.
// 8. Side by side, a label that wraps makes one button taller than the
//    other (ui-reviewer: "Marcar início do loop" · "Metrônomo", LMX-29).
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/footer_button_pair.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Future<(List<String>, Key)> _pump(
  WidgetTester tester, {
  required double width,
  required double scale,
  int secondFlex = 2,
  String firstLabel = 'Voltar',
  String secondLabel = 'Continuar',
}) async {
  final taps = <String>[];
  const pairKey = Key('pair');
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 640);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 640),
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: CantaeSpacing.space5),
            child: FooterButtonPair(
              key: pairKey,
              secondFlex: secondFlex,
              first: SecondaryButton(
                  label: firstLabel, onPressed: () => taps.add(firstLabel)),
              second: PrimaryButton(
                  label: secondLabel, onPressed: () => taps.add(secondLabel)),
            ),
          ),
        ),
      ),
    ),
  ));
  return (taps, pairKey);
}

Rect _rect(WidgetTester tester, Type type) => tester.getRect(find.byType(type));

void main() {
  setUpAll(loadGeistFonts);

  testWidgets('side by side at 1:2 when both labels fit (modes 1, 4)',
      (tester) async {
    final (_, key) = await _pump(tester, width: 360, scale: 1);
    final secondary = _rect(tester, SecondaryButton);
    final primary = _rect(tester, PrimaryButton);
    final pair = tester.getRect(find.byKey(key));

    expect(primary.center.dy, moreOrLessEquals(secondary.center.dy));
    expect(secondary.right, lessThan(primary.left));
    expect(
        primary.left - secondary.right, moreOrLessEquals(CantaeSpacing.space2));
    expect(primary.width, moreOrLessEquals(secondary.width * 2));
    expect(secondary.left, moreOrLessEquals(pair.left));
    expect(primary.right, moreOrLessEquals(pair.right));
  });

  testWidgets(
      'stacked, primary below, when a label would be cut: '
      '320 dp at 200 % (modes 2, 3, 6)', (tester) async {
    final (_, key) = await _pump(tester, width: 320, scale: 2);
    final secondary = _rect(tester, SecondaryButton);
    final primary = _rect(tester, PrimaryButton);
    final pair = tester.getRect(find.byKey(key));

    expect(
        primary.top - secondary.bottom, moreOrLessEquals(CantaeSpacing.space2));
    expect(secondary.width, moreOrLessEquals(pair.width));
    expect(primary.width, moreOrLessEquals(pair.width));
    expect(pair.top, moreOrLessEquals(secondary.top));
    expect(pair.bottom, moreOrLessEquals(primary.bottom));
    expectTextNotCut(tester, find.text('Voltar'));
    expectTextNotCut(tester, find.text('Continuar'));
  });

  for (final (width, scale) in [(360.0, 1.0), (320.0, 2.0)]) {
    testWidgets(
        'both buttons take taps at $width dp, ${scale * 100} % (mode 5)',
        (tester) async {
      final (taps, _) = await _pump(tester, width: width, scale: scale);
      await tester.tap(find.byType(SecondaryButton));
      await tester.tap(find.byType(PrimaryButton));
      expect(taps, ['Voltar', 'Continuar']);
    });
  }

  testWidgets('fits every size, font scale and theme (LMX-01)', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => Scaffold(
        body: Center(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: CantaeSpacing.space5),
            child: FooterButtonPair(
              first: SecondaryButton(label: 'Voltar', onPressed: () {}),
              second: PrimaryButton(label: 'Começar', onPressed: () {}),
            ),
          ),
        ),
      ),
      verify: (_) {
        expectTextNotCut(tester, find.text('Voltar'));
        expectTextNotCut(tester, find.text('Começar'));
      },
    );
  });

  testWidgets('secondFlex 1 splits evenly while both fit (mode 7)',
      (tester) async {
    await _pump(tester, width: 390, scale: 1, secondFlex: 1);
    final first = _rect(tester, SecondaryButton);
    final second = _rect(tester, PrimaryButton);

    expect(first.center.dy, moreOrLessEquals(second.center.dy));
    expect(second.width, moreOrLessEquals(first.width));
  });

  testWidgets('secondFlex 1 stacks when a label would be cut (mode 7)',
      (tester) async {
    await _pump(tester, width: 320, scale: 2, secondFlex: 1);
    final first = _rect(tester, SecondaryButton);
    final second = _rect(tester, PrimaryButton);

    expect(second.top - first.bottom, moreOrLessEquals(CantaeSpacing.space2));
    expectTextNotCut(tester, find.text('Continuar'));
  });

  testWidgets(
      'side by side, a wrapped label gives both the same height '
      '(mode 8, LMX-29)', (tester) async {
    final (_, key) = await _pump(tester,
        width: 360,
        scale: 1.3,
        secondFlex: 1,
        firstLabel: 'Marcar início do loop',
        secondLabel: 'Metrônomo');
    final first = _rect(tester, SecondaryButton);
    final second = _rect(tester, PrimaryButton);

    expect(first.top, moreOrLessEquals(second.top), reason: 'side by side');
    expect(second.height, moreOrLessEquals(first.height));
    expect(
        tester.getRect(find.byKey(key)).height, moreOrLessEquals(first.height));
    // The taller height, not the shorter: the wrapped label is whole.
    expectTextNotCut(tester, find.text('Marcar início do loop'));
  });
}
