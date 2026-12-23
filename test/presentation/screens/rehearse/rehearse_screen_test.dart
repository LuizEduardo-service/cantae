import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/session/system_settings.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/join_room_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/screens/rehearse/rehearse_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/wifi_rooms.dart';
import '../../../helpers/layout_matrix.dart';

// Failure modes (NAV-08..10, UI_SPEC §6.2c): a text other than the spec's;
// two primary actions or "Criar sala" not the primary; "Criar sala" carries a
// song or opens the wrong route; "Entrar com código" opens with a room
// chosen; the footer is cut at 320 dp / 200 %.

class _Settings implements SystemSettings {
  var opened = 0;

  @override
  Future<void> openAppSettings() async => opened++;
}

/// Overrides so the screen searches the test's Wi‑Fi, not the network.
List<Override> _overrides(WifiRooms rooms, [SystemSettings? settings]) => [
      activeRoomProvider.overrideWith((ref) => rooms),
      systemSettingsProvider.overrideWithValue(settings ?? _Settings()),
      joinSearchTimeoutProvider
          .overrideWithValue(const Duration(milliseconds: 100)),
    ];

Future<void> _pump(WidgetTester tester,
    {WifiRooms? rooms, SystemSettings? settings}) async {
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
    overrides: _overrides(rooms ?? WifiRooms(), settings),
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
      (_) => ProviderScope(
          overrides: _overrides(WifiRooms()), child: const RehearseScreen()),
      verify: (_) {
        expect(find.text('Criar sala'), findsOneWidget);
        expect(find.text('Entrar com código'), findsOneWidget);
      },
    );
  });

  // NAV-08, NAV-12: the rooms on this Wi‑Fi and the states of the search.
  group('rooms on this Wi‑Fi', () {
    testWidgets('a room found shows its Mestre and song, never a code',
        (tester) async {
      final rooms = WifiRooms();
      await _pump(tester, rooms: rooms);

      rooms.wifi.add(marina);
      // The event lands, then the screen rebuilds on the next frame.
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Marina'), findsOneWidget);
      expect(find.textContaining('Ave Verum Corpus'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d{4}')), findsNothing);
    });

    testWidgets('tapping a room opens Entrar em sala with it (NAV-11)',
        (tester) async {
      final rooms = WifiRooms();
      await _pump(tester, rooms: rooms);
      rooms.wifi.add(marina);
      await tester.pump();
      await tester.pump();

      await tester.tap(find.textContaining('Marina'));
      await tester.pumpAndSettle();

      expect(find.text('route:room-join:marina'), findsOneWidget);
    });

    testWidgets('while searching: "Procurando…" as a live region',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);

      expect(find.text('Procurando…'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Procurando…')),
        isSemantics(isLiveRegion: true),
      );
      semantics.dispose();
    });

    testWidgets(
        'none found: "Nenhuma sala neste Wi‑Fi"; "Procurar de novo" '
        'searches again', (tester) async {
      final rooms = WifiRooms();
      await _pump(tester, rooms: rooms);
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Nenhuma sala neste Wi‑Fi'), findsOneWidget);
      expect(find.text('Procurando…'), findsNothing);
      await tester.tap(find.text('Procurar de novo'));
      await tester.pump();
      expect(rooms.searches, 2);
    });

    testWidgets(
        'permission denied: "Sem acesso à rede local"; "Abrir ajustes" '
        'opens the settings', (tester) async {
      final rooms = WifiRooms();
      final settings = _Settings();
      await _pump(tester, rooms: rooms, settings: settings);

      rooms.wifi.addError(NetworkFailure(code: 'discovery.permission-denied'));
      // The event lands, then the screen rebuilds on the next frame.
      await tester.pump();
      await tester.pump();

      expect(find.text('Sem acesso à rede local'), findsOneWidget);
      await tester.tap(find.text('Abrir ajustes'));
      expect(settings.opened, 1);
    });
  });

  // NAV-13: the search runs only while the tab shows.
  testWidgets('tickers off stop the search; on again searches again',
      (tester) async {
    final rooms = WifiRooms();
    final visible = ValueNotifier(true);
    await tester.pumpWidget(ProviderScope(
      overrides: _overrides(rooms),
      child: MaterialApp(
        theme: AppTheme.light,
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (context, on, _) =>
              TickerMode(enabled: on, child: const RehearseScreen()),
        ),
      ),
    ));
    await tester.pump();
    expect(rooms.searches, 1);
    expect(rooms.wifi.hasListener, isTrue);

    visible.value = false;
    await tester.pump();
    expect(rooms.wifi.hasListener, isFalse);

    visible.value = true;
    await tester.pump();
    expect(rooms.searches, 2);
    expect(rooms.wifi.hasListener, isTrue);
  });
}
