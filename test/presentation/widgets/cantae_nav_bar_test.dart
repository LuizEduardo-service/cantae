import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/cantae_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/layout_matrix.dart';

// Failure modes (NAV-01, NAV-04, NAV-06): a destination missing or out of
// order; a label hidden (icon only); the active tab marked by color alone or
// not read as selected; a tap reports the wrong index; at 320 dp / 200 % a
// label is cut or a destination is under 48 dp.

Future<List<int>> _pump(WidgetTester tester, {int current = 0}) async {
  final taps = <int>[];
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      bottomNavigationBar: CantaeNavBar(currentIndex: current, onTap: taps.add),
    ),
  ));
  return taps;
}

void main() {
  testWidgets('Biblioteca, Ensaiar, Perfil in that order, labels visible',
      (tester) async {
    await _pump(tester);

    final xs = [
      for (final label in ['Biblioteca', 'Ensaiar', 'Perfil'])
        tester.getCenter(find.text(label)).dx,
    ];
    expect(xs[0], lessThan(xs[1]));
    expect(xs[1], lessThan(xs[2]));
  });

  testWidgets('the active tab has its filled icon; the others outlined',
      (tester) async {
    await _pump(tester, current: 1);

    expect(find.byIcon(Icons.groups), findsOneWidget);
    expect(find.byIcon(Icons.library_music_outlined), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(find.byIcon(Icons.library_music), findsNothing);
    expect(find.byIcon(Icons.person), findsNothing);
  });

  testWidgets('the screen reader reads the active tab as selected',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, current: 2);

    // Material adds "Tab N of 3" in the device language after the name.
    final perfil = tester.getSemantics(find.text('Perfil'));
    expect(perfil.getSemanticsData().flagsCollection.isSelected.toBoolOrNull(),
        isTrue);
    expect(perfil.label, startsWith('Perfil'));
    final biblioteca = tester.getSemantics(find.text('Biblioteca'));
    expect(
        biblioteca.getSemanticsData().flagsCollection.isSelected.toBoolOrNull(),
        isFalse);
    expect(biblioteca.label, startsWith('Biblioteca'));
    semantics.dispose();
  });

  testWidgets('a tap reports its index', (tester) async {
    final taps = await _pump(tester);

    await tester.tap(find.text('Perfil'));
    await tester.tap(find.text('Ensaiar'));

    expect(taps, [2, 1]);
  });

  testWidgets('labels follow the system font while they fit', (tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(900, 800), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(
          bottomNavigationBar: CantaeNavBar(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    ));

    final scaler =
        MediaQuery.textScalerOf(tester.element(find.text('Biblioteca')));
    expect(scaler.scale(10), closeTo(13, 0.01));
  });

  testWidgets('fits every size, font scale and theme (NAV-06)', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => Scaffold(
        bottomNavigationBar: CantaeNavBar(currentIndex: 0, onTap: (_) {}),
      ),
      verify: (_) {
        for (final label in ['Biblioteca', 'Ensaiar', 'Perfil']) {
          expectTextNotCut(tester, find.text(label));
        }
        for (final item in find.byType(NavigationDestination).evaluate()) {
          expect(tester.getSize(find.byWidget(item.widget)).height,
              greaterThanOrEqualTo(48));
        }
      },
    );
  });
}
