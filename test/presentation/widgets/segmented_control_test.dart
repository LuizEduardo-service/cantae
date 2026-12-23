import 'dart:ui' show SemanticsAction, Tristate;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

const _options = [
  SegmentedOption(label: 'Todas', value: 'all'),
  SegmentedOption(label: 'Criadas', value: 'created'),
  SegmentedOption(label: 'Recebidas', value: 'received'),
];

void main() {
  setUpAll(loadGeistFonts);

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

  group('size, scale and theme matrix (LAY-11, LAY-12, LAY-17)', () {
    const sort = [
      SegmentedOption(label: 'Nome (A-Z)', value: 'name'),
      SegmentedOption(label: 'Último ensaio', value: 'last'),
    ];

    testWidgets('two and three options fit with whole labels and 48 dp',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SegmentedControl<String>(
                  options: _options,
                  selected: 'all',
                  onChanged: (_) {},
                ),
                const SizedBox(height: 12),
                SegmentedControl<String>(
                  options: sort,
                  selected: 'name',
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
        verify: (_) {
          for (final option in [..._options, ...sort]) {
            expectTextNotCut(tester, find.text(option.label));
          }
        },
      );
    });

    testWidgets(
        'when a label does not fit its share of the row, the options stack '
        'full width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.all(20),
            child: SegmentedControl<String>(
              options: _options,
              selected: 'all',
              onChanged: (_) {},
            ),
          ),
          theme: AppTheme.light,
        ),
      );

      final todas = tester.getRect(find.text('Todas'));
      final criadas = tester.getRect(find.text('Criadas'));
      final recebidas = tester.getRect(find.text('Recebidas'));
      expect(criadas.top, greaterThanOrEqualTo(todas.bottom));
      expect(recebidas.top, greaterThanOrEqualTo(criadas.bottom));
    });

    testWidgets('when every label fits, the options share one row',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.all(20),
            child: SegmentedControl<String>(
              options: _options,
              selected: 'all',
              onChanged: (_) {},
            ),
          ),
          theme: AppTheme.light,
        ),
      );

      final todas = tester.getRect(find.text('Todas'));
      final recebidas = tester.getRect(find.text('Recebidas'));
      expect(recebidas.center.dy, todas.center.dy);
      expect(recebidas.left, greaterThan(todas.right));
    });
    testWidgets(
        'four options that do not fit one row but fit two: a 2 x 2 grid, '
        'each at least 56 dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          Padding(
            padding: const EdgeInsets.all(20),
            child: SegmentedControl<String>(
              options: const [
                SegmentedOption(label: 'Soprano', value: 's'),
                SegmentedOption(label: 'Contralto', value: 'c'),
                SegmentedOption(label: 'Tenor', value: 't'),
                SegmentedOption(label: 'Baixo', value: 'b'),
              ],
              selected: 's',
              minSegmentHeight: 56,
              onChanged: (_) {},
            ),
          ),
          theme: AppTheme.light,
        ),
      );

      final s = tester.getRect(find.text('Soprano'));
      final c = tester.getRect(find.text('Contralto'));
      final t = tester.getRect(find.text('Tenor'));
      final b = tester.getRect(find.text('Baixo'));
      expect(c.center.dy, s.center.dy);
      expect(b.center.dy, t.center.dy);
      expect(t.top, greaterThan(s.bottom));
      expect(t.center.dx, closeTo(s.center.dx, 0.5));
      for (final label in ['Soprano', 'Contralto', 'Tenor', 'Baixo']) {
        final segment = find.ancestor(
            of: find.text(label), matching: find.byType(AnimatedContainer));
        expect(tester.getSize(segment).height, greaterThanOrEqualTo(56));
        expectTextNotCut(tester, find.text(label));
      }
    });
  });
}
