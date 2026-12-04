import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/join_request_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (ROOM-11, ROOM-14, ROOM-54): the buttons call the wrong
// callback; the screen reader says "Aprovar" without saying whom; with the
// room full "Aprovar" still works or nothing says why; the buttons are
// too small; a large font overflows at 360 dp; the dark theme breaks it.
//
// Failure modes (VIS-08, VIS-09, VIS-10): the row does not say which role
// the person asked for; a Visitante request offers "Aprovar como
// visitante"; "Aprovar como visitante" calls "Aprovar", is too small,
// works with the room full, or the screen reader does not say whom.
Future<List<String>> _pump(
  WidgetTester tester, {
  bool roomFull = false,
  ThemeData? theme,
  double textScale = 1,
}) async {
  final calls = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: JoinRequestRow(
            name: 'Marina',
            roomFull: roomFull,
            onReject: () => calls.add('reject'),
            onApprove: () => calls.add('approve'),
          ),
        ),
      ),
    ),
  ));
  return calls;
}

void main() {
  testWidgets('shows the name and calls each action (ROOM-11)', (tester) async {
    final calls = await _pump(tester);

    expect(find.text('Marina'), findsOneWidget);
    await tester.tap(find.text('Recusar'));
    await tester.tap(find.text('Aprovar'));

    expect(calls, ['reject', 'approve']);
  });

  testWidgets('the screen reader names the person on each button',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = await _pump(tester);

    final approve =
        tester.getSemantics(find.bySemanticsLabel('Aprovar Marina'));
    expect(approve.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(find.bySemanticsLabel('Recusar Marina'), findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel('Aprovar Marina'));
    expect(calls, ['approve']);
    semantics.dispose();
  });

  testWidgets(
      'with the room full, "Aprovar" is off and the row says why '
      '(ROOM-14)', (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = await _pump(tester, roomFull: true);

    await tester.tap(find.text('Aprovar'));
    expect(calls, isEmpty);
    expect(find.text('Sala cheia: 8 de 8.'), findsOneWidget);
    final sentence = tester
        .getSemantics(find.text('Sala cheia: 8 de 8.'))
        .getSemanticsData();
    expect(sentence.flagsCollection.isLiveRegion, isTrue);
    await tester.tap(find.text('Recusar'));
    expect(calls, ['reject']);
    semantics.dispose();
  });

  testWidgets('buttons are 44 dp; fits 360 dp at 130 % in the dark theme',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, roomFull: true, theme: AppTheme.dark, textScale: 1.3);

    expect(tester.takeException(), isNull);
    for (final label in ['Recusar', 'Aprovar']) {
      final button =
          find.ancestor(of: find.text(label), matching: find.byType(InkWell));
      expect(tester.getSize(button).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    }
  });

  testWidgets(
      'regression: two requests in one list item keep separate buttons and '
      'names for the screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ListView(
          children: [
            Column(
              children: [
                for (final name in ['Ana', 'Bruno'])
                  JoinRequestRow(
                    name: name,
                    onReject: () {},
                    onApprove: () {},
                  ),
              ],
            ),
          ],
        ),
      ),
    ));

    for (final label in ['Ana', 'Bruno', 'Aprovar Ana', 'Recusar Bruno']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    semantics.dispose();
  });

  Future<List<String>> pumpRole(
    WidgetTester tester,
    MemberRole role, {
    bool roomFull = false,
    ThemeData? theme,
    double textScale = 1,
  }) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: JoinRequestRow(
              name: 'Marina',
              memberRole: role,
              roomFull: roomFull,
              onReject: () => calls.add('reject'),
              onApprove: () => calls.add('approve'),
              onApproveAsVisitor: () => calls.add('visitor'),
            ),
          ),
        ),
      ),
    ));
    return calls;
  }

  testWidgets(
      'a Cantor request says so and offers "Aprovar como visitante" '
      '(VIS-08, VIS-09)', (tester) async {
    final calls = await pumpRole(tester, MemberRole.singer);

    expect(find.text('quer entrar como Cantor'), findsOneWidget);
    await tester.tap(find.text('Recusar'));
    await tester.tap(find.text('Aprovar'));
    await tester.tap(find.text('Aprovar como visitante'));

    expect(calls, ['reject', 'approve', 'visitor']);
  });

  testWidgets(
      'a Visitante request offers only "Recusar" and "Aprovar" (VIS-08, '
      'VIS-10)', (tester) async {
    final calls = await pumpRole(tester, MemberRole.visitor);

    expect(find.text('quer entrar como Visitante'), findsOneWidget);
    expect(find.text('Aprovar como visitante'), findsNothing);
    await tester.tap(find.text('Aprovar'));

    expect(calls, ['approve']);
  });

  testWidgets(
      'the screen reader says "Aprovar Marina como visitante"; the room '
      'full turns it off (VIS-09)', (tester) async {
    final semantics = tester.ensureSemantics();
    var calls = await pumpRole(tester, MemberRole.singer);

    final node = tester
        .getSemantics(find.bySemanticsLabel('Aprovar Marina como visitante'));
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    tester.semantics
        .tap(find.semantics.byLabel('Aprovar Marina como visitante'));
    expect(calls, ['visitor']);

    calls = await pumpRole(tester, MemberRole.singer, roomFull: true);
    await tester.tap(find.text('Aprovar como visitante'));
    expect(calls, isEmpty);
    semantics.dispose();
  });

  testWidgets(
      'three buttons fit 360 dp at 130 %, each 44 dp, in the dark theme '
      '(VIS-09)', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpRole(tester, MemberRole.singer,
        theme: AppTheme.dark, textScale: 1.3);

    expect(tester.takeException(), isNull);
    for (final label in ['Recusar', 'Aprovar', 'Aprovar como visitante']) {
      final button =
          find.ancestor(of: find.text(label), matching: find.byType(InkWell));
      expect(tester.getSize(button).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget),
          reason: label);
    }
  });
}
