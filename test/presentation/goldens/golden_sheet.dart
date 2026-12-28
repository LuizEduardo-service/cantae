import 'dart:io';

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Skip flag for every golden test: off the Linux renderer they never match.
final bool goldensSkip = !Platform.isLinux;

/// Pumps [sheet] on a [size] screen in the light and the dark theme and
/// compares each against `goldens/<name>_<light|dark>.png`.
///
/// The goldens are made and compared on Linux only, as the CI runs them:
/// Windows draws the same shapes ~1 px apart (up to 228/255 per channel,
/// quality-release QR-10). Regenerate with `scripts/goldens/update_goldens.sh`.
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
