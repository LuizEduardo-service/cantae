import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, singer side of "Passar mestre" (CTL-35, CTL-40, CTL-42):
// - the return goes to the old master's last address, or to its record
//   still on the Wi‑Fi (same room id, older generation), and is refused;
// - the old master's "lost" event (generation 0) is taken as the room;
// - the person's one-time key differs from the one the old master gave the
//   new master, so every return is refused;
// - a return more than 2 min after the handover gets in;
// - the old master, now a singer on a new controller that never joined,
//   has no room to return to;
// - what the singer seals for the master opens with another key.
void main() {
  late RoomBus bus;
  late DateTime fakeNow;
  late RoomSessionController marina;
  late RoomSessionController ana;
  late RoomSessionController pedro;
  late DiscoveredRoom room;
  const anaId = ParticipantId('ana');
  const pedroDevice = DeviceId('pedro');
  final nonce = Uint8List.fromList(List.generate(16, (i) => 40 + i));

  ParticipantSession? at(RoomSessionController host, ParticipantId id) =>
      host.currentSnapshot?.participants.where((p) => p.id == id).firstOrNull;

  String? code<T>(Result<T, Failure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  setUp(() async {
    fakeNow = DateTime(2026, 11, 30, 19);
    bus = RoomBus();
    marina = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    await marina.createRoom(masterName: 'Marina');
    room = await bus.scan().firstWhere((r) => r.available);
    ana = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('ana'),
    );
    await ana.discoverRooms().firstWhere((r) => r.available);
    final joining =
        ana.requestJoin(room.id, marina.roomCode!, displayName: 'Ana');
    await until(
        () => at(marina, anaId)?.state == ParticipantState.pendingApproval);
    await marina.approve(anaId);
    expect(
        (await joining.timeout(const Duration(seconds: 5))).isSuccess, isTrue);
    await until(() => at(marina, anaId)?.state == ParticipantState.connected);
    pedro = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: pedroDevice,
      now: () => fakeNow,
    );
  });

  tearDown(() async {
    marina.dispose();
    ana.dispose();
    pedro.dispose();
    await bus.close();
  });

  /// Pedro hosts the room at generation 1 with [returning]; the old master
  /// keeps announcing generation 0 and accepting connections.
  Future<void> pedroHosts(List<ReturningPerson> returning) async {
    final created = await pedro.createRoom(
      masterName: 'Pedro',
      id: room.id,
      code: marina.roomCode,
      generation: 1,
      returning: returning,
    );
    expect(created.isSuccess, isTrue);
  }

  test('the derived key equals the one the old master gives the new master',
      () {
    final mine = ana.handoverKey(nonce, pedroDevice);

    expect(mine, isNotNull);
    expect(mine, marina.handoverKeyFor(anaId, nonce, pedroDevice));
    expect(ana.handoverKey(nonce, const DeviceId('bia')), isNot(mine));
  });

  test(
      'with the old and the new master on the Wi‑Fi, the return reaches '
      'only the newer generation', () async {
    final key = marina.handoverKeyFor(anaId, nonce, pedroDevice)!;
    await pedroHosts(
        [ReturningPerson(id: anaId, displayName: 'Ana', key: key)]);

    ana.expectHandover(
        generation: 1, key: ana.handoverKey(nonce, pedroDevice)!);
    final result = await ana.rejoin();

    expect(code(result), isNull);
    await until(() => at(pedro, anaId)?.state == ParticipantState.connected);
    expect(at(marina, anaId)?.state, ParticipantState.away,
        reason: 'no return was tried on the old master');
  });

  test('the old master leaving the Wi‑Fi first does not confuse the return',
      () async {
    final key = marina.handoverKeyFor(anaId, nonce, pedroDevice)!;
    ana.expectHandover(
        generation: 1, key: ana.handoverKey(nonce, pedroDevice)!);
    await marina.endRoom();

    final returning = ana.rejoin();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await pedroHosts(
        [ReturningPerson(id: anaId, displayName: 'Ana', key: key)]);

    expect(code(await returning), isNull);
    await until(() => at(pedro, anaId)?.state == ParticipantState.connected);
  });

  test('only an older generation on the Wi‑Fi: the return times out', () async {
    ana.expectHandover(
        generation: 1, key: ana.handoverKey(nonce, pedroDevice)!);

    final result = await ana.rejoin(timeout: const Duration(milliseconds: 500));

    expect(code(result),
        anyOf('session.rejoin-timeout', 'session.connect-failed'));
    expect(at(marina, anaId)?.state, isNot(ParticipantState.approved),
        reason: 'no return was tried on the old master');
  });

  test('a return more than 2 min after the handover is refused', () async {
    final key = marina.handoverKeyFor(anaId, nonce, pedroDevice)!;
    await pedroHosts(
        [ReturningPerson(id: anaId, displayName: 'Ana', key: key)]);
    ana.expectHandover(
        generation: 1, key: ana.handoverKey(nonce, pedroDevice)!);
    fakeNow = fakeNow.add(const Duration(minutes: 2, milliseconds: 1));

    final result = await ana.rejoin();

    expect(code(result), 'session.rejoin-refused');
    expect(at(pedro, anaId)?.state, isNot(ParticipantState.connected));
  });

  test('the old master turned singer returns on a controller that never joined',
      () async {
    final marinaKey = Uint8List.fromList(List.generate(32, (i) => 3 * i));
    await pedroHosts([
      ReturningPerson(
          id: const ParticipantId('marina'),
          displayName: 'Marina',
          key: marinaKey),
    ]);
    final marinaSinger = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    addTearDown(marinaSinger.dispose);

    marinaSinger.expectHandover(generation: 1, key: marinaKey, roomId: room.id);
    final result = await marinaSinger.rejoin();

    expect(code(result), isNull);
    await until(() =>
        at(pedro, const ParticipantId('marina'))?.state ==
        ParticipantState.connected);
  });

  test('what the singer seals opens only on the master of the same session',
      () async {
    final bytes = Uint8List.fromList(utf8.encode('aceito'));
    final sealed = (await ana.sealForMaster(bytes))
        .when(success: (s) => s, failure: (f) => fail(f.code));

    expect(
        (await marina.openFrom(anaId, sealed))
            .when(success: (b) => b, failure: (_) => null),
        bytes);

    final fromMaster = (await marina.sealFor(anaId, bytes))
        .when(success: (s) => s, failure: (f) => fail(f.code));
    expect(
        (await ana.openFromMaster(fromMaster))
            .when(success: (b) => b, failure: (_) => null),
        bytes);
    final tampered = Uint8List.fromList(fromMaster)..[20] ^= 1;
    expect(code(await ana.openFromMaster(tampered)),
        'session.handover-sealed-invalid');
  });

  test('outside a room there is no handover key and nothing to open', () async {
    final outside = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('caio'),
    );
    addTearDown(outside.dispose);

    expect(outside.handoverKey(nonce, pedroDevice), isNull);
    expect(code(await outside.openFromMaster(Uint8List(40))),
        'session.participant-not-found');
    outside.expectHandover(generation: 1, key: Uint8List(32));
    expect(code(await outside.rejoin()), 'session.rejoin-refused');
  });
}
