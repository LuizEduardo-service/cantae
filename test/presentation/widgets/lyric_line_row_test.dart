import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/presentation/providers/lyrics_editor_notifier.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/lyric_line_row.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Calls {
  int toggles = 0;
  final List<String> texts = [];
  final List<Naipe?> naipes = [];
  final List<String?> dynamics = [];
}

Widget _row(
  LyricDraftLine line, {
  bool expanded = false,
  bool isCurrent = false,
  _Calls? calls,
  ThemeData? theme,
}) {
  final c = calls ?? _Calls();
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: SingleChildScrollView(
        child: LyricLineRow(
          line: line,
          isCurrent: isCurrent,
          expanded: expanded,
          onToggleExpanded: () => c.toggles++,
          onTextChanged: c.texts.add,
          onNaipeChanged: c.naipes.add,
          onDynamicsChanged: c.dynamics.add,
        ),
      ),
    ),
  );
}

Future<void> _blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Finder _field(String hint) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == hint,
    );

String _fieldText(WidgetTester tester, String hint) =>
    tester.widget<TextField>(_field(hint)).controller!.text;

BoxDecoration _cardDecoration(WidgetTester tester) {
  final container = tester.widget<Container>(
    find.byKey(const ValueKey('lyric-line-card')),
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('LyricLineRow collapsed (LYR-09, LYR-16)', () {
    testWidgets(
        'shows time in mm:ss.s, text, naipe selo and "Naipe · dinâmica"',
        (tester) async {
      await tester.pumpWidget(_row(const LyricDraftLine(
        text: 'Ave verum corpus',
        onsetMs: 5300,
        naipe: Naipe.tenor,
        dynamics: 'piano',
      )));

      expect(find.text('0:05.3'), findsOneWidget);
      expect(find.text('Ave verum corpus'), findsOneWidget);
      expect(find.text('T'), findsOneWidget);
      expect(find.text('Tenor · piano'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(_field('Texto da linha'), findsNothing);
    });

    testWidgets('unmarked line shows "—"; naipe without dinâmica is selo only',
        (tester) async {
      await tester.pumpWidget(_row(const LyricDraftLine(
        text: 'natum de Maria Virgine',
        naipe: Naipe.soprano,
      )));

      expect(find.text('—'), findsOneWidget);
      expect(find.text('S'), findsOneWidget);
      expect(find.textContaining('Soprano'), findsNothing);
    });

    testWidgets('a line with no text yet shows a placeholder', (tester) async {
      await tester.pumpWidget(_row(const LyricDraftLine(text: '')));

      expect(find.text('Linha sem texto'), findsOneWidget);
    });

    testWidgets('tapping "Editar" asks to expand, with a 48 dp target',
        (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(
        _row(const LyricDraftLine(text: 'Ave'), calls: calls),
      );

      final size = tester.getSize(find.ancestor(
        of: find.text('Editar'),
        matching: find.byType(InkWell),
      ));
      expect(size.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(size.width, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));

      await tester.tap(find.text('Editar'));
      expect(calls.toggles, 1);
    });
  });

  group('LyricLineRow expanded (LYR-02, LYR-14, LYR-15)', () {
    // NAI-14: one button with the current naipe's badge and name.
    testWidgets('shows texto, the naipe button and dinâmica', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave', naipe: Naipe.contralto),
        expanded: true,
      ));

      expect(_fieldText(tester, 'Texto da linha'), 'Ave');
      expect(_field('Dinâmica (opcional)'), findsOneWidget);
      final button = find.bySemanticsLabel('Naipe: Contralto');
      expect(button, findsOneWidget);
      expect(tester.getSemantics(button).flagsCollection.isButton, isTrue);
      expect(tester.getSize(button).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(find.descendant(of: button, matching: find.text('C')),
          findsOneWidget);
      expect(find.text('Concluir'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a line without naipe reads "Naipe: Nenhum"', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave'),
        expanded: true,
      ));

      expect(find.bySemanticsLabel('Naipe: Nenhum'), findsOneWidget);
      handle.dispose();
    });

    // NAI-15: the sheet lists the six standard naipes and "Nenhum", in
    // order, with the current one marked.
    testWidgets('the sheet lists the naipes in order with the current marked',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave', naipe: Naipe.contralto),
        expanded: true,
      ));

      await tester.tap(find.text('Contralto'));
      await tester.pumpAndSettle();

      final tiles = tester.widgetList<ChoiceTile>(find.byType(ChoiceTile));
      expect(tiles.map((t) => t.label), [
        'Soprano',
        'Mezzo-soprano',
        'Contralto',
        'Tenor',
        'Barítono',
        'Baixo',
        'Nenhum',
      ]);
      expect(tiles.where((t) => t.selected).map((t) => t.label), ['Contralto']);
    });

    testWidgets('choosing a naipe or "Nenhum" reports it; closing does not',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final calls = _Calls();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave', naipe: Naipe.soprano),
        expanded: true,
        calls: calls,
      ));

      Future<void> choose(String label) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^Naipe: ')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceTile, label));
        await tester.pumpAndSettle();
      }

      await choose('Barítono');
      await choose('Nenhum');
      expect(find.byType(ChoiceTile), findsNothing, reason: 'sheet closed');

      await tester.tap(find.bySemanticsLabel(RegExp('^Naipe: ')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10)); // the scrim
      await tester.pumpAndSettle();

      expect(calls.naipes, [Naipe.baritone, null]);
    });

    // NAI-16: fits 320 dp at 200 %.
    testWidgets('button and sheet fit 320 dp at 200 %', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave', naipe: Naipe.mezzoSoprano),
        expanded: true,
      ));
      expect(tester.takeException(), isNull);
      // Regression: "Concluir" took all but 6 px and the text read one
      // letter per line.
      expect(tester.getSize(find.text('Ave').first).width, greaterThan(40));

      await tester.ensureVisible(find.text('Mezzo-soprano'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mezzo-soprano'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ChoiceTile), findsWidgets);
    });

    testWidgets('valid text is reported; empty text is not and reverts on blur',
        (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave'),
        expanded: true,
        calls: calls,
      ));

      await tester.enterText(_field('Texto da linha'), 'Ave verum');
      expect(calls.texts, ['Ave verum']);

      await tester.enterText(_field('Texto da linha'), '');
      expect(calls.texts, ['Ave verum']);

      await _blur(tester);
      expect(_fieldText(tester, 'Texto da linha'), 'Ave');
    });

    testWidgets('text over 200 chars is not reported and reverts on blur',
        (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave'),
        expanded: true,
        calls: calls,
      ));

      await tester.enterText(_field('Texto da linha'), 'x' * 201);
      expect(calls.texts, isEmpty);

      await _blur(tester);
      expect(_fieldText(tester, 'Texto da linha'), 'Ave');
    });

    testWidgets('dinâmica: valid reported, over 40 reverts, empty clears',
        (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave', dynamics: 'forte'),
        expanded: true,
        calls: calls,
      ));
      final field = _field('Dinâmica (opcional)');

      await tester.enterText(field, 'x' * 41);
      expect(calls.dynamics, isEmpty);
      await _blur(tester);
      expect(_fieldText(tester, 'Dinâmica (opcional)'), 'forte');

      await tester.enterText(field, 'piano');
      await tester.enterText(field, '');
      expect(calls.dynamics, ['piano', null]);
    });
  });

  group('LyricLineRow current line (LYR-13)', () {
    testWidgets('current line gets an accent border, bolder text and a label',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave verum corpus', onsetMs: 1000),
        isCurrent: true,
      ));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      final border = _cardDecoration(tester).border! as Border;
      expect(border.top.color, colors.accent);
      expect(border.top.width, 2);
      final text = tester.widget<Text>(find.text('Ave verum corpus'));
      expect(text.style!.fontWeight, FontWeight.w600);
      expect(find.bySemanticsLabel(RegExp('Linha atual')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a line that is not current has the regular divider border',
        (tester) async {
      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave verum corpus', onsetMs: 1000),
      ));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      final border = _cardDecoration(tester).border! as Border;
      expect(border.top.color, colors.divider);
      expect(border.top.width, 1);
    });
  });

  group('LyricLineRow at 360 dp with 130% system font (AGENTS.md §5)', () {
    testWidgets('collapsed and expanded lay out without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Widget scaled(Widget child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.3),
            ),
            child: child,
          );
      const line = LyricDraftLine(
        text: 'vere passum immolatum in cruce pro homine',
        onsetMs: 125300,
        naipe: Naipe.contralto,
        dynamics: 'mezzo-piano',
      );

      await tester.pumpWidget(scaled(_row(line)));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(scaled(_row(line, expanded: true)));
      expect(tester.takeException(), isNull);
    });
  });

  group('LyricLineRow themes', () {
    testWidgets('renders collapsed and expanded under the dark theme',
        (tester) async {
      final colors = AppTheme.dark.extension<CantaeColors>()!;
      await tester.pumpWidget(_row(
        const LyricDraftLine(
          text: 'Ave',
          onsetMs: 0,
          naipe: Naipe.bass,
          dynamics: 'forte',
        ),
        theme: AppTheme.dark,
      ));
      expect(_cardDecoration(tester).color, colors.surface);
      expect(find.text('Baixo · forte'), findsOneWidget);

      await tester.pumpWidget(_row(
        const LyricDraftLine(text: 'Ave'),
        expanded: true,
        theme: AppTheme.dark,
      ));
      expect(tester.takeException(), isNull);
      expect(_field('Texto da linha'), findsOneWidget);
    });
  });
}
