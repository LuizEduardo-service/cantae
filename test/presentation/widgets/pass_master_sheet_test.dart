import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/pass_master_sheet.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (CTL-31, CTL-32): the sheet returns the wrong person or a
// person when it was closed; a person shows without the naipe badge, or the
// naipe only by color; the screen reader cannot tell the rows are buttons
// or whom each one names; with nobody eligible the sheet is blank instead
// of saying why; rows are under 44 dp; a large font overflows at 360 dp;
// the dark theme breaks it.
const _empty = 'Ninguém pode receber agora. Só quem já carregou a música.';

const _people = [
  PassMasterChoice(value: 'p', name: 'Pedro', naipe: NaipeKey(Naipe.tenor)),
  PassMasterChoice(value: 'a', name: 'Ana', naipe: NaipeKey(Naipe.soprano)),
  PassMasterChoice(value: 'j', name: 'João'),
];

/// Opens the sheet from a button; the returned list gets the result.
Future<List<String?>> _open(
  WidgetTester tester, {
  List<PassMasterChoice<String>> people = _people,
  ThemeData? theme,
  double textScale = 1,
}) async {
  final results = <String?>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await PassMasterSheet.show(
              context,
              people: people,
              emptyText: _empty,
            )),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  // DIV-16: a division shows its badge and is named in full.
  testWidgets('a person on Soprano 2 shows S2 and reads "Lia, Soprano 2"',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, people: const [
      PassMasterChoice(
          value: 'l', name: 'Lia', naipe: NaipeKey(Naipe.soprano, division: 2)),
    ]);

    expect(find.text('S2'), findsOneWidget);
    expect(find.bySemanticsLabel('Lia, Soprano 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('lists the people who can take the room, with naipe (CTL-31)',
      (tester) async {
    await _open(tester);

    expect(find.text('Passar mestre'), findsOneWidget);
    for (final name in ['Pedro', 'Ana', 'João']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    // The naipe badge carries its letter, not only a color.
    expect(find.text('T'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
    expect(find.byType(VoicePartBadge), findsNWidgets(3));
    expect(find.text(_empty), findsNothing);
  });

  testWidgets('tapping a person closes the sheet with that person',
      (tester) async {
    final results = await _open(tester);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();

    expect(results, ['a']);
    expect(find.text('Passar mestre'), findsNothing);
  });

  testWidgets('closing the sheet without a choice gives no person',
      (tester) async {
    final results = await _open(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(results, [null]);
  });

  testWidgets('with nobody eligible the sheet says why (CTL-32)',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, people: const []);

    expect(find.text('Passar mestre'), findsOneWidget);
    expect(find.text(_empty), findsOneWidget);
    expect(
      tester
          .getSemantics(find.text(_empty))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets(
      'each person is one button naming who and which naipe; the title is '
      'a header', (tester) async {
    final semantics = tester.ensureSemantics();
    final results = await _open(tester);

    final pedro = tester.getSemantics(find.bySemanticsLabel('Pedro, Tenor'));
    expect(pedro.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(find.bySemanticsLabel('Ana, Soprano'), findsOneWidget);
    expect(find.bySemanticsLabel('João'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.text('Passar mestre'))
          .getSemanticsData()
          .flagsCollection
          .isHeader,
      isTrue,
    );
    tester.semantics.tap(find.semantics.byLabel('Pedro, Tenor'));
    await tester.pumpAndSettle();
    expect(results, ['p']);
    semantics.dispose();
  });

  testWidgets('rows are 44 dp; fits 360 dp at 130 % in the dark theme',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _open(tester, theme: AppTheme.dark, textScale: 1.3);

    expect(tester.takeException(), isNull);
    for (final name in ['Pedro', 'Ana', 'João']) {
      final row =
          find.ancestor(of: find.text(name), matching: find.byType(InkWell));
      expect(tester.getSize(row).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(tester.getSize(row).width, lessThanOrEqualTo(360));
    }
    final dark = AppTheme.dark.extension<CantaeColors>()!;
    final title = tester.widget<Text>(find.text('Passar mestre'));
    expect(title.style?.color, dark.text);
  });
}
