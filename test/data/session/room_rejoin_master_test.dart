import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/data/session/frame_codec.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/session/session_wire_message.dart';
import 'package:cantae/domain/session/envelope_authenticator.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';

// Failure modes, master side of the return to the room (REH-47, REH-48,
// REH-51, REH-57):
// - a dropped singer is freed at once instead of kept away for 2 min;
// - the right proof sends the device back through "pendente" (asks for a
//   new approval);
// - a wrong proof is accepted, or leaves the connection open;
// - a return 2 min after the drop is accepted;
// - the returning channel is not usable (no new handshake, or its
//   sequence 0 refused as a replay);
// - removeParticipant leaves the person listed or the connection open.

/// A bare TCP client that speaks the wire format by hand.
class _RawClient {
  _RawClient._(this.transport, this.connection);

  final TcpSessionTransport transport;
  final ParticipantId connection;
  final _frames = StreamController<SessionWireMessage>.broadcast();
  final _seen = <SessionWireMessage>[];
  final closed = Completer<void>();
  final _reassembler = FrameReassembler();

  static Future<_RawClient> connect(int port) async {
    final transport = TcpSessionTransport();
    final connection = await transport.connect('127.0.0.1', port);
    final client = _RawClient._(transport, connection);
    transport.receive(connection).listen((chunk) {
      for (final frame in client._reassembler.addChunk(chunk)) {
        final m = SessionWireMessage.decode(frame);
        client._seen.add(m);
        client._frames.add(m);
      }
    });
    transport.closedConnections.listen((id) {
      if (id == connection && !client.closed.isCompleted) {
        client.closed.complete();
      }
    });
    return client;
  }

  Future<T> next<T extends SessionWireMessage>() {
    final already = _seen.whereType<T>();
    if (already.isNotEmpty) return Future.value(already.first);
    return _frames.stream
        .firstWhere((m) => m is T)
        .then((m) => m as T)
        .timeout(const Duration(seconds: 5));
  }

  Future<void> send(SessionWireMessage message) =>
      transport.send(connection, encodeFrame(message.encode()));
}

