// End-to-end flow for rehearsal-room (REH-01, 04, 08, 15, 18, 22, 24, 45,
// 47, 49, 54, 55).
//
// Real pieces: Marina's and Ana's RoomSessionControllers on loopback TCP
// with the real handshake, the real RehearsalHost / RehearsalMember,
// ActiveRoom, MasterRoomNotifier and, on Ana's phone, the real app (router,
// Tela do Cantor, Biblioteca) over an in-memory database. Replaced: mDNS
// (an in-memory Wi‑Fi per phone), the audio engines (they record every
// call) and the rehearsal clocks (both phones read the same clock the test
// moves, so "the same instant" can be checked exactly). Ana reaches the
// room through a CuttingProxy, so the test can take her network away.
//
// Artifact: every step prints a `[rehearsal-e2e] ...` line with the
// instants and positions each engine received.
import 'dart:io';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/screens/library/library_screen.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/room_fakes.dart';
import '../fixtures/room_loopback.dart';
import '../fixtures/room_phones.dart';

const _t0 = 1800000000000;

final _log = <String>[];
void _step(String line) {
  final entry = '[rehearsal-e2e] $line';
  _log.add(entry);
  // ignore: avoid_print
  print(entry);
}

/// The engine calls that move the timeline (not the per-track volumes).
List<String> _timeline(RoomPhone phone) =>
    phone.engine.calls.where((c) => !c.startsWith('volume:')).toList();

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Marina rehearses Ave Verum with Ana: song sent, start, pause and '
      'continue together, Ana drops and comes back, forged messages do '
      'nothing, Marina ends the room', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final marinaBus = RoomBus();
    final anaBus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('rehearsal_e2e_');
    final aveVerum = aveVerumIn(tmp);

    late RoomPhone marina;
    late RoomPhone ana;
    late CuttingProxy proxy;
    late MasterRoomNotifier master;
    await tester.runAsync(() async {
      // Probes as often as the app does (every 2 s by default; here
      // 500 ms) with a patient timeout, so a first probe missed under load
      // does not hold the start until a probe that never comes.
      marina = await RoomPhone.start(
        marinaBus,
        'marina',
        tmp,
        rehearsalClock: true,
        probeInterval: const Duration(milliseconds: 500),
        probeTimeout: const Duration(seconds: 3),
      );
      ana = await RoomPhone.start(anaBus, 'ana', tmp, rehearsalClock: true);
      marina.nowMs = _t0;
      ana.nowMs = _t0;

      // Criar sala with the song (REH-01).
      await marina.host(song: aveVerum);
      marina.container.listen(masterRoomProvider, (_, __) {});
      master = marina.container.read(masterRoomProvider.notifier);
      await until(() => marina.room!.host!.current.localReady,
          reason: 'Marina never loaded the song');

      // Ana's Wi‑Fi sees Marina's room through the proxy.
      final announced = await marinaBus.scan().firstWhere((r) => r.available);
      proxy = await CuttingProxy.to(announced.port);
      anaBus.announce(DiscoveredRoom(
        id: announced.id,
        host: '127.0.0.1',
        port: proxy.port,
        masterName: announced.masterName,
        songName: announced.songName,
        protocolVersion: announced.protocolVersion,
      ));
      await ana.joinRoom(marina, 'Ana');
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await proxy.close();
        await ana.dispose();
        await marina.dispose();
        await marinaBus.close();
        await anaBus.close();
        await deleteSoon(tmp);
      });
    });
    _step('Marina hosts room ${marina.room!.code} with "${aveVerum.name}"; '
        'Ana joined through the proxy');

    // Ana's phone shows the real app on the Tela do Cantor.
    final router = ana.container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: ana.container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
    router.goNamed('room-member');
    await _settle(tester, () => find.text('Escolha seu naipe'));
    await _until(
      tester,
      () =>
          marina.room!.host!.current.people.singleOrNull?.status.name ==
          'ready',
    );

    // Ana received the song and keeps it in her library (REH-04, REH-08).
    final songs = (await tester.runAsync(
            () => ana.container.read(songRepositoryProvider).getAll()))!
        .when(success: (s) => s, failure: (f) => fail(f.code));
    final received = songs.singleWhere((s) => s.id == aveVerum.id);
    expect(received.origin, SongOrigin.received);
    expect(find.text('Ave Verum Corpus'), findsOneWidget);
    expect(find.text('Sincronizado'), findsOneWidget);
    _step('Ana is ready: "${received.name}" saved as ${received.origin.name} '
        'with ${received.tracks.length} tracks; Marina sees '
        '"${marina.container.read(masterRoomProvider).summaryAt(0)}"');

    // Iniciar para todos: the same instant on both engines, 2 s ahead
    // (REH-18, REH-19).
    marina.engine.clear();
    ana.engine.clear();
    expect(master.start().isSuccess, isTrue);
    await _until(
      tester,
      () =>
          marina.engine.calls.any((c) => c.startsWith('playAt:')) &&
          ana.engine.calls.any((c) => c.startsWith('playAt:')),
    );
    final marinaStart = _instant(marina);
    final anaStart = _instant(ana);
    expect(anaStart, marinaStart);
    expect(marinaStart - _t0, greaterThanOrEqualTo(2000));
    _step('start tapped at t0=$_t0: Marina playAt=$marinaStart, Ana '
        'playAt=$anaStart (lead ${marinaStart - _t0} ms, difference '
        '${anaStart - marinaStart} ms)');

    // Pausar para todos 3 s into the song: both at the same position
    // (REH-22).
    marina.nowMs = ana.nowMs = marinaStart + 3000;
    marina.engine.clear();
    ana.engine.clear();
    expect(master.pause().isSuccess, isTrue);
    await _until(
      tester,
      () =>
          marina.engine.calls.contains('seekAllTo:3000') &&
          ana.engine.calls.contains('seekAllTo:3000'),
    );
    expect(_timeline(marina), ['pause', 'seekAllTo:3000']);
    expect(_timeline(ana), ['pause', 'seekAllTo:3000']);
    _step('pause at ${marina.nowMs}: Marina ${_timeline(marina)}, Ana '
        '${_timeline(ana)}');

    // Continuar para todos: from the paused position, again 2 s ahead
    // (REH-24).
    marina.nowMs = ana.nowMs = marinaStart + 10000;
    marina.engine.clear();
    ana.engine.clear();
    expect(master.start().isSuccess, isTrue);
    await _until(
      tester,
      () =>
          marina.engine.calls.any((c) => c.startsWith('playAt:')) &&
          ana.engine.calls.any((c) => c.startsWith('playAt:')),
    );
    final marinaResume = _instant(marina);
    expect(_instant(ana), marinaResume);
    expect(marinaResume - marina.nowMs!, greaterThanOrEqualTo(2000));
    expect(marina.container.read(masterRoomProvider).summaryAt(3000),
        'Tocando · 0:03 de 2:58');
    _step('continue at ${marina.nowMs}: Marina ${_timeline(marina)}, Ana '
        '${_timeline(ana)}');

    // Ana's Wi‑Fi drops: her audio goes on, she comes back on her own,
    // without a new request (REH-45, REH-47, REH-49).
    final pendingAgain = <String>[];
    marina.room!.controller.snapshots.listen((s) {
      for (final p in s.participants) {
        if (p.state == ParticipantState.pendingApproval) {
          pendingAgain.add(p.displayName);
        }
      }
    });
    ana.engine.clear();
    proxy
      ..blocked = true
      ..cut();
    await _settle(tester, () => find.text('Seu áudio continua tocando'));
    expect(find.text('× Sem rede'), findsOneWidget);
    expect(find.text('Reconectar agora'), findsOneWidget);
    expect(_timeline(ana), isEmpty, reason: 'the audio keeps playing');
    final attempt = tester
        .widget<Text>(find.textContaining('Reconectando'))
        .textSpan!
        .toPlainText();
    _step('Ana dropped: "× Sem rede", "Seu áudio continua tocando", '
        '"$attempt"; no engine call on Ana (${_timeline(ana)})');

    // Marina pauses while Ana is away: Ana gets it on the return (REH-49).
    marina.nowMs = ana.nowMs = marinaResume + 2000;
    marina.engine.clear();
    expect(master.pause().isSuccess, isTrue);
    await _until(tester, () => marina.engine.calls.contains('seekAllTo:5000'));
    expect(_timeline(ana), isEmpty, reason: 'Ana cannot hear the pause yet');
    _step('Marina paused at ${marina.nowMs} while Ana was away: Marina '
        '${_timeline(marina)}, Ana ${_timeline(ana)}');

    proxy.blocked = false;
    await _settle(tester, () => find.text('Sincronizado'));
    await _until(tester, () => ana.engine.calls.contains('seekAllTo:5000'));
    expect(_timeline(ana), ['pause', 'seekAllTo:5000']);
    expect(pendingAgain, isEmpty, reason: 'the return needs no approval');
    expect(
      marina.room!.controller.currentSnapshot!.participants
          .singleWhere((p) => p.id == const ParticipantId('ana'))
          .state,
      ParticipantState.connected,
    );
    expect(find.text('Seu áudio continua tocando'), findsNothing);
    _step('Ana is back without a request (pending seen: $pendingAgain); '
        'her engine applied the pause: ${_timeline(ana)}');

    // Forged and unauthorized messages change nothing (REH-15).
    final bruno = await tester.runAsync(
      () => HandSinger.join(marinaBus, marina.room!, 'Bruno'),
    );
    marina.engine.clear();
    ana.engine.clear();
    await tester.runAsync(() async {
      await bruno!.send(RoomPlaybackStateMessage(RoomPlaybackState(
        songId: aveVerum.id,
        songRevision: 1,
        phase: RoomPhase.playing,
        anchorEpochMs: _t0,
        stateRevision: 999,
      )));
      await bruno.send(const RoomEndedMessage());
      final raw = await Socket.connect('127.0.0.1', proxy.port);
      raw.add(List<int>.generate(64, (i) => (i * 37) & 0xff));
      await raw.flush();
      await raw.close();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(marina.container.read(masterRoomProvider).phase, RoomPhase.paused);
    expect(_timeline(marina), isEmpty);
    expect(_timeline(ana), isEmpty);
    expect(find.text('Sincronizado'), findsOneWidget);
    _step('Bruno sent a "playing" state and "room ended", and a raw socket '
        'sent 64 forged bytes: Marina still '
        '${marina.container.read(masterRoomProvider).phase.name}, engine '
        'calls Marina ${_timeline(marina)} Ana ${_timeline(ana)}');
    await tester.runAsync(() => bruno!.dispose());

    // Encerrar: Ana stops, does not try to come back and lands on the
    // Biblioteca with the message (REH-54, REH-55).
    ana.engine.clear();
    await tester.runAsync(master.end);
    await _settle(tester, () => find.text('O Mestre encerrou a sala.'));
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(ana.engine.calls, contains('stop'));
    expect(ana.room, isNull);
    expect(marina.room, isNull);
    await _settle(tester, () => find.text('Ave Verum Corpus'));
    _step('Marina ended the room: Ana ${_timeline(ana)}, on the Biblioteca '
        'with "O Mestre encerrou a sala." and the received song listed');

    // ignore: avoid_print
    print(['rehearsal-room e2e artifact', ..._log].join('\n'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}

/// The last `playAt:<epochMs>` the engine received.
int _instant(RoomPhone phone) => int.parse(phone.engine.calls
    .lastWhere((c) => c.startsWith('playAt:'))
    .substring('playAt:'.length));

/// Lets real sockets run, pumping frames until [finder] shows something.
Future<void> _settle(WidgetTester tester, Finder Function() finder) async {
  for (var i = 0; i < 750 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _until(WidgetTester tester, bool Function() test) async {
  for (var i = 0; i < 750 && !test(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(test(), isTrue);
}
