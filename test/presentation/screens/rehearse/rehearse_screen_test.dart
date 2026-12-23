import 'package:cantae/presentation/screens/rehearse/rehearse_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/layout_matrix.dart';

// Failure modes (NAV-08..10, UI_SPEC §6.2c): a text other than the spec's;
// two primary actions or "Criar sala" not the primary; "Criar sala" carries a
// song or opens the wrong route; "Entrar com código" opens with a room
// chosen; the footer is cut at 320 dp / 200 %.

Future<void> _pump(WidgetTester tester) async {
  final router = GoRouter(
    initialLocation: '/rehearse',
    routes: [
      GoRoute(
        path: '/rehearse',
        name: 'rehearse',
        builder: (context, state) => const RehearseScreen(),
      ),
      GoRoute(
        path: '/rehearse/create',
        name: 'room-create',
        builder: (context, state) =>
            Text('route:room-create:${state.uri.queryParameters['songId']}'),
      ),
      GoRoute(
        path: '/rehearse/join',
        name: 'room-join',
        builder: (context, state) =>
            Text('route:room-join:${state.uri.queryParameters['room']}'),
      ),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
  ));
  await tester.pump();
}

void main() {
  testWidgets('shows the title, the sentence, the rooms heading and the hint',
      (tester) async {
    await _pump(tester);

    expect(find.text('Ensaiar'), findsOneWidget);
    expect(
        find.text('Ensaie com o grupo no mesmo Wi‑Fi. '
            'Cada um ouve o próprio naipe no fone.'),
        findsOneWidget);
    expect(find.text('Salas neste Wi‑Fi'), findsOneWidget);
    expect(
        find.text(
            'Toque numa sala e digite o código que aparece na tela do Mestre.'),
        findsOneWidget);
  });

  testWidgets('"Criar sala" is the only primary; "Entrar com código" secondary',
      (tester) async {
    await _pump(tester);

    final primaries =
        tester.widgetList<PrimaryButton>(find.byType(PrimaryButton));
    expect(primaries.map((b) => b.label), ['Criar sala']);
    expect(
        tester
            .widgetList<SecondaryButton>(find.byType(SecondaryButton))
            .map((b) => b.label),
        ['Entrar com código']);
  });

  testWidgets('"Criar sala" opens Criar sala with no song (NAV-09)',
      (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Criar sala'));
    await tester.pumpAndSettle();

    expect(find.text('route:room-create:null'), findsOneWidget);
  });

  testWidgets('"Entrar com código" opens Entrar em sala with no room (NAV-10)',
      (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Entrar com código'));
    await tester.pumpAndSettle();

    expect(find.text('route:room-join:null'), findsOneWidget);
  });

  testWidgets('fits every size, font scale and theme', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => const ProviderScope(child: RehearseScreen()),
      verify: (_) {
        expect(find.text('Criar sala'), findsOneWidget);
        expect(find.text('Entrar com código'), findsOneWidget);
      },
    );
  });
}
