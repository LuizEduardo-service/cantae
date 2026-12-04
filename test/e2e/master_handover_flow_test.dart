// End-to-end flow for "Passar mestre" (CTL-34, CTL-35, CTL-36, CTL-37,
// CTL-41, CTL-42).
//
// Real pieces: Marina's, Pedro's, Ana's and Bia's RoomSessionControllers on
// loopback TCP with the real handshake, the real RehearsalHost /
// RehearsalMember (and their adopted copies after the swap), ActiveRoom,
// and the MasterRoomNotifier / SingerRoomNotifier the screens use.
// Replaced: mDNS (one in-memory Wi‑Fi), the audio engines (they record
// every call) and the clocks (all phones read one test clock, frozen, so
// "the same instant" is exact; the loop jumps are real timers set from it).
//
// What can go wrong: the swap stops the audio (an engine gets `pause` that
// is not a loop jump); Ana has to ask to come in again, or never reaches
// Pedro; the next loop jump moves; Pedro cannot pause the room, or Marina,
// now a singer, does not follow him; someone is not told who the master
// is; a request waiting for Marina's approval is left hanging or is taken
// by Pedro; a forged offer from Ana changes the room.
//
// Artifact: every check prints a `[handover-e2e] ...` line with what each
// engine received.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/room_fakes.dart';
import '../fixtures/room_loopback.dart';
import '../fixtures/room_phones.dart';

const _t0 = 1800000000000;
const _loopStart = 10000;

void _step(String line) {
  // ignore: avoid_print
  print('[handover-e2e] $line');
}

/// The engine calls that move the timeline (not the per-track volumes),
/// from index [from] on.
List<String> _timeline(RoomPhone phone, [int from = 0]) => phone.engine.calls
    .sublist(from)
    .where((c) => !c.startsWith('volume:'))
    .toList();

/// A `pause` that is not the start of a loop jump (`pause`,
/// `seekAllTo:<loop start>`, `playAt:`): the audio stopping.
int _stops(RoomPhone phone, int from) {
  final calls = _timeline(phone, from);
  var stops = 0;
  for (var i = 0; i < calls.length; i++) {
    if (calls[i] != 'pause') continue;
    final jump = i + 2 < calls.length &&
        calls[i + 1] == 'seekAllTo:$_loopStart' &&
        calls[i + 2].startsWith('playAt:');
    if (!jump) stops++;
  }
  return stops;
}

