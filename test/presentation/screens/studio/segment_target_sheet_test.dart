import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/presentation/screens/studio/segment_target_sheet.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-14): an option is missing or out of order (standard
// naipes, the song's own naipes, then Playback); the options are not radios
// for the screen reader; the current target is not marked; a custom naipe
// comes back by name instead of by id; closing the sheet picks something.

const _customs = [
  CustomNaipe(id: 'c-solista', name: 'Solista'),
  CustomNaipe(id: 'c-mezzo', name: 'Mezzo'),
];

Future<List<SegmentTarget?>> _open(
  WidgetTester tester, {
  SegmentTarget? current,
  ThemeData? theme,
  Set<Naipe> divided = const {},
}) async {
  final results = <SegmentTarget?>[];
  // Tall enough that the sheet builds every option (it scrolls on a phone).
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await SegmentTargetSheet.show(
            context,
            current: current,
            customNaipes: _customs,
            dividedNaipes: divided,
          )),
          child: const Text('abrir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets(
      'lists the naipes, the song\'s own naipes and Playback, in '
      'order', (tester) async {
    await _open(tester);

    final labels = tester
        .widgetList<ChoiceTile>(find.byType(ChoiceTile))
        .map((t) => t.label)
        .toList();
    expect(labels, [
      'Soprano',
      'Mezzo-soprano',
      'Contralto',
      'Tenor',
      'Barítono',
      'Baixo',
      'Solista',
      'Mezzo',
      'Playback',
    ]);
  });

  // DIV-17: a divided naipe is offered as its two divisions, in its place.
  testWidgets('a divided naipe offers its two divisions instead of itself',
      (tester) async {
    final results = await _open(tester, divided: {Naipe.soprano});

    final labels = tester
        .widgetList<ChoiceTile>(find.byType(ChoiceTile))
        .map((t) => t.label)
        .take(3)
        .toList();
    expect(labels, ['Soprano 1', 'Soprano 2', 'Mezzo-soprano']);

    await tester.tap(find.text('Soprano 2'));
    await tester.pumpAndSettle();
    expect(results, [const SegmentTarget.naipe(Naipe.soprano, division: 2)]);
  });

  testWidgets('every option is a radio for the screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);

    for (final label in ['Soprano', 'Solista', 'Playback']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isInMutuallyExclusiveGroup: true, hasCheckedState: true),
      );
    }
    handle.dispose();
  });

  testWidgets('the current target is selected', (tester) async {
    await _open(tester, current: const SegmentTarget.naipe(Naipe.tenor));

    final selected = tester
        .widgetList<ChoiceTile>(find.byType(ChoiceTile))
        .where((t) => t.selected)
        .map((t) => t.label);
    expect(selected, ['Tenor']);
  });

  testWidgets('a custom naipe comes back by its id', (tester) async {
    final results = await _open(tester);

    await tester.tap(find.text('Mezzo'));
    await tester.pumpAndSettle();

    expect(results, [const SegmentTarget.custom('c-mezzo')]);
  });

  testWidgets('Playback comes back as the Playback target', (tester) async {
    final results = await _open(tester, theme: AppTheme.dark);

    await tester.tap(find.text('Playback'));
    await tester.pumpAndSettle();

    expect(results, [const SegmentTarget.playback()]);
  });

  testWidgets('closing the sheet chooses nothing', (tester) async {
    final results = await _open(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(results, [null]);
  });
}
