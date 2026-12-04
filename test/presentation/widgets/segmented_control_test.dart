import 'dart:ui' show SemanticsAction, Tristate;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

const _options = [
  SegmentedOption(label: 'Todas', value: 'all'),
  SegmentedOption(label: 'Criadas', value: 'created'),
  SegmentedOption(label: 'Recebidas', value: 'received'),
];

void main() {
  group('SegmentedControl', () {
    testWidgets('renders every option label', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: _options,
            selected: 'all',
            onChanged: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Todas'), findsOneWidget);
      expect(find.text('Criadas'), findsOneWidget);
      expect(find.text('Recebidas'), findsOneWidget);
    });

    testWidgets('tapping a segment fires onChanged with its value', (
      tester,
    ) async {
      String? received;
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: _options,
            selected: 'all',
            onChanged: (value) => received = value,
          ),
          theme: AppTheme.light,
        ),
      );

      await tester.tap(find.text('Criadas'));
      expect(received, 'created');
    });

    testWidgets('marks the selected segment as selected in semantics', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: _options,
            selected: 'created',
            onChanged: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );

      final selectedSemantics = tester.getSemantics(find.text('Criadas'));
      final unselectedSemantics = tester.getSemantics(find.text('Todas'));

      expect(selectedSemantics.flagsCollection.isSelected, Tristate.isTrue);
      expect(unselectedSemantics.flagsCollection.isSelected, Tristate.isFalse);
    });

    testWidgets(
        'semanticLabel replaces a short visible label for screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: const [
              SegmentedOption(label: 'S', value: 's', semanticLabel: 'Soprano'),
              SegmentedOption(
                  label: 'C', value: 'c', semanticLabel: 'Contralto'),
            ],
            selected: 's',
            onChanged: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('S'), findsOneWidget);
      expect(find.bySemanticsLabel('Soprano'), findsOneWidget);
      expect(find.bySemanticsLabel('Contralto'), findsOneWidget);
      expect(find.bySemanticsLabel('S'), findsNothing,
          reason: 'the short visible letter must not be read out instead');
      handle.dispose();
    });

    testWidgets(
      'visual selection state follows the selected prop (segmentSelected background)',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            SegmentedControl<String>(
              options: _options,
              selected: 'created',
              onChanged: (_) {},
            ),
            theme: AppTheme.light,
          ),
        );

        final container = tester.widget<AnimatedContainer>(
          find.ancestor(
            of: find.text('Criadas'),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final decoration = container.decoration as BoxDecoration;
        expect(decoration.color, const Color(0xFFFFFFFF));
      },
    );

    // Failure modes of the disabled state (VIS-04): a tap still changes the
    // choice; it looks the same as an enabled control in either theme; the
    // screen reader still offers the tap or does not say it is disabled.
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets(
          'without onChanged it is disabled: no tap action, disabled labels, '
          'screen reader hears disabled (${theme.brightness.name})', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _wrap(
            const SegmentedControl<String>(
              options: _options,
              selected: 'created',
              onChanged: null,
            ),
            theme: theme,
          ),
        );

        await tester.tap(find.text('Todas'));
        await tester.pump();

        final colors = theme.extension<CantaeColors>()!;
        for (final label in ['Todas', 'Criadas', 'Recebidas']) {
          expect(tester.widget<Text>(find.text(label)).style!.color,
              colors.textDisabled);
          final data = tester
              .getSemantics(find.bySemanticsLabel(label))
              .getSemanticsData();
          expect(data.flagsCollection.isEnabled, Tristate.isFalse);
          expect(data.hasAction(SemanticsAction.tap), isFalse);
        }
        expect(
            tester
                .getSemantics(find.bySemanticsLabel('Criadas'))
                .flagsCollection
                .isSelected,
            Tristate.isTrue);
        handle.dispose();
      });
    }

    testWidgets('an enabled control is announced as enabled with a tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: _options,
            selected: 'all',
            onChanged: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );

      final data = tester
          .getSemantics(find.bySemanticsLabel('Todas'))
          .getSemanticsData();
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SegmentedControl<String>(
            options: _options,
            selected: 'all',
            onChanged: (_) {},
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Todas'), findsOneWidget);
    });
  });
}
