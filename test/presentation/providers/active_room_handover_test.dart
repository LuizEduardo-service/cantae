import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/session_transport.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

/// Pedro's TCP: while [held] is set, his writes wait (an "accepted" still
/// on its way when the old master times out).
class _HoldingTransport implements SessionTransport {
  final _tcp = TcpSessionTransport();
  Completer<void>? held;

  void release() {
    final h = held;
    held = null;
    h?.complete();
  }

  @override
  Future<void> listen(int port) => _tcp.listen(port);

  @override
  int get boundPort => _tcp.boundPort;

  @override
  Future<ParticipantId> connect(String host, int port) =>
      _tcp.connect(host, port);

  @override
  Stream<ParticipantId> get incomingConnections => _tcp.incomingConnections;

  @override
  Stream<ParticipantId> get closedConnections => _tcp.closedConnections;

  @override
  Stream<Uint8List> receive(ParticipantId id) => _tcp.receive(id);

  @override
  Future<void> send(ParticipantId id, Uint8List bytes) async {
    final h = held;
    if (h != null) await h.future;
    return _tcp.send(id, bytes);
  }

  @override
  Future<void> close(ParticipantId id) => _tcp.close(id);
}

// Failure modes, the role swap on "Passar mestre" (CTL-34, CTL-36,
// CTL-37) and the room closing itself (CTL-29):
// - after the swap the new master is still a singer, or the old master
//   still a host, or either ends up in another room (other id or code);
// - the swap pauses, seeks or reloads an engine (the audio stops);
// - the naipe and mix are lost on either phone (a new listening);
// - the old master never returns to the new master as a singer;
// - nobody is told "Você agora é o Mestre." / "Pedro agora é o Mestre.";
// - the new master failing to host the room still swaps the old master
//   out, so the room has no master;
// - an "accepted" that reaches the old master after its timeout (or no
//   confirmation at all) leaves the new master hosting an empty copy of
//   the room while everyone stays with the old master (split room), or
//   the new master cannot return to the old one;
// - the room closing after 30 min without activity leaves the master on
//   the room screen, or says nothing on the Biblioteca (master and
//   singer).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RoomBus bus;
  late Directory tmp;
  late Song aveVerum;
  final phones = <RoomPhone>[];

  setUp(() async {
    bus = RoomBus();
    tmp = await Directory.systemTemp.createTemp('active_room_handover_');
    aveVerum = aveVerumIn(tmp);
  });

  tearDown(() async {
    for (final p in phones) {
      await p.dispose();
    }
    phones.clear();
    await bus.close();
    await deleteSoon(tmp);
  });

  Future<RoomPhone> phone(String id, {bool clocked = false}) async {
    final p = await RoomPhone.start(
      bus,
      id,
      tmp,
      rehearsalClock: clocked,
      probeInterval:
          clocked ? const Duration(milliseconds: 20) : const Duration(hours: 1),
      probeTimeout: const Duration(milliseconds: 200),
    );
    phones.add(p);
    return p;
  }

  const pedroId = ParticipantId('pedro');

  /// Marina hosts Ave Verum, Pedro joins and both have the song loaded.
  Future<(RoomPhone, RoomPhone)> roomWithPedro() async {
    final marina = await phone('marina');
    final pedro = await phone('pedro');
    await marina.host(song: aveVerum);
    await until(() => marina.room!.host!.current.localReady);
    await pedro.joinRoom(marina, 'Pedro');
    await until(() => pedro.room!.member!.current.load == MemberLoad.ready,
        reason: 'Pedro never loaded the song');
    await until(() =>
        marina.room!.host!.current.people.single.status == PersonStatus.ready);
    return (marina, pedro);
  }

  test(
      'passing the master swaps the roles on the same room, keeps each '
      'phone listening as it was, never pauses and tells both (CTL-34, '
      'CTL-36, CTL-37)', () async {
    final (marina, pedro) = await roomWithPedro();
    final before = marina.room!;
    marina.container.listen(masterRoomProvider, (_, __) {});
    pedro.container.listen(singerRoomProvider, (_, __) {});
    await marina.container
        .read(masterRoomProvider.notifier)
        .chooseNaipe(const NaipeKey(Naipe.tenor));
    await pedro.container
        .read(singerRoomProvider.notifier)
        .chooseNaipe(const NaipeKey(Naipe.soprano));
    final marinaListening = before.listening!;
    final pedroListening = pedro.room!.listening!;
    expect(before.host!.start().isSuccess, isTrue);
    await until(
        () => pedro.room!.member!.current.state?.phase == RoomPhase.playing);
    marina.engine.clear();
    pedro.engine.clear();

    final passed = await marina.rooms.handOver(pedroId);

    expect(passed.isSuccess, isTrue);
    final atPedro = pedro.room!;
    final atMarina = marina.room!;
    expect(atPedro.role, RoomRole.host);
    expect(atMarina.role, RoomRole.member);
    expect(atPedro.roomId, before.roomId);
    expect(atMarina.roomId, before.roomId);
    expect(atPedro.code, before.code);
    expect(atPedro.masterName, 'Pedro');
    expect(atMarina.masterName, 'Pedro');
    expect(atPedro.host, isNotNull);
    expect(atMarina.member, isNotNull);
    expect(atPedro.listening, same(pedroListening));
    expect(atMarina.listening, same(marinaListening));
    expect(pedroListening.state.naipe, const NaipeKey(Naipe.soprano));
    expect(marinaListening.state.naipe, const NaipeKey(Naipe.tenor));
    expect(
        pedro.container.read(roomRoleNoticeProvider), 'Você agora é o Mestre.');
    expect(marina.container.read(roomRoleNoticeProvider),
        'Pedro agora é o Mestre.');

    await until(
        () => atPedro.host!.current.people
            .any((p) => p.name == 'Marina' && p.status == PersonStatus.ready),
        reason: 'Marina never returned to Pedro as a singer');
    expect(atMarina.member!.current.connection, MemberConnection.synced);
    expect(atPedro.host!.current.state.phase, RoomPhase.playing);
    expect(marina.engine.calls, isNot(contains('pause')));
    expect(pedro.engine.calls, isNot(contains('pause')));
    expect(marina.engine.calls.where((c) => c.startsWith('load:')), isEmpty);
    expect(pedro.engine.calls.where((c) => c.startsWith('load:')), isEmpty);
  });

  test(
      'the new master failing to host the room leaves the old master in '
      'charge and the new one a singer (CTL-39)', () async {
    final (marina, pedro) = await roomWithPedro();
    final before = marina.room!;
    (pedro.container.read(roomDiscoveryProvider) as InMemoryRoomDiscovery)
        .advertiseResult = Result.failure(
      NetworkFailure(code: 'network.advertise-failed'),
    );

    final passed = await marina.rooms.handOver(pedroId);

    expect(passed.when(success: (_) => null, failure: (f) => f.code),
        'room.handover-failed');
    expect(marina.room, same(before));
    expect(marina.room!.role, RoomRole.host);
    expect(marina.room!.host!.start().isSuccess, isTrue,
        reason: 'the controls are back');
    expect(pedro.room!.role, RoomRole.member);
    expect(pedro.room!.member!.current.connection, MemberConnection.synced);
    expect(marina.container.read(roomRoleNoticeProvider), isNull);
    expect(pedro.container.read(roomRoleNoticeProvider), isNull);
  });

  test('only the master can pass the room on', () async {
    final (_, pedro) = await roomWithPedro();

    final passed = await pedro.rooms.handOver(const ParticipantId('marina'));

    expect(passed.when(success: (_) => null, failure: (f) => f.code),
        'room.not-host');
    expect(pedro.room!.role, RoomRole.member);
  });

  test(
      '30 min without activity takes the master and the singer out of the '
      'room with "A sala fechou depois de 30 min sem atividade." (CTL-29)',
      () async {
    final marina = await phone('marina', clocked: true);
    final pedro = await phone('pedro');
    final t0 = DateTime.now().millisecondsSinceEpoch;
    marina.nowMs = t0;
    await marina.host(song: aveVerum);
    await pedro.joinRoom(marina, 'Pedro');
    // The song finished loading: the room is idle, not mid-transfer.
    await until(() => pedro.room!.member!.current.load == MemberLoad.ready);
    await until(() => marina.room!.host!.current.people.isNotEmpty);

    marina.nowMs = t0 + const Duration(minutes: 30).inMilliseconds;

    await until(() => marina.room == null,
        reason: 'the master stayed in the closed room');
    expect(marina.container.read(roomExitNoticeProvider),
        'A sala fechou depois de 30 min sem atividade.');
    await until(
        () =>
            pedro.container.read(roomExitNoticeProvider) ==
            'A sala fechou depois de 30 min sem atividade.',
        reason: 'the singer was not told why');
  });

  group('an "accepted" that comes too late (CTL-39)', () {
    late List<_HoldingTransport> pedroWire;

    /// Marina hosts Ave Verum and Pedro joins on a wire the test can hold.
    Future<(RoomPhone, RoomPhone)> heldRoom({
      Duration? marinaTimeout,
      Duration pedroConfirm = const Duration(seconds: 25),
    }) async {
      pedroWire = [];
      final marina = await RoomPhone.start(bus, 'marina', tmp,
          probeTimeout: const Duration(milliseconds: 200),
          handoverTimeout: marinaTimeout);
      phones.add(marina);
      final pedro = await RoomPhone.start(
        bus,
        'pedro',
        tmp,
        probeTimeout: const Duration(milliseconds: 200),
        handoverConfirmTimeout: pedroConfirm,
        overrides: [
          sessionTransportFactoryProvider.overrideWithValue(() {
            final wire = _HoldingTransport();
            pedroWire.add(wire);
            return wire;
          }),
        ],
      );
      phones.add(pedro);
      await marina.host(song: aveVerum);
      await until(() => marina.room!.host!.current.localReady);
      await pedro.joinRoom(marina, 'Pedro');
      await until(() => pedro.room!.member!.current.load == MemberLoad.ready,
          reason: 'Pedro never loaded the song');
      await until(() =>
          marina.room!.host!.current.people.single.status ==
          PersonStatus.ready);
      return (marina, pedro);
    }

    Future<void> pedroBackWithMarina(
      RoomPhone marina,
      RoomPhone pedro,
      ActiveRoom before,
      RoomListening pedroListening,
    ) async {
      await until(() => pedro.room?.role == RoomRole.member,
          reason: 'Pedro kept hosting his copy of the room');
      expect(pedro.room!.roomId, before.roomId);
      expect(pedro.room!.listening, same(pedroListening));
      await until(
          () => marina.room!.host!.current.people
              .any((p) => p.name == 'Pedro' && p.status == PersonStatus.ready),
          reason: 'Pedro never returned to Marina as a singer');
      expect(pedro.room!.member!.current.connection, MemberConnection.synced);
      expect(marina.room, same(before));
      expect(marina.room!.host!.start().isSuccess, isTrue,
          reason: 'Marina is still the master');
      final discovery =
          pedro.container.read(roomDiscoveryProvider) as InMemoryRoomDiscovery;
      expect(discovery.stops, greaterThanOrEqualTo(1),
          reason: 'Pedro still announces his copy of the room');
      expect(pedro.engine.calls.where((c) => c.startsWith('load:')), isEmpty);
    }

    test(
        'a cancel after the answer: the new master closes its copy and '
        'returns to the old master as a singer, with the same listening',
        () async {
      final (marina, pedro) =
          await heldRoom(marinaTimeout: const Duration(seconds: 1));
      final before = marina.room!;
      final pedroListening = pedro.room!.listening!;
      pedro.engine.clear();
      pedroWire.first.held = Completer<void>();

      final passing = marina.rooms.handOver(pedroId);
      await until(() => pedro.room?.role == RoomRole.host,
          reason: 'Pedro never took the room');
      final passed = await passing;
      pedroWire.first.release();

      expect(passed.when(success: (_) => null, failure: (f) => f.code),
          'room.handover-failed');
      await pedroBackWithMarina(marina, pedro, before, pedroListening);
    });

    test(
        'no confirmation before the deadline: the new master gives the room '
        'back the same way', () async {
      final (marina, pedro) =
          await heldRoom(pedroConfirm: const Duration(milliseconds: 300));
      final before = marina.room!;
      final pedroListening = pedro.room!.listening!;
      pedro.engine.clear();
      pedroWire.first.held = Completer<void>();

      final passing = marina.rooms.handOver(pedroId);
      await until(() => pedro.room?.role == RoomRole.host,
          reason: 'Pedro never took the room');
      await until(() => pedro.room?.role == RoomRole.member,
          reason: 'Pedro kept hosting his copy of the room');
      pedroWire.first.release();
      final passed = await passing.timeout(const Duration(seconds: 15));

      expect(passed.when(success: (_) => null, failure: (f) => f.code),
          'room.handover-failed');
      await pedroBackWithMarina(marina, pedro, before, pedroListening);
    });
  });

  test('the master ending the room sets no idle notice', () async {
    final marina = await phone('marina');
    await marina.host(song: aveVerum);

    await marina.rooms.close();

    expect(marina.room, isNull);
    expect(marina.container.read(roomExitNoticeProvider), isNull);
  });
}
