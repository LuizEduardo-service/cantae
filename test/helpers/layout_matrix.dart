import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone sizes from `docs/design/UI_GUIDELINES.md` §2.1 and issue #8.
const layoutMatrixSizes = [
  Size(320, 640),
  Size(360, 640),
  Size(390, 844),
  Size(600, 960),
];

/// System font scales: default, the 130 % AGENTS.md check, and 200 %.
const layoutMatrixScales = [1.0, 1.3, 2.0];

/// One size × scale × theme cell of the matrix.
class LayoutCombination {
  const LayoutCombination(this.size, this.scale, this.dark);

  final Size size;
  final double scale;
  final bool dark;

  ThemeData get theme => dark ? AppTheme.dark : AppTheme.light;

  String get label => '${size.width.toInt()}x${size.height.toInt()} '
      'scale ${scale.toStringAsFixed(1)} ${dark ? 'dark' : 'light'}';
}

final List<LayoutCombination> layoutMatrixCombinations = [
  for (final size in layoutMatrixSizes)
    for (final scale in layoutMatrixScales)
      for (final dark in [false, true]) LayoutCombination(size, scale, dark),
];

/// Pumps `build(combination)` as the home of a themed `MaterialApp` in every
/// combination of [layoutMatrixCombinations]. Fails, naming the combination,
/// on any layout exception (overflow) or on a failed accessibility guideline:
/// `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget`, `textContrast`.
Future<void> expectLayoutMatrix(
  WidgetTester tester,
  Widget Function(LayoutCombination combination) build,
) async {
  final semantics = tester.ensureSemantics();
  addTearDown(tester.view.reset);
  try {
    for (final combination in layoutMatrixCombinations) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = combination.size;
      await tester.pumpWidget(
        MaterialApp(
          // A new key per cell so state never leaks between combinations.
          key: ValueKey(combination.label),
          theme: combination.theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(combination.scale),
            ),
            child: child!,
          ),
          home: build(combination),
        ),
      );
      final error = tester.takeException();
      if (error != null) {
        fail('${combination.label}: layout error: $error');
      }
      for (final (name, guideline) in [
        ('androidTapTarget', androidTapTargetGuideline),
        ('iOSTapTarget', iOSTapTargetGuideline),
        ('labeledTapTarget', labeledTapTargetGuideline),
        ('textContrast', textContrastGuideline),
      ]) {
        final result = await guideline.evaluate(tester);
        if (!result.passed) {
          fail('${combination.label}: $name: ${result.reason}');
        }
      }
    }
  } finally {
    semantics.dispose();
  }
}
