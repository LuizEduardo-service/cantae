import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/routing/open_solo_player.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../fixtures/room_fakes.dart';

// Failure modes (REH-71): with no room the Modo solo does not open; with a
// room it opens anyway (and takes the room's audio engine), or it stays
// closed without saying why.
Future<void> _pump(WidgetTester tester, {required bool inRoom}) =>
    tester.pumpWidget(ProviderScope(
      overrides: [
        activeRoomProvider
            .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: inRoom)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => openSoloPlayer(context, ref, 'ave'),
                    child: const Text('Ensaiar só'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/solo-player/:id',
              name: 'solo-player',
              builder: (context, state) =>
                  Text('route:solo-player:${state.pathParameters['id']}'),
            ),
          ],
        ),
      ),
    ));

void main() {
  testWidgets('with no room it opens the Modo solo', (tester) async {
    await _pump(tester, inRoom: false);

    await tester.tap(find.text('Ensaiar só'));
    await tester.pumpAndSettle();

    expect(find.text('route:solo-player:ave'), findsOneWidget);
  });

  testWidgets(
      'in a room it stays put and says "Saia da sala para usar o Modo solo." '
      '(REH-71)', (tester) async {
    await _pump(tester, inRoom: true);

    await tester.tap(find.text('Ensaiar só'));
    await tester.pump();

    expect(find.text('Saia da sala para usar o Modo solo.'), findsOneWidget);
    expect(find.text('route:solo-player:ave'), findsNothing);
    expect(find.text('Ensaiar só'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