/// The instants at which [phone] starts the section again.
List<int> _loopStarts(RoomPhone phone, int from) {
  final calls = _timeline(phone, from);
  return [
    for (var i = 0; i + 1 < calls.length; i++)
      if (calls[i] == 'seekAllTo:$_loopStart' &&
          calls[i + 1].startsWith('playAt:'))
        int.parse(calls[i + 1].substring('playAt:'.length)),
  ];
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'Marina passes the master to Pedro while the song loops: Ana returns '
      'to Pedro without asking, no engine stops, the next jump keeps its '
      'instant, Pedro pauses everyone (Marina too), a waiting request is '
      'refused with the new text and a forged offer from Ana does nothing',
      () async {
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('handover_e2e_');
    final aveVerum = aveVerumIn(tmp);
    final phones = <RoomPhone>[];
    Future<RoomPhone> phone(String id) async {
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

    final subscriptions = <StreamSubscription<Object?>>[];
    addTearDown(() async {
      for (final s in subscriptions) {
        await s.cancel();
      }
      for (final p in phones) {
        await p.dispose();
      }
      await bus.close();
      await deleteSoon(tmp);
    });
    void setClock(int ms) {
      for (final p in phones) {
        p.nowMs = ms;
      }
    }

    final marina = await phone('marina');
    final pedro = await phone('pedro');
    final ana = await phone('ana');
    final bia = await phone('bia');

    // Marina hosts Ave Verum; Pedro and Ana join and load it.
    await marina.host(song: aveVerum);
    marina.container.listen(masterRoomProvider, (_, __) {});
    final marinaMaster = marina.container.read(masterRoomProvider.notifier);
    final host = marina.room!.host!;
    await until(() => host.current.localReady,
        reason: 'Marina never loaded the song');
    await pedro.joinRoom(marina, 'Pedro');
    await ana.joinRoom(marina, 'Ana');
    for (final p in [pedro, ana]) {
      await until(() => p.room!.member!.current.load == MemberLoad.ready,
          reason: '${p.root.path} never loaded the song');
      p.container.listen(singerRoomProvider, (_, __) {});
    }
    await until(() =>
        host.current.people.length == 2 &&
        host.current.people.every((p) => p.status == PersonStatus.ready));
    final anaToasts = <String>[];
    subscriptions.add(ana.container
        .read(singerRoomProvider.notifier)
        .toasts
        .listen(anaToasts.add));
    _step('Marina hosts room ${marina.room!.code}; Pedro and Ana joined and '
        'loaded "${aveVerum.name}"');

    // The song plays with the loop 0:10–0:20.
    expect(marinaMaster.start().isSuccess, isTrue);
    for (final p in [pedro, ana]) {
      await until(
          () => p.room!.member!.current.state?.phase == RoomPhase.playing);
    }
    final anchor =
        host.current.state.anchorEpochMs - host.current.state.anchorPositionMs;
    setClock(anchor + _loopStart);
    expect(marinaMaster.loopAction().isSuccess, isTrue);
    final loopSetAt = anchor + 20000;
    setClock(loopSetAt);
    final marks = {
      for (final p in [marina, pedro, ana]) p: p.engine.calls.length
    };
    expect(marinaMaster.loopAction().isSuccess, isTrue);
    for (final p in [marina, pedro, ana]) {
      await until(() => _loopStarts(p, marks[p]!).isNotEmpty,
          reason: 'a phone never started the loop');
    }
    final wrap = loopSetAt + RoomPlaybackState.loopBreathMs;
    for (final p in [marina, pedro, ana]) {
      expect(_loopStarts(p, marks[p]!), [wrap]);
    }
    _step('loop 0:10–0:20 set at $loopSetAt; all three start the section at '
        '$wrap');

    // Bia asks to come in and waits for Marina.
    final search = (await bia.rooms.search())
        .when(success: (s) => s, failure: (f) => fail(f.code));
    final found = await search
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
    final biaJoin =
        bia.rooms.join(found, marina.room!.code!, displayName: 'Bia');
    await until(() =>
        marina.room!.controller.currentSnapshot?.participants.any((p) =>
            p.displayName == 'Bia' &&
            p.state == ParticipantState.pendingApproval) ??
        false);
    _step('Bia asks to come in and waits for Marina');

    // "Passar mestre" to Pedro.
    for (final p in [marina, pedro, ana]) {
      marks[p] = p.engine.calls.length;
    }
    final before = marina.room!;
    const pedroId = ParticipantId('pedro');
    await until(() =>
        marinaMaster.state.passMasterCandidates.any((c) => c.id == pedroId));
    final passed = await marinaMaster.passMasterTo(pedroId);
    expect(passed.isSuccess, isTrue);
    final pedroRoom = pedro.room!;
    final marinaRoom = marina.room!;
    expect(pedroRoom.role, RoomRole.host);
    expect(marinaRoom.role, RoomRole.member);
    expect(pedroRoom.roomId, before.roomId);
    expect(pedroRoom.code, before.code);
    expect(
        pedro.container.read(roomRoleNoticeProvider), 'Você agora é o Mestre.');
    expect(marina.container.read(roomRoleNoticeProvider),
        'Pedro agora é o Mestre.');
    _step('Marina passed the master: Pedro hosts room ${pedroRoom.code} '
        '(same id ${pedroRoom.roomId.value}); Pedro is told "'
        '${pedro.container.read(roomRoleNoticeProvider)}", Marina "'
        '${marina.container.read(roomRoleNoticeProvider)}"');

    // Ana returns to Pedro without a request (CTL-35); nobody waits for
    // approval on Pedro's room.
    final pendingOnPedro = <String>[];
    subscriptions.add(pedroRoom.controller.snapshots.listen((s) {
      for (final p in s.participants) {
        if (p.state == ParticipantState.pendingApproval) {
          pendingOnPedro.add(p.displayName);
        }
      }
    }));
    final pedroHost = pedroRoom.host!;
    await until(
      () => pedroHost.current.people
          .where((p) => p.status == PersonStatus.ready)
          .map((p) => p.name)
          .toSet()
          .containsAll(['Ana', 'Marina']),
      timeout: const Duration(seconds: 10),
      reason: 'Ana and Marina never returned to Pedro',
    );
    final anaMember = ana.room!.member!;
    expect(ana.room!.role, RoomRole.member);
    expect(anaMember.current.connection, MemberConnection.synced);
    expect(pendingOnPedro, isEmpty);
    await until(() => anaToasts.contains('Pedro agora é o Mestre.'));
    expect(ana.container.read(singerRoomProvider).masterName, 'Pedro');
    _step('Ana and Marina are back with Pedro (people: '
        '${pedroHost.current.people.map((p) => '${p.name} ${p.status.name}').toList()}'
        '); requests on Pedro: $pendingOnPedro; Ana is told "Pedro agora é o '
        'Mestre."');

    // Bia's request is refused with the new text (CTL-41).
    final biaOutcome = await biaJoin.timeout(const Duration(seconds: 5));
    expect(biaOutcome, JoinOutcome.masterChanged);
    _step('Bia\'s request ends as ${biaOutcome.name} ("A sala mudou de '
        'Mestre. Peça para entrar de novo.")');

    // No engine stopped during the swap (CTL-35), and the room still plays.
    for (final p in [marina, pedro, ana]) {
      expect(_stops(p, marks[p]!), 0,
          reason: '${p.root.path}: ${_timeline(p, marks[p]!)}');
      expect(
          _timeline(p, marks[p]!).where((c) => c.startsWith('load:')), isEmpty);
    }
    expect(pedroHost.current.state.phase, RoomPhase.playing);
    _step('during the swap: Marina ${_timeline(marina, marks[marina]!)}, '
        'Pedro ${_timeline(pedro, marks[pedro]!)}, Ana '
        '${_timeline(ana, marks[ana]!)} (no pause, no reload)');

    // The next loop jump keeps its instant on every phone.
    final nextStart = wrap + 10000 + RoomPlaybackState.loopBreathMs;
    for (final p in [marina, pedro, ana]) {
      await until(() => _loopStarts(p, marks[p]!).isNotEmpty,
          timeout: const Duration(seconds: 20),
          reason: 'a phone never jumped back after the swap');
    }
    for (final p in [marina, pedro, ana]) {
      expect(_loopStarts(p, marks[p]!).first, nextStart);
      expect(_stops(p, marks[p]!), 0);
    }
    _step('next jump after the swap: Marina '
        '${_loopStarts(marina, marks[marina]!)}, Pedro '
        '${_loopStarts(pedro, marks[pedro]!)}, Ana '
        '${_loopStarts(ana, marks[ana]!)} (expected $nextStart)');

    // A forged offer from Ana changes nothing (CTL-42).
    final forgedAt = <RoomPhone, int>{
      for (final p in [marina, pedro, ana]) p: p.engine.calls.length,
    };
    await ana.room!.controller.sendEnvelope(
        HandoverOfferMessage(Uint8List.fromList(List.filled(64, 7))).encode());
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(pedro.room!.role, RoomRole.host);
    expect(pedro.room, same(pedroRoom));
    expect(ana.room!.role, RoomRole.member);
    expect(marina.room!.role, RoomRole.member);
    expect(pedroHost.current.handingOverTo, isNull);
    expect(pedroHost.current.people.length, 2);
    for (final p in [marina, pedro, ana]) {
      expect(_stops(p, forgedAt[p]!), 0);
    }
    _step('a forged handover offer from Ana: Pedro still hosts, '
        '${pedroHost.current.people.length} people, no engine change');

    // Pedro pauses for everyone; Marina, now a singer, pauses too (CTL-36).
    pedro.container.listen(masterRoomProvider, (_, __) {});
    final pedroMaster = pedro.container.read(masterRoomProvider.notifier);
    await until(() => pedroMaster.state.inRoom);
    expect(pedroMaster.state.masterName, 'Pedro');
    final pauseAt = nextStart + 2000;
    setClock(pauseAt);
    final paused = <RoomPhone, int>{
      for (final p in [marina, pedro, ana]) p: p.engine.calls.length,
    };
    expect(pedroMaster.pause().isSuccess, isTrue);
    for (final p in [marina, ana]) {
      await until(
          () => p.room!.member!.current.state?.phase == RoomPhase.paused,
          reason: 'a singer did not pause with Pedro');
    }
    const held = 'seekAllTo:${_loopStart + 2000}';
    for (final p in [marina, pedro, ana]) {
      await until(() => _timeline(p, paused[p]!).contains(held));
      expect(_timeline(p, paused[p]!), containsAllInOrder(['pause', held]));
    }
    _step('Pedro pauses for everyone at $pauseAt: Marina '
        '${_timeline(marina, paused[marina]!)}, Pedro '
        '${_timeline(pedro, paused[pedro]!)}, Ana '
        '${_timeline(ana, paused[ana]!)}');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
