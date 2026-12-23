import 'dart:ui' show Tristate;

import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/naipe_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

// Failure modes (REH-29, REH-30, REH-31):
// - a naipe of the song is missing, or one the song lacks shows up;
// - a segment looks chosen before the person picks one;
// - tapping a naipe does not report it;
// - on a narrow screen with a large font the names are cut instead of
//   falling back to the letter, or the letter is all the screen reader says;
// - the selector breaks in the dark theme.
const _satb = [
  NaipeKey(Naipe.soprano),
  NaipeKey(Naipe.contralto),
  NaipeKey(Naipe.tenor),
  NaipeKey(Naipe.bass),
];

Future<void> _pump(
  WidgetTester tester, {
  List<NaipeKey> options = _satb,
  NaipeKey? selected,
  ValueChanged<NaipeKey>? onChanged,
  double width = 800,
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 800),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: NaipeSelector(
            options: options,
            selected: selected,
            onChanged: onChanged ?? (_) {},
          ),
        ),
      ),
    ),
  ));
}

void main() {
  testWidgets('shows only the song naipes, by name, when they fit (REH-29)',
      (tester) async {
    await _pump(tester, options: const [
      NaipeKey(Naipe.soprano),
      NaipeKey(Naipe.tenor),
      NaipeKey(Naipe.custom, customName: 'Solista'),
    ]);

    expect(find.text('Soprano'), findsOneWidget);
    expect(find.text('Tenor'), findsOneWidget);
    expect(find.text('Solista'), findsOneWidget);
    expect(find.text('Contralto'), findsNothing);
    expect(find.text('Baixo'), findsNothing);
  });

  testWidgets('nothing is chosen until the person picks (REH-30)',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    for (final name in ['Soprano', 'Contralto', 'Tenor', 'Baixo']) {
      expect(
        tester.getSemantics(find.text(name)).flagsCollection.isSelected,
        isNot(Tristate.isTrue),
      );
    }
    semantics.dispose();
  });

  testWidgets('tapping a naipe reports it and marks it chosen (REH-31)',
      (tester) async {
    final semantics = tester.ensureSemantics();
    NaipeKey? picked;
    await _pump(tester, onChanged: (k) => picked = k);

    await tester.tap(find.text('Tenor'));
    expect(picked, const NaipeKey(Naipe.tenor));

    await _pump(tester, selected: const NaipeKey(Naipe.tenor));
    final tenor = tester.getSemantics(find.text('Tenor'));
    expect(tenor.flagsCollection.isSelected, Tristate.isTrue);
    expect(
      tester.getSemantics(find.text('Soprano')).flagsCollection.isSelected,
      Tristate.isFalse,
    );
    semantics.dispose();
  });

  testWidgets(
      '360 dp at 130 %, nothing chosen: options stack, letter and name, '
      'each name read once', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, width: 360, textScale: 1.3);

    expect(tester.takeException(), isNull);
    for (final (letter, name) in [
      ('S', 'Soprano'),
      ('C', 'Contralto'),
      ('T', 'Tenor'),
      ('B', 'Baixo'),
    ]) {
      expect(find.text(letter), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }
    expect(tester.getTopLeft(find.text('C')).dy,
        greaterThan(tester.getTopLeft(find.text('S')).dy));
    semantics.dispose();
  });

  // NAI-04: the letter is the badge's, so Barítono is not a second "B".
  testWidgets('six naipes at 320 dp and 200 %: S Mz C T Br B, no repeats',
      (tester) async {
    await _pump(
      tester,
      options: const [
        NaipeKey(Naipe.soprano),
        NaipeKey(Naipe.mezzoSoprano),
        NaipeKey(Naipe.contralto),
        NaipeKey(Naipe.tenor),
        NaipeKey(Naipe.baritone),
        NaipeKey(Naipe.bass),
      ],
      width: 320,
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    for (final letter in ['S', 'Mz', 'C', 'T', 'Br', 'B']) {
      expect(find.text(letter), findsOneWidget, reason: letter);
    }
  });

  // Regression: six segments at 320 dp and 100 % were 45.7 dp wide, under
  // the 48 dp touch target; they must stack instead.
  testWidgets('six naipes keep 48 dp targets at every size and font scale',
      (tester) async {
    await expectLayoutMatrix(
      tester,
      // The room screens put the selector inside a 16 dp page margin.
      (_) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CantaeSpacing.space4),
          child: NaipeSelector(
            options: [for (final n in standardNaipes) NaipeKey(n)],
            selected: const NaipeKey(Naipe.tenor),
            onChanged: (_) {},
          ),
        ),
      ),
    );
  });

  // DIV-13: each division is its own option, named in full.
  testWidgets('Soprano 1 and 2 are options before Tenor; S2 reports S2',
      (tester) async {
    NaipeKey? chosen;
    await _pump(
      tester,
      options: const [
        NaipeKey(Naipe.soprano, division: 1),
        NaipeKey(Naipe.soprano, division: 2),
        NaipeKey(Naipe.tenor),
      ],
      onChanged: (k) => chosen = k,
    );

    final xs = [
      for (final t in ['Soprano 1', 'Soprano 2', 'Tenor'])
        tester.getTopLeft(find.text(t)).dx,
    ];
    expect(xs[0], lessThan(xs[1]));
    expect(xs[1], lessThan(xs[2]));
    await tester.tap(find.text('Soprano 2'));
    expect(chosen, const NaipeKey(Naipe.soprano, division: 2));
  });

  testWidgets('a narrow screen shows S1 and S2, read in full', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      options: const [
        NaipeKey(Naipe.soprano, division: 1),
        NaipeKey(Naipe.soprano, division: 2),
        NaipeKey(Naipe.tenor),
      ],
      width: 320,
      textScale: 2,
    );

    expect(find.text('S1'), findsOneWidget);
    expect(find.text('S2'), findsOneWidget);
    expect(find.bySemanticsLabel('Soprano 2'), findsOneWidget);
    semantics.dispose();
  });

  // DIV-26: eight options stack; once chosen, only the choice and "Trocar".
  group('chosen naipe with "Trocar"', () {
    final ssaattbb = [
      for (final n in [Naipe.soprano, Naipe.contralto, Naipe.tenor, Naipe.bass])
        for (final d in [1, 2]) NaipeKey(n, division: d),
    ];
    const s2 = NaipeKey(Naipe.soprano, division: 2);
    const t1 = NaipeKey(Naipe.tenor, division: 1);

    Future<List<NaipeKey>> pumpStateful(WidgetTester tester,
        {NaipeKey? initial}) async {
      final picks = <NaipeKey>[];
      var selected = initial;
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: CantaeSpacing.space4),
            child: StatefulBuilder(
              builder: (context, setState) => NaipeSelector(
                options: ssaattbb,
                selected: selected,
                onChanged: (k) => setState(() {
                  picks.add(k);
                  selected = k;
                }),
              ),
            ),
          ),
        ),
      ));
      return picks;
    }

    testWidgets('shows the chosen division, its badge and "Trocar" only',
        (tester) async {
      await pumpStateful(tester, initial: s2);

      expect(find.text('Soprano 2'), findsOneWidget);
      expect(find.text('S2'), findsOneWidget);
      expect(find.text('Trocar'), findsOneWidget);
      for (final other in ['S1', 'C1', 'T1', 'B2', 'Tenor 1']) {
        expect(find.text(other), findsNothing, reason: other);
      }
    });

    testWidgets('"Trocar" shows the options; picking one collapses again',
        (tester) async {
      final picks = await pumpStateful(tester, initial: s2);

      tester.takeAnnouncements();
      await tester.tap(find.text('Trocar'));
      await tester.pumpAndSettle();
      // "Trocar" goes away: the screen reader hears where it went.
      expect(tester.takeAnnouncements().map((a) => a.message),
          ['Escolha o naipe.']);
      expect(find.text('T1'), findsOneWidget);
      expect(find.text('Trocar'), findsNothing);

      await tester.tap(find.text('T1'));
      await tester.pumpAndSettle();
      expect(picks, [t1]);
      expect(find.text('Tenor 1'), findsOneWidget);
      expect(find.text('Trocar'), findsOneWidget);
      expect(find.text('S2'), findsNothing);
    });

    testWidgets('"Trocar" reads with the chosen naipe', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpStateful(tester, initial: s2);

      expect(find.bySemanticsLabel('Trocar naipe, agora Soprano 2'),
          findsOneWidget);
      // Read once, by the button: the badge and the name are not separate.
      expect(find.bySemanticsLabel('Soprano 2'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^S2$')), findsNothing);
      semantics.dispose();
    });

    testWidgets('nothing chosen: every option, no "Trocar"', (tester) async {
      await pumpStateful(tester);

      for (final letter in ['S1', 'S2', 'C1', 'C2', 'T1', 'T2', 'B1', 'B2']) {
        expect(find.text(letter), findsOneWidget, reason: letter);
      }
      expect(find.text('Trocar'), findsNothing);
    });

    // DIV-27: options that fit stay one tap away.
    testWidgets('options that fit: no "Trocar", one tap switches',
        (tester) async {
      NaipeKey? chosen;
      await _pump(tester,
          selected: const NaipeKey(Naipe.tenor), onChanged: (k) => chosen = k);

      expect(find.text('Trocar'), findsNothing);
      await tester.tap(find.text('Baixo'));
      expect(chosen, const NaipeKey(Naipe.bass));
    });

    testWidgets('the collapsed selector fits every size and font scale',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: CantaeSpacing.space4),
            child: NaipeSelector(
              options: ssaattbb,
              selected: s2,
              onChanged: (_) {},
            ),
          ),
        ),
      );
    });
  });

  // SAL-06: each naipe option is at least 56 dp tall, in a row and stacked.
  for (final (what, width, scale, labels) in [
    ('in a row', 800.0, 1.0, ['Soprano', 'Contralto', 'Tenor', 'Baixo']),
    ('stacked', 320.0, 2.0, ['S', 'Mz', 'C', 'T', 'Br', 'B']),
  ]) {
    testWidgets('each option is at least 56 dp tall $what (SAL-06)',
        (tester) async {
      await _pump(
        tester,
        options: labels.length == 4
            ? _satb
            : [for (final n in standardNaipes) NaipeKey(n)],
        width: width,
        textScale: scale,
      );

      for (final label in labels) {
        final option = find.ancestor(
          of: find.text(label),
          matching: find.byType(AnimatedContainer),
        );
        expect(tester.getSize(option).height, greaterThanOrEqualTo(56),
            reason: label);
      }
      if (labels.length == 6) {
        // Stacked: one under the other.
        expect(tester.getTopLeft(find.text('Mz')).dy,
            greaterThan(tester.getTopLeft(find.text('S')).dy));
      }
    });
  }

  testWidgets('renders in the dark theme', (tester) async {
    await _pump(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('Soprano'), findsOneWidget);
  });
  // Fix 2 (telas-sala): an option shows its letter and, below it, the name,
  // measured with the real Geist font as on a phone.
  group('letter and name, real font', () {
    setUpAll(loadGeistFonts);

    for (final width in [320.0, 360.0, 390.0]) {
      testWidgets('SATB at $width dp, 100 %: letter over the whole name',
          (tester) async {
        await _pump(tester,
            width: width, selected: const NaipeKey(Naipe.tenor));

        expect(find.text('Trocar'), findsNothing);
        for (final (letter, name) in [
          ('S', 'Soprano'),
          ('C', 'Contralto'),
          ('T', 'Tenor'),
          ('B', 'Baixo'),
        ]) {
          expect(find.text(letter), findsOneWidget, reason: letter);
          expect(find.text(name), findsOneWidget, reason: name);
          expect(tester.getBottomLeft(find.text(letter)).dy,
              lessThanOrEqualTo(tester.getTopLeft(find.text(name)).dy),
              reason: '$letter above $name');
          expectTextNotCut(tester, find.text(name));
        }
        // One row: Soprano and Baixo side by side.
        expect(tester.getTopLeft(find.text('S')).dy,
            tester.getTopLeft(find.text('B')).dy);
      });
    }

    testWidgets('a name that does not fit, chosen: the choice and "Trocar"',
        (tester) async {
      await _pump(
        tester,
        width: 320,
        textScale: 1.3,
        selected: const NaipeKey(Naipe.tenor),
      );

      expect(find.text('Trocar'), findsOneWidget);
      expect(find.text('Contralto'), findsNothing);
    });
  });
}
