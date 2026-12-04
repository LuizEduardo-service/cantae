import 'dart:io';

import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/room_singer/singer_room_screen.dart';
import 'package:cantae/presentation/screens/room_visitor/visitor_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/room_fakes.dart';
import '../../../fixtures/room_phones.dart';

// The `room-member` route on Ana's phone, with real controllers on
// loopback TCP (VIS-05, VIS-06, VIS-07). What can go wrong: a Visitante
// lands on the Tela do Cantor (and could pick a naipe), a Cantor lands on
// the Tela do Visitante, a Cantor request approved as Visitante keeps the
// Tela do Cantor or is never told why.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<void> openRoom(
    WidgetTester tester, {
    required MemberRole asked,
    required bool asVisitor,
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('room_member_');
    late RoomPhone marina;
    late RoomPhone ana;
    await tester.runAsync(() async {
      marina = await RoomPhone.start(bus, 'marina', tmp);
      ana = await RoomPhone.start(bus, 'ana', tmp);
      await marina.host();
      await ana.joinRoom(marina, 'Ana',
          memberRole: asked, asVisitor: asVisitor);
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await ana.dispose();
        await marina.dispose();
        await bus.close();
        await deleteSoon(tmp);
      });
    });
    final router = ana.container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: ana.container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
    router.goNamed('room-member');
    await tester.pump();
  }

  /// Lets real sockets run, pumping frames until [test] holds.
  Future<void> until(WidgetTester tester, bool Function() test) async {
    for (var i = 0; i < 250 && !test(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(test(), isTrue);
  }

  bool visitorScreen() =>
      find.byType(VisitorRoomScreen).evaluate().isNotEmpty &&
      find.byType(SingerRoomScreen).evaluate().isEmpty;

  testWidgets('a Visitante request approved: the Tela do Visitante (VIS-05)',
      (tester) async {
    await openRoom(tester, asked: MemberRole.visitor, asVisitor: false);

    await until(tester, visitorScreen);
    expect(find.text('Você está sem áudio'), findsOneWidget);
    expect(find.text('Marina aprovou você como Visitante.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a Cantor request approved: the Tela do Cantor (VIS-07)',
      (tester) async {
    await openRoom(tester, asked: MemberRole.singer, asVisitor: false);

    await until(
        tester,
        () => find
            .text('Aguardando o Mestre escolher a música')
            .evaluate()
            .isNotEmpty);
    expect(find.byType(SingerRoomScreen), findsOneWidget);
    expect(find.byType(VisitorRoomScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'a Cantor request approved as Visitante: the Tela do Visitante with '
      '"Marina aprovou você como Visitante." (VIS-06)', (tester) async {
    await openRoom(tester, asked: MemberRole.singer, asVisitor: true);

    await until(tester, visitorScreen);
    await until(
        tester,
        () => find
            .text('Marina aprovou você como Visitante.')
            .evaluate()
            .isNotEmpty);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}
