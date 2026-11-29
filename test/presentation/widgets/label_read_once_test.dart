import 'dart:ui' show SemanticsAction;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Regression: the buttons, the NavPill and the SegmentedControl gave their
// node the label and also merged their visible Text into it, so the screen
// reader read "Silenciar\nSilenciar". Each must read its label once and
// keep its tap action, enabled or not.
void main() {
  testWidgets('buttons, NavPill and segments read their label once',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ListView(
          children: [
            PrimaryButton(label: 'Iniciar para todos', onPressed: () {}),
            SecondaryButton(label: 'Sair', onPressed: () {}),
            TonalButton(label: 'Silenciar', onPressed: () {}),
            DestructiveButton(label: 'Encerrar', onPressed: () {}),
            NavPill(
              variant: NavPillVariant.back,
              label: 'Biblioteca',
              onTap: () {},
            ),
            SegmentedControl<int>(
              options: const [
                SegmentedOption(label: 'Pessoas', value: 0),
                SegmentedOption(label: 'Letra', value: 1),
              ],
              selected: 0,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    ));

    for (final (text, label) in [
      ('Iniciar para todos', 'Iniciar para todos'),
      ('Sair', 'Sair'),
      ('Silenciar', 'Silenciar'),
      ('Encerrar', 'Encerrar'),
      ('‹ Biblioteca', '‹ Biblioteca'),
      ('Pessoas', 'Pessoas'),
      ('Letra', 'Letra'),
    ]) {
      final node = tester.getSemantics(find.text(text));
      expect(node.label, label, reason: text);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
          reason: text);
    }
    semantics.dispose();
  });

  testWidgets('a disabled button reads its label once and has no tap',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Column(
          children: [
            PrimaryButton(label: 'Iniciar para todos'),
            TonalButton(label: 'Silenciar'),
          ],
        ),
      ),
    ));

    for (final text in ['Iniciar para todos', 'Silenciar']) {
      final node = tester.getSemantics(find.text(text));
      expect(node.label, text);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    }
    semantics.dispose();
  });

  testWidgets('tapping through the screen reader still runs the action',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final taps = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Column(
          children: [
            PrimaryButton(label: 'Iniciar', onPressed: () => taps.add('p')),
            TonalButton(label: 'Silenciar', onPressed: () => taps.add('t')),
            SegmentedControl<int>(
              options: const [
                SegmentedOption(label: 'Pessoas', value: 0),
                SegmentedOption(label: 'Letra', value: 1),
              ],
              selected: 0,
              onChanged: (v) => taps.add('s$v'),
            ),
          ],
        ),
      ),
    ));

    for (final text in ['Iniciar', 'Silenciar', 'Letra']) {
      tester.semantics.tap(find.semantics.byLabel(text));
      await tester.pump();
    }

    expect(taps, ['p', 't', 's1']);
    semantics.dispose();
  });
}
