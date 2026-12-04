import 'dart:typed_data';

import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';

// Failure modes, the room role on the wire (VIS-03, VIS-11, VIS-12,
// VIS-51, VIS-53):
// - the role chosen on the joining device never reaches the master, so a
//   Visitante request shows as Cantor;
// - "Aprovar como visitante" admits a Cantor;
// - a return within 2 min comes back as Cantor;
// - a person seeded by the new master after a handover comes back as
//   Cantor.
void main() {
  late RoomBus bus;
  late RoomSessionController master;
  late RoomSessionController ana;
  late TcpSessionTransport anaTransport;
  late DiscoveredRoom room;
  const anaId = ParticipantId('ana');

  ParticipantSession? anaAtMaster() => master.currentSnapshot?.participants
      .where((p) => p.id == anaId)
      .firstOrNull;

  Future<void> until(bool Function() test) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!test()) {
      if (DateTime.now().isAfter(deadline)) fail('condition not reached');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  RoomSessionController controller(String id, TcpSessionTransport t) =>
      RoomSessionController(
        transport: t,
        discovery: InMemoryRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(id),
        tickInterval: const Duration(milliseconds: 20),
      );

  Future<void> openRoom({List<ReturningPerson> returning = const []}) async {
    await master.createRoom(masterName: 'Marina', returning: returning);
    room = await ana
        .discoverRooms()
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
  }

  setUp(() {
    bus = RoomBus();
    master = controller('marina', TcpSessionTransport());
    anaTransport = TcpSessionTransport();
    ana = controller('ana', anaTransport);
  });

  tearDown(() async {
    master.dispose();
    ana.dispose();
    await bus.close();
  });

  Future<Future<void>> ask(MemberRole role) async {
    final join = ana.requestJoin(room.id, master.roomCode!,
        displayName: 'Ana', memberRole: role);
    await until(() => anaAtMaster()?.state == ParticipantState.pendingApproval);
    return join;
  }

  test('a Visitante request shows as Visitante on the master (VIS-03)',
      () async {
    await openRoom();

    final join = await ask(MemberRole.visitor);

    expect(anaAtMaster()!.memberRole, MemberRole.visitor);
    await master.approve(anaId);
    await join.timeout(const Duration(seconds: 5));
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
    expect(anaAtMaster()!.memberRole, MemberRole.visitor);
  });

  test('a Cantor request shows as Cantor and is approved as Cantor', () async {
    await openRoom();

    final join = await ask(MemberRole.singer);
    expect(anaAtMaster()!.memberRole, MemberRole.singer);
    await master.approve(anaId);
    await join.timeout(const Duration(seconds: 5));

    await until(() => anaAtMaster()?.state == ParticipantState.connected);
    expect(anaAtMaster()!.memberRole, MemberRole.singer);
  });

  test('approve as Visitante admits a Cantor request as Visitante (VIS-11)',
      () async {
    await openRoom();
    final join = await ask(MemberRole.singer);

    await master.approve(anaId, asVisitor: true);
    await join.timeout(const Duration(seconds: 5));

    await until(() => anaAtMaster()?.state == ParticipantState.connected);
    expect(anaAtMaster()!.memberRole, MemberRole.visitor);
  });

  test('a return within 2 min keeps the approved role (VIS-53)', () async {
    await openRoom();
    final join = await ask(MemberRole.singer);
    await master.approve(anaId, asVisitor: true);
    await join.timeout(const Duration(seconds: 5));
    await until(() => anaAtMaster()?.state == ParticipantState.connected);

    await anaTransport.destroy(ana.debugMasterConnection!);
    await until(() => anaAtMaster()?.state == ParticipantState.away);
    final back = await ana.rejoin();

    expect(back.isSuccess, isTrue);
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
    expect(anaAtMaster()!.memberRole, MemberRole.visitor);
  });

  test('a person seeded after a handover keeps its role (VIS-51)', () async {
    await openRoom(returning: [
      ReturningPerson(
        id: anaId,
        displayName: 'Ana',
        key: Uint8List(32),
        memberRole: MemberRole.visitor,
      ),
      ReturningPerson(
        id: const ParticipantId('bia'),
        displayName: 'Bia',
        key: Uint8List(32),
      ),
    ]);

    expect(anaAtMaster()!.state, ParticipantState.away);
    expect(anaAtMaster()!.memberRole, MemberRole.visitor);
    expect(
        master.currentSnapshot!.participants
            .firstWhere((p) => p.id == const ParticipantId('bia'))
            .memberRole,
        MemberRole.singer);
  });
}
