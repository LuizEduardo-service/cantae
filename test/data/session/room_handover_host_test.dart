import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/data/session/frame_codec.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/session/session_wire_message.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, host side of "Passar mestre" (CTL-34, CTL-41, CTL-42):
// - the new master announces another id, code or generation, so the people
//   cannot find the room or the code typed on the old screen stops working;
// - the old master stopping its announcement also hides the new master's
//   record of the same id (same service name on the Wi‑Fi);
// - changing the song in the announcement drops the generation;
// - a seeded person has to wait for a new approval, or someone who proves
//   another key (the old session key, a guess) gets in, or gets in after 2 min;
// - a pending request stays pending on the old master, or is refused with a
//   generic code so the person does not know why;
// - the sealed key list opens with the key of another person, or a person's
//   one-time key differs from what the person derives.

/// A bare TCP client that speaks the wire format by hand.
class _RawClient {
  _RawClient._(this.transport, this.connection);

  final TcpSessionTransport transport;
  final ParticipantId connection;
  final _seen = <SessionWireMessage>[];
  final closed = Completer<void>();
  final _reassembler = FrameReassembler();

  static Future<_RawClient> connect(int port) async {
    final transport = TcpSessionTransport();
    final connection = await transport.connect('127.0.0.1', port);
    final client = _RawClient._(transport, connection);
    transport.receive(connection).listen((chunk) {
      for (final frame in client._reassembler.addChunk(chunk)) {
        client._seen.add(SessionWireMessage.decode(frame));
      }
    });
    transport.closedConnections.listen((id) {
      if (id == connection && !client.closed.isCompleted) {
        client.closed.complete();
      }
    });
    return client;
  }

  Future<T> next<T extends SessionWireMessage>() async {
    await until(() => _seen.whereType<T>().isNotEmpty, reason: 'no $T');
    return _seen.whereType<T>().first;
  }

  Future<void> send(SessionWireMessage message) =>
      transport.send(connection, encodeFrame(message.encode()));
}

