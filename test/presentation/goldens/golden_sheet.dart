import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [sheet] on a [size] screen in the light and the dark theme and
/// compares each against `goldens/<name>_<light|dark>.png`.
///
/// Uses the default test font (square glyphs), on purpose: real fonts
/// rasterize differently on Windows and on Linux CI (quality-release QR-10),
/// so these goldens lock colors, shapes and layout, not letterforms.
Future<void> expectGoldenInBothThemes(
  WidgetTester tester, {
  required String name,
  required Size size,
  required Widget sheet,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  for (final (theme, label) in [
    (AppTheme.light, 'light'),
    (AppTheme.dark, 'dark'),
  ]) {
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(label),
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: sheet),
        ),
      ),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/${name}_$label.png'),
    );
  }
}