void main() {
  late RoomBus bus;
  late DateTime fakeNow;
  late RoomSessionController master;
  late RoomSessionController ana;
  late TcpSessionTransport anaTransport;
  late DiscoveredRoom room;
  final snapshots = <RoomSessionSnapshot>[];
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

  setUp(() async {
    fakeNow = DateTime(2026, 11, 28, 19);
    bus = RoomBus();
    snapshots.clear();
    master = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
      now: () => fakeNow,
      tickInterval: const Duration(milliseconds: 20),
    );
    anaTransport = TcpSessionTransport();
    ana = RoomSessionController(
      transport: anaTransport,
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('ana'),
    );
    master.snapshots.listen(snapshots.add);
    await master.createRoom(masterName: 'Marina');
    room = await ana
        .discoverRooms()
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
    final join = ana.requestJoin(room.id, master.roomCode!, displayName: 'Ana');
    await until(() => anaAtMaster()?.state == ParticipantState.pendingApproval);
    await master.approve(anaId);
    expect((await join.timeout(const Duration(seconds: 5))).isSuccess, isTrue);
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
  });

  tearDown(() async {
    master.dispose();
    ana.dispose();
    await bus.close();
  });

  /// Drops Ana's connection without notice and returns her session key.
  Future<Uint8List> dropAna() async {
    final key = ana.debugSessionKey!;
    await anaTransport.destroy(ana.debugMasterConnection!);
    await until(() => anaAtMaster()?.state == ParticipantState.away);
    return key;
  }

  Uint8List proofFor(Uint8List key, Uint8List nonce, String deviceId) =>
      Uint8List.fromList(Hmac(sha256, key)
          .convert([...nonce, ...utf8.encode(deviceId)]).bytes);

  test('a dropped singer is away, keeping the slot (REH-51)', () async {
    await dropAna();

    expect(anaAtMaster()!.state, ParticipantState.away);
  });

  test(
      'the right proof brings the singer back connected without a new '
      'approval, on a new key (REH-47)', () async {
    final oldKey = await dropAna();
    final client = await _RawClient.connect(room.port);
    snapshots.clear();

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));
    final challenge = await client.next<RejoinChallengeMessage>();
    expect(challenge.nonce.length, 32);
    await client.send(
        RejoinProofMessage(hmac: proofFor(oldKey, challenge.nonce, 'ana')));
    final init = await client.next<HandshakeInitMessage>();
    final handshake = HandshakeService();
    final pair = await handshake.generateEphemeralKeyPair();
    final newKey = (await handshake.deriveSessionKey(pair, init.publicKey))
        .when(success: (k) => k, failure: (_) => fail('handshake failed'));
    await client.send(HandshakeResponseMessage(publicKey: pair.publicKeyBytes));
    await until(() => anaAtMaster()?.state == ParticipantState.connected);

    expect(
        snapshots.any((s) => s.participants.any((p) =>
            p.id == anaId && p.state == ParticipantState.pendingApproval)),
        isFalse,
        reason: 'no new approval');
    expect(newKey, isNot(oldKey));

    final received =
        master.applicationMessages.first.timeout(const Duration(seconds: 5));
    final envelope = EnvelopeAuthenticator()
        .sign(anaId, 0, Uint8List.fromList([1, 2]), newKey);
    await client.send(EnvelopeMessage(
      requiresMasterRole: false,
      senderId: anaId,
      sequence: 0,
      hmac: envelope.hmac,
      payload: envelope.payload,
    ));
    final (sender, payload) = await received;
    expect(sender, anaId);
    expect(payload, Uint8List.fromList([1, 2]));
  });

  // Regression (ponytail review, phase 3): after a Wi‑Fi drop the master's
  // socket often stays open, so it still sees Ana connected. Her return,
  // proving the current key, must not be refused, and the stale socket must
  // close without moving her to away.
  test(
      'a return while the master still sees the singer connected replaces '
      'the stale connection (REH-47)', () async {
    final currentKey = ana.debugSessionKey!;
    final staleClosed = anaTransport.closedConnections.first
        .timeout(const Duration(seconds: 5));
    final client = await _RawClient.connect(room.port);
    snapshots.clear();

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));
    final challenge = await client.next<RejoinChallengeMessage>();
    await client.send(
        RejoinProofMessage(hmac: proofFor(currentKey, challenge.nonce, 'ana')));
    final init = await client.next<HandshakeInitMessage>();
    final handshake = HandshakeService();
    final pair = await handshake.generateEphemeralKeyPair();
    final newKey = (await handshake.deriveSessionKey(pair, init.publicKey))
        .when(success: (k) => k, failure: (_) => fail('handshake failed'));
    await client.send(HandshakeResponseMessage(publicKey: pair.publicKeyBytes));
    await until(() =>
        anaAtMaster()?.state == ParticipantState.connected &&
        snapshots.isNotEmpty);
    await staleClosed;
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(anaAtMaster()!.state, ParticipantState.connected,
        reason: 'closing the stale socket must not make her away');
    expect(
        snapshots.any((s) => s.participants.any((p) =>
            p.id == anaId && p.state == ParticipantState.pendingApproval)),
        isFalse,
        reason: 'no new approval');

    final received =
        master.applicationMessages.first.timeout(const Duration(seconds: 5));
    final envelope =
        EnvelopeAuthenticator().sign(anaId, 0, Uint8List.fromList([3]), newKey);
    await client.send(EnvelopeMessage(
      requiresMasterRole: false,
      senderId: anaId,
      sequence: 0,
      hmac: envelope.hmac,
      payload: envelope.payload,
    ));
    expect((await received).$2, Uint8List.fromList([3]));
  });

  test('a wrong proof while still connected keeps the singer connected',
      () async {
    final client = await _RawClient.connect(room.port);

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));
    final challenge = await client.next<RejoinChallengeMessage>();
    await client.send(RejoinProofMessage(
        hmac: proofFor(Uint8List(32), challenge.nonce, 'ana')));

    final refusal = await client.next<JoinRejectedMessage>();
    expect(refusal.reasonCode, 'session.rejoin-refused');
    expect(anaAtMaster()!.state, ParticipantState.connected);
  });

  test('a wrong proof is refused and the connection closed (REH-48)', () async {
    await dropAna();
    final client = await _RawClient.connect(room.port);

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));
    final challenge = await client.next<RejoinChallengeMessage>();
    final wrongKey = Uint8List(32);
    await client.send(
        RejoinProofMessage(hmac: proofFor(wrongKey, challenge.nonce, 'ana')));

    final refusal = await client.next<JoinRejectedMessage>();
    expect(refusal.reasonCode, 'session.rejoin-refused');
    await client.closed.future.timeout(const Duration(seconds: 5));
    expect(anaAtMaster()!.state, ParticipantState.away);
    expect(client._seen.whereType<HandshakeInitMessage>(), isEmpty);
  });

  test('a return more than 2 min after the drop is refused (REH-48)', () async {
    await dropAna();
    fakeNow = fakeNow.add(const Duration(minutes: 2, milliseconds: 1));
    final client = await _RawClient.connect(room.port);

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));

    final refusal = await client.next<JoinRejectedMessage>();
    expect(refusal.reasonCode, 'session.rejoin-refused');
    await client.closed.future.timeout(const Duration(seconds: 5));
    expect(client._seen.whereType<RejoinChallengeMessage>(), isEmpty);
  });

  test('a challenge answered after 2 min is refused (REH-48)', () async {
    final oldKey = await dropAna();
    final client = await _RawClient.connect(room.port);
    await client.send(const RejoinRequestMessage(deviceId: 'ana'));
    final challenge = await client.next<RejoinChallengeMessage>();

    fakeNow = fakeNow.add(const Duration(minutes: 2, milliseconds: 1));
    await client.send(
        RejoinProofMessage(hmac: proofFor(oldKey, challenge.nonce, 'ana')));

    final refusal = await client.next<JoinRejectedMessage>();
    expect(refusal.reasonCode, 'session.rejoin-refused');
    await client.closed.future.timeout(const Duration(seconds: 5));
    expect(anaAtMaster()!.state, isNot(ParticipantState.connected));
  });

  test(
      'removeParticipant takes a connected singer out and closes the '
      'connection (REH-57)', () async {
    final closed = anaTransport.closedConnections.first
        .timeout(const Duration(seconds: 5));

    final result = master.removeParticipant(anaId);

    expect(result.isSuccess, isTrue);
    expect(anaAtMaster()!.state, ParticipantState.disconnected);
    expect(anaAtMaster()!.sessionKey, isNull);
    await closed;
  });

  test('removeParticipant of an away singer forbids the return', () async {
    await dropAna();
    master.removeParticipant(anaId);
    expect(anaAtMaster()!.state, ParticipantState.disconnected);
    final client = await _RawClient.connect(room.port);

    await client.send(const RejoinRequestMessage(deviceId: 'ana'));

    final refusal = await client.next<JoinRejectedMessage>();
    expect(refusal.reasonCode, 'session.rejoin-refused');
  });
}
