// End-to-end flow for "Passar mestre" with a Visitante in the room (VIS-16,
// VIS-51, VIS-53).
//
// Real pieces: Marina's, Pedro's and Ana's RoomSessionControllers on
// loopback TCP with the real handshake, the real RehearsalHost /
// RehearsalMember (and their adopted copies after the swap), ActiveRoom,
// MasterRoomNotifier and VisitorRoomNotifier. Replaced: mDNS (Marina and
// Pedro share one in-memory Wi‑Fi; Ana sees the same rooms through proxies
// the test can cut), the audio engines (they record every call) and the
// clocks (one test clock for all phones).
//
// What can go wrong: Ana is offered the master; the swap stops Ana's
// audio; Ana has to ask to come in again, comes back as Cantor, loses her
// audio grant or is not "pronto" on Pedro; after a short drop Pedro asks
// for approval again or forgets her role and grant.
//
// Artifact: every check prints a `[visitor-handover-e2e] ...` line.
import 'dart:async';
import 'dart:io';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/visitor_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/room_fakes.dart';
import '../fixtures/room_loopback.dart';
import '../fixtures/room_phones.dart';

const _t0 = 1800000000000;

void _step(String line) {
  // ignore: avoid_print
  print('[visitor-handover-e2e] $line');
}

/// The engine calls that stop the audio (not volumes, not loads).
List<String> _stops(RoomPhone phone, int from) => phone.engine.calls
    .sublist(from)
    .where((c) => c == 'pause' || c == 'stop')
    .toList();

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'Marina passes the master to Pedro with Ana as Visitante with audio: '
      'Ana is not offered the room, keeps playing, returns to Pedro without '
      'asking as a ready Visitante, and after a short drop comes back the '
      'same way', () async {
    final wifi = RoomBus();
    final anaWifi = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('visitor_handover_e2e_');
    final aveVerum = aveVerumIn(tmp);
    final phones = <RoomPhone>[];
    final proxies = <int, CuttingProxy>{};
    final subscriptions = <StreamSubscription<Object?>>[];
    addTearDown(() async {
      for (final s in subscriptions) {
        await s.cancel();
      }
      for (final p in phones) {
        await p.dispose();
      }
      for (final proxy in proxies.values) {
        proxy.cut();
      }
      await wifi.close();
      await anaWifi.close();
      await deleteSoon(tmp);
    });

    // Ana's Wi‑Fi: every room on the shared Wi‑Fi, reached through a proxy.
    subscriptions.add(wifi.scan().listen((room) async {
      if (!room.available) {
        anaWifi.withdraw(room.id, room.generation);
        return;
      }
      final proxy = proxies[room.port] ??= await CuttingProxy.to(room.port);
      anaWifi.announce(DiscoveredRoom(
        id: room.id,
        host: '127.0.0.1',
        port: proxy.port,
        generation: room.generation,
        masterName: room.masterName,
        songName: room.songName,
        protocolVersion: room.protocolVersion,
      ));
    }));

    Future<RoomPhone> phone(String id, RoomBus bus) async {
      final p = await RoomPhone.start(
        bus,
        id,
        tmp,
        rehearsalClock: true,
        probeInterval: const Duration(milliseconds: 100),
        probeTimeout: const Duration(seconds: 2),
      )
        ..nowMs = _t0;
      phones.add(p);
      return p;
    }

    final marina = await phone('marina', wifi);
    final pedro = await phone('pedro', wifi);
    final ana = await phone('ana', anaWifi);
    const anaId = ParticipantId('ana');
    const pedroId = ParticipantId('pedro');

    // Marina hosts; Pedro joins as Cantor, Ana as Visitante with audio.
    await marina.host(song: aveVerum);
    marina.container.listen(masterRoomProvider, (_, __) {});
    final marinaMaster = marina.container.read(masterRoomProvider.notifier);
    final host = marina.room!.host!;
    await until(() => host.current.localReady);
    await pedro.joinRoom(marina, 'Pedro');
    await ana.joinRoom(marina, 'Ana', memberRole: MemberRole.visitor);
    ana.container.listen(visitorRoomProvider, (_, __) {});
    await until(() => host.current.people.any((p) => p.id == anaId));
    expect(marinaMaster.grantAudio(anaId).isSuccess, isTrue);
    for (final p in [pedro, ana]) {
      await until(() => p.room!.member!.current.load == MemberLoad.ready,
          reason: '${p.root.path} never loaded the song');
    }
    await until(() =>
        host.current.people.length == 2 &&
        host.current.people.every((p) => p.status == PersonStatus.ready));
    _step('Marina hosts room ${marina.room!.code}; Pedro (Cantor) and Ana '
        '(Visitante, audio ${host.current.people.singleWhere((p) => p.id == anaId).audio.name}) '
        'loaded "${aveVerum.name}"');

    // Ana is never offered the master (VIS-16).
    await until(() =>
        marinaMaster.state.passMasterCandidates.any((c) => c.id == pedroId));
    final candidates =
        marinaMaster.state.passMasterCandidates.map((c) => c.id).toList();
    expect(candidates, [pedroId]);
    _step('"Passar mestre" lists ${candidates.map((c) => c.value).toList()}');

    // The song plays; Marina passes the master to Pedro.
    expect(marinaMaster.start().isSuccess, isTrue);
    await until(() =>
        ana.room!.member!.current.state?.phase == RoomPhase.playing &&
        ana.engine.calls.any((c) => c.startsWith('playAt:')));
    // 30 s into the song for every phone.
    for (final p in phones) {
      p.nowMs = _t0 + 30000;
    }
    final anaMark = ana.engine.calls.length;
    final pendingOnPedro = <String>[];
    expect((await marinaMaster.passMasterTo(pedroId)).isSuccess, isTrue);
    final pedroRoom = pedro.room!;
    expect(pedroRoom.role, RoomRole.host);
    subscriptions.add(pedroRoom.controller.snapshots.listen((s) {
      for (final p in s.participants) {
        if (p.state == ParticipantState.pendingApproval) {
          pendingOnPedro.add(p.displayName);
        }
      }
    }));

    // Ana returns to Pedro on her own, as Visitante with audio, ready
    // (VIS-51).
    final pedroHost = pedroRoom.host!;
    RehearsalPerson? anaOnPedro() =>
        pedroHost.current.people.where((p) => p.id == anaId).firstOrNull;
    await until(
      () => anaOnPedro()?.status == PersonStatus.ready,
      timeout: const Duration(seconds: 10),
      reason: 'Ana never returned to Pedro ready',
    );
    expect(anaOnPedro()!.role, MemberRole.visitor);
    expect(anaOnPedro()!.audio, AudioAccess.granted);
    expect(pendingOnPedro, isEmpty);
    expect(_stops(ana, anaMark), isEmpty, reason: 'Ana\'s audio stopped');
    final anaScreen = ana.container.read(visitorRoomProvider);
    expect(anaScreen.card, VisitorCard.granted);
    await until(
        () => ana.container.read(visitorRoomProvider).masterName == 'Pedro');
    _step('Ana is back with Pedro without a request (pending: '
        '$pendingOnPedro) as ${anaOnPedro()!.role.name}, audio '
        '${anaOnPedro()!.audio.name}, ${anaOnPedro()!.status.name}; her '
        'engine stops since the swap: ${_stops(ana, anaMark)}; her card '
        '"${anaScreen.cardTitle}", Mestre '
        '${ana.container.read(visitorRoomProvider).masterName}');

    // Ana's Wi‑Fi drops for a moment: Pedro takes her back without
    // approval, with the same role and grant (VIS-53).
    final dropMark = ana.engine.calls.length;
    for (final proxy in proxies.values) {
      proxy
        ..blocked = true
        ..cut();
    }
    await until(() => anaOnPedro()?.status == PersonStatus.offline,
        reason: 'Pedro never saw Ana drop');
    await until(
        () => ana.room!.member!.current.connection == MemberConnection.offline);
    final whileAway = _stops(ana, dropMark);
    expect(whileAway, isEmpty, reason: "the drop stopped Ana's audio");
    for (final proxy in proxies.values) {
      proxy.blocked = false;
    }
    await until(
      () => anaOnPedro()?.status == PersonStatus.ready,
      timeout: const Duration(seconds: 10),
      reason: 'Ana never came back to Pedro',
    );
    expect(anaOnPedro()!.role, MemberRole.visitor);
    expect(anaOnPedro()!.audio, AudioAccess.granted);
    expect(pendingOnPedro, isEmpty);
    // Back in, Ana realigns to the room as a Cantor does (REH-49).
    final back = ana.engine.calls
        .sublist(dropMark)
        .where((c) => !c.startsWith('volume:'))
        .toList();
    expect(ana.room!.member!.current.audio, VisitorAudio.granted);
    _step('Ana dropped and came back to Pedro without approval (pending: '
        '$pendingOnPedro) as ${anaOnPedro()!.role.name}, audio '
        '${anaOnPedro()!.audio.name}; engine stops while away: $whileAway; '
        'back in: $back');
  });
}