void main() {
  late RoomBus bus;
  late DateTime fakeNow;
  late RoomSessionController marina;
  late RoomSessionController ana;
  late RoomSessionController bia;
  late RoomSessionController pedro;
  late InMemoryRoomDiscovery pedroDiscovery;
  late DiscoveredRoom room;
  final pedroSnapshots = <RoomSessionSnapshot>[];
  const anaId = ParticipantId('ana');
  const biaId = ParticipantId('bia');
  final anaHandoverKey = Uint8List.fromList(List.generate(32, (i) => 7 * i));

  RoomSessionController singer(String id) => RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(id),
      );

  ParticipantSession? at(RoomSessionController host, ParticipantId id) =>
      host.currentSnapshot?.participants.where((p) => p.id == id).firstOrNull;

  Future<void> join(RoomSessionController who, String id, String name) async {
    await who.discoverRooms().firstWhere((r) => r.available);
    final joining =
        who.requestJoin(room.id, marina.roomCode!, displayName: name);
    await until(() =>
        at(marina, ParticipantId(id))?.state ==
        ParticipantState.pendingApproval);
    await marina.approve(ParticipantId(id));
    expect(
        (await joining.timeout(const Duration(seconds: 5))).isSuccess, isTrue);
    await until(() =>
        at(marina, ParticipantId(id))?.state == ParticipantState.connected);
  }

  Future<RoomId> pedroHosts({int generation = 1}) async {
    final created = await pedro.createRoom(
      masterName: 'Pedro',
      songName: 'Ave Verum Corpus',
      id: room.id,
      code: marina.roomCode,
      generation: generation,
      returning: [
        ReturningPerson(id: anaId, displayName: 'Ana', key: anaHandoverKey),
      ],
    );
    return created.when(success: (id) => id, failure: (f) => fail(f.code));
  }

  setUp(() async {
    fakeNow = DateTime(2026, 11, 30, 19);
    bus = RoomBus();
    pedroSnapshots.clear();
    marina = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
      now: () => fakeNow,
    );
    await marina.createRoom(masterName: 'Marina');
    room = await bus.scan().firstWhere((r) => r.available);
    ana = singer('ana');
    bia = singer('bia');
    await join(ana, 'ana', 'Ana');
    await join(bia, 'bia', 'Bia');
    pedroDiscovery = InMemoryRoomDiscovery(bus);
    pedro = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: pedroDiscovery,
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('pedro'),
      now: () => fakeNow,
      tickInterval: const Duration(milliseconds: 20),
    );
    pedro.snapshots.listen(pedroSnapshots.add);
  });

  tearDown(() async {
    marina.dispose();
    ana.dispose();
    bia.dispose();
    pedro.dispose();
    await bus.close();
  });

  group('the handed-over room', () {
    test('is announced with the same id and code and the next generation',
        () async {
      final id = await pedroHosts();

      expect(id, room.id);
      expect(pedro.roomCode, marina.roomCode);
      expect(pedro.roomGeneration, 1);
      final announced = pedroDiscovery.announcements.single;
      expect(announced.masterName, 'Pedro');
      expect(announced.generation, 1);
      final record = await bus
          .scan()
          .firstWhere((r) => r.available && r.generation == 1)
          .timeout(const Duration(seconds: 5));
      expect(record.id, room.id);
      expect(record.masterName, 'Pedro');
    });

    test('stays on the Wi‑Fi after the old master stops announcing', () async {
      await pedroHosts();
      final events = <DiscoveredRoom>[];
      final watching = bus.scan().listen(events.add);
      addTearDown(watching.cancel);
      await until(() => events.length == 2, reason: 'both records listed');

      await marina.endRoom();

      await until(() => events.any((r) => !r.available));
      expect(events.firstWhere((r) => !r.available).generation, 0,
          reason: 'only the old master record (generation 0) left');
      final seen = await InMemoryRoomDiscovery(bus)
          .discover()
          .where((r) => r.available)
          .first
          .timeout(const Duration(seconds: 5));
      expect(seen.id, room.id);
      expect(seen.generation, 1);
      expect(seen.masterName, 'Pedro');
    });

    // Regression (ponytail review, phase 4): someone on "Entrar em sala"
    // during the handover saw the room vanish when the old master stopped
    // announcing, although the new master still announced the same room.
    test('stays listed for someone looking for rooms when the old master stops',
        () async {
      final caio = singer('caio');
      addTearDown(caio.dispose);
      final seen = <DiscoveredRoom>[];
      final looking = caio.discoverRooms().listen(seen.add);
      addTearDown(looking.cancel);
      await until(() => seen.any((r) => r.available));
      await pedroHosts();
      await until(() => seen.any((r) => r.generation == 1));

      await marina.endRoom();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(seen.where((r) => !r.available), isEmpty);
      unawaited(
          caio.requestJoin(room.id, pedro.roomCode!, displayName: 'Caio'));
      await until(() =>
          at(pedro, const ParticipantId('caio'))?.state ==
          ParticipantState.pendingApproval);
    });

    test('keeps its generation when the song changes', () async {
      await pedroHosts();

      await pedro.updateAnnouncement(songName: 'Ubi Caritas');

      final announced = pedroDiscovery.announcements.last;
      expect(announced.songName, 'Ubi Caritas');
      expect(announced.generation, 1);
      expect(announced.masterName, 'Pedro');
    });

    test('starts with the returning person away, holding a slot', () async {
      await pedroHosts();

      final seeded = at(pedro, anaId)!;
      expect(seeded.state, ParticipantState.away);
      expect(seeded.displayName, 'Ana');
      expect(seeded.previousSessionKey, anaHandoverKey);
    });
  });

  group('a returning person', () {
    Future<_RawClient> returnToPedro() async {
      await pedroHosts();
      final record = await bus
          .scan()
          .firstWhere((r) => r.available && r.generation == 1)
          .timeout(const Duration(seconds: 5));
      final client = await _RawClient.connect(record.port);
      await client.send(const RejoinRequestMessage(deviceId: 'ana'));
      return client;
    }

    test('proving the one-time key gets in without a new approval', () async {
      final client = await returnToPedro();
      final challenge = await client.next<RejoinChallengeMessage>();
      await client.send(RejoinProofMessage(
          hmac: rejoinProof(anaHandoverKey, challenge.nonce, 'ana')));
      final init = await client.next<HandshakeInitMessage>();
      final handshake = HandshakeService();
      final pair = await handshake.generateEphemeralKeyPair();
      await client
          .send(HandshakeResponseMessage(publicKey: pair.publicKeyBytes));
      await until(() => at(pedro, anaId)?.state == ParticipantState.connected);

      expect(init.publicKey, isNotEmpty);
      expect(
          pedroSnapshots.any((s) => s.participants.any((p) =>
              p.id == anaId && p.state == ParticipantState.pendingApproval)),
          isFalse,
          reason: 'no new approval');
    });

    test('proving her old session key with the old master is refused',
        () async {
      final oldKey = ana.debugSessionKey!;
      final client = await returnToPedro();
      final challenge = await client.next<RejoinChallengeMessage>();
      await client.send(RejoinProofMessage(
          hmac: rejoinProof(oldKey, challenge.nonce, 'ana')));

      final refusal = await client.next<JoinRejectedMessage>();
      expect(refusal.reasonCode, 'session.rejoin-refused');
      await client.closed.future.timeout(const Duration(seconds: 5));
      expect(at(pedro, anaId)!.state, ParticipantState.away);
      expect(client._seen.whereType<HandshakeInitMessage>(), isEmpty);
    });

    test('someone who was not in the room is refused', () async {
      await pedroHosts();
      final record = await bus
          .scan()
          .firstWhere((r) => r.available && r.generation == 1)
          .timeout(const Duration(seconds: 5));
      final client = await _RawClient.connect(record.port);

      await client.send(const RejoinRequestMessage(deviceId: 'caio'));

      final refusal = await client.next<JoinRejectedMessage>();
      expect(refusal.reasonCode, 'session.rejoin-refused');
      expect(client._seen.whereType<RejoinChallengeMessage>(), isEmpty);
    });

    test('returning after 2 min is refused', () async {
      await pedroHosts();
      fakeNow = fakeNow.add(const Duration(minutes: 2, milliseconds: 1));
      final record = await bus
          .scan()
          .firstWhere((r) => r.available && r.generation == 1)
          .timeout(const Duration(seconds: 5));
      final client = await _RawClient.connect(record.port);

      await client.send(const RejoinRequestMessage(deviceId: 'ana'));

      final refusal = await client.next<JoinRejectedMessage>();
      expect(refusal.reasonCode, 'session.rejoin-refused');
      await until(
          () => at(pedro, anaId)?.state == ParticipantState.disconnected);
    });
  });

  test('a pending request is refused with session.master-changed (CTL-41)',
      () async {
    final caio = singer('caio');
    addTearDown(caio.dispose);
    await caio.discoverRooms().firstWhere((r) => r.available);
    final joining =
        caio.requestJoin(room.id, marina.roomCode!, displayName: 'Caio');
    const caioId = ParticipantId('caio');
    await until(
        () => at(marina, caioId)?.state == ParticipantState.pendingApproval);

    marina.refusePending('session.master-changed');

    final result = await joining.timeout(const Duration(seconds: 5));
    expect(result.when(success: (_) => null, failure: (f) => f.code),
        'session.master-changed');
    expect(at(marina, caioId)!.state, ParticipantState.rejected);
    expect(at(marina, anaId)!.state, ParticipantState.connected,
        reason: 'people already in stay in');
  });

  group('handover secrets', () {
    final bytes = Uint8List.fromList(utf8.encode('pessoas da sala'));
    final nonce = Uint8List.fromList(List.generate(16, (i) => i));

    String? code<T>(Result<T, Failure> r) =>
        r.when(success: (_) => null, failure: (f) => f.code);

    test('what the master seals for Ana opens only with her key', () async {
      final sealed = (await marina.sealFor(anaId, bytes))
          .when(success: (s) => s, failure: (f) => fail(f.code));

      final opened = await HandoverSecrets.open(ana.debugSessionKey!, sealed);
      expect(opened.when(success: (b) => b, failure: (_) => null), bytes);
      expect(code(await HandoverSecrets.open(bia.debugSessionKey!, sealed)),
          'session.handover-sealed-invalid');
    });

    test('the master opens only what Ana sealed under her key', () async {
      final sealed = await HandoverSecrets.seal(ana.debugSessionKey!, bytes);

      final opened = await marina.openFrom(anaId, sealed);
      expect(opened.when(success: (b) => b, failure: (_) => null), bytes);
      expect(code(await marina.openFrom(biaId, sealed)),
          'session.handover-sealed-invalid');
    });

    test('sealing for someone not connected fails', () async {
      expect(code(await marina.sealFor(const ParticipantId('caio'), bytes)),
          'session.participant-not-found');
      expect(code(await marina.openFrom(const ParticipantId('caio'), bytes)),
          'session.participant-not-found');
    });

    test('the one-time key equals what the person derives', () {
      final key = marina.handoverKeyFor(anaId, nonce, const DeviceId('pedro'));

      expect(
          key, HandoverSecrets.personKey(ana.debugSessionKey!, nonce, 'pedro'));
      expect(marina.handoverKeyFor(biaId, nonce, const DeviceId('pedro')),
          isNot(key));
      expect(
          marina.handoverKeyFor(
              const ParticipantId('caio'), nonce, const DeviceId('pedro')),
          isNull);
    });
  });
}
