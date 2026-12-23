import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/mix_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/layout_matrix.dart';

// Failure modes (REH-32):
// - the center label disagrees with the mix (thresholds 0,4 / 0,6 crossed
//   the wrong way) or is missing;
// - dragging toward "Minha voz" lowers my voice (direction inverted), or
//   onChanged is never called;
// - the screen reader hears a number instead of "mais você" / "meio a
//   meio" / "mais coro", or the slider has no name;
// - the touch target is under 44 dp, the slider is not accent, a large
//   font overflows at 360 dp, the dark theme breaks it.
Future<List<double>> _pump(
  WidgetTester tester,
  double mix, {
  ThemeData? theme,
  double textScale = 1,
}) async {
  final changes = <double>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: MixSlider(mix: mix, onChanged: changes.add),
        ),
      ),
    ),
  ));
  return changes;
}

void main() {
  final labels = {0.3: 'mais coro', 0.5: 'meio a meio', 0.7: 'mais você'};

  for (final MapEntry(key: mix, value: text) in labels.entries) {
    testWidgets('shows "$text" at $mix between "Minha voz" and "Coro"',
        (tester) async {
      await _pump(tester, mix);

      expect(find.text(text), findsOneWidget);
      expect(find.text('Minha voz'), findsOneWidget);
      expect(find.text('Coro'), findsOneWidget);
      final left = tester.getCenter(find.text('Minha voz')).dx;
      final right = tester.getCenter(find.text('Coro')).dx;
      final middle = tester.getCenter(find.text(text)).dx;
      expect(left < middle && middle < right, isTrue);
    });

    testWidgets('announces "$text" as the slider value', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, mix);

      final data = tester.getSemantics(find.byType(Slider)).getSemanticsData();
      expect(data.value, text);
      expect(data.label, 'Minha voz e coro');
      expect(data.flagsCollection.isSlider, isTrue);
      semantics.dispose();
    });
  }

  testWidgets('dragging toward "Minha voz" raises my voice', (tester) async {
    final changes = await _pump(tester, 0.5);

    await tester.drag(find.byType(Slider), const Offset(-120, 0));
    expect(changes, isNotEmpty);
    expect(changes.last, greaterThan(0.5));
  });

  testWidgets('dragging toward "Coro" lowers my voice', (tester) async {
    final changes = await _pump(tester, 0.5);

    await tester.drag(find.byType(Slider), const Offset(120, 0));
    expect(changes.last, lessThan(0.5));
    expect(changes.every((v) => v >= 0 && v <= 1), isTrue);
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('the slider is accent (${theme.brightness.name})',
        (tester) async {
      await _pump(tester, 0.5, theme: theme);
      final colors = theme.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.activeColor, colors.accent);
      final label = tester.widget<Text>(find.text('meio a meio'));
      expect(label.style!.color, colors.text);
    });
  }

  testWidgets('target ≥ 44 dp; fits 360 dp at 130 % in the dark theme',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, 0.7, theme: AppTheme.dark, textScale: 1.3);

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Slider)).height,
        greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
  });

  // Regression (telas-sala, SAL-11): at 320 dp and 200 % the labels row
  // overflowed by 110 dp and squeezed the center label to nothing.
  testWidgets('fits 320 dp at 200 % with every label whole', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, 0.5, textScale: 2);

    expect(tester.takeException(), isNull);
    for (final text in ['Minha voz', 'meio a meio', 'Coro']) {
      expectTextNotCut(tester, find.text(text));
    }
  });
}
