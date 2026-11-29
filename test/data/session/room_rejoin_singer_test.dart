import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/session/session_wire_message.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/envelope_authenticator.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';

// Failure modes, singer side of the return to the room (REH-46, REH-47,
// REH-49):
// - after the return the old key still signs or verifies envelopes;
// - the sequence counters are not reset, so the first envelope of the new
//   channel is refused as a replay on either side;
// - a master that never answers leaves rejoin() waiting forever;
// - a room that ended takes the singer back;
// - the room moved to another address and rejoin() keeps knocking on the
//   old one instead of finding it again by its id;
// - leaving on purpose is reported on masterConnectionLost, or still
//   allows a return.

/// Forwards one listening port to [targetPort], so a test can make the
/// room's old address stop answering.
class _Proxy {
  _Proxy._(this._server);

  final ServerSocket _server;
  final _sockets = <Socket>[];

  int get port => _server.port;

  static Future<_Proxy> to(int targetPort) async {
    final proxy = _Proxy._(await ServerSocket.bind('127.0.0.1', 0));
    proxy._server.listen((client) async {
      final upstream = await Socket.connect('127.0.0.1', targetPort);
      proxy._sockets.addAll([client, upstream]);
      client.listen(upstream.add, onDone: upstream.destroy, onError: (_) {});
      upstream.listen(client.add, onDone: client.destroy, onError: (_) {});
    });
    return proxy;
  }

  /// Drops every connection through the proxy; the port still answers.
  void cut() {
    for (final s in _sockets) {
      s.destroy();
    }
    _sockets.clear();
  }

  Future<void> close() async {
    await _server.close();
    cut();
  }
}

void main() {
  late RoomBus masterBus;
  late RoomBus anaBus;
  late TcpSessionTransport masterTransport;
  late RoomSessionController master;
  late RoomSessionController ana;
  late DiscoveredRoom room;
  late _Proxy proxy;
  const anaId = ParticipantId('ana');
  final masterConnections = <ParticipantId>[];

  ParticipantSession? anaAtMaster() => master.currentSnapshot?.participants
      .where((p) => p.id == anaId)
      .firstOrNull;

  String? code(Result<Object?, Failure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  Future<void> until(bool Function() test) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!test()) {
      if (DateTime.now().isAfter(deadline)) fail('condition not reached');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  setUp(() async {
    masterBus = RoomBus();
    anaBus = RoomBus();
    masterConnections.clear();
    masterTransport = TcpSessionTransport();
    master = RoomSessionController(
      transport: masterTransport,
      discovery: InMemoryRoomDiscovery(masterBus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    masterTransport.incomingConnections.listen(masterConnections.add);
    ana = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(anaBus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('ana'),
    );
    await master.createRoom(masterName: 'Marina');
    room = await master.discoverRooms().firstWhere((r) => r.available);
    proxy = await _Proxy.to(room.port);
  });

  tearDown(() async {
    master.dispose();
    ana.dispose();
    await proxy.close();
    await masterBus.close();
    await anaBus.close();
  });

  /// Ana finds the room through [proxy] and gets in.
  Future<void> join() async {
    anaBus.announce(DiscoveredRoom(
      id: room.id,
      host: '127.0.0.1',
      port: proxy.port,
      masterName: 'Marina',
    ));
    final found = await ana.discoverRooms().firstWhere((r) => r.available);
    final joining =
        ana.requestJoin(found.id, master.roomCode!, displayName: 'Ana');
    await until(() => anaAtMaster()?.state == ParticipantState.pendingApproval);
    await master.approve(anaId);
    expect(code(await joining.timeout(const Duration(seconds: 5))), isNull);
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
  }

  Future<void> drop() async {
    final lost = ana.masterConnectionLost.first;
    proxy.cut();
    await lost.timeout(const Duration(seconds: 5));
    await until(() => anaAtMaster()?.state == ParticipantState.away);
  }

  test(
      'after a drop rejoin() brings the singer back with a new key; '
      'envelopes flow both ways and the old key is refused (REH-47)', () async {
    await join();
    final oldKey = ana.debugSessionKey!;
    // Envelopes on the old channel, so both counters are past 0.
    for (var i = 0; i < 3; i++) {
      await ana.sendEnvelope(Uint8List.fromList([i]));
      await master.sendEnvelopeTo(anaId, Uint8List.fromList([i]));
    }
    await drop();

    final result = await ana.rejoin();

    expect(code(result), isNull);
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
    final newKey = ana.debugSessionKey!;
    expect(newKey, isNot(oldKey));
    expect(anaAtMaster()!.sessionKey, newKey);

    final atMaster =
        master.applicationMessages.first.timeout(const Duration(seconds: 5));
    await ana.sendEnvelope(Uint8List.fromList([10]));
    expect((await atMaster).$2, Uint8List.fromList([10]));
    final atAna =
        ana.applicationMessages.first.timeout(const Duration(seconds: 5));
    await master.sendEnvelopeTo(anaId, Uint8List.fromList([20]));
    expect((await atAna).$2, Uint8List.fromList([20]));

    final receivedByMaster = <Uint8List>[];
    final receivedByAna = <Uint8List>[];
    master.applicationMessages.listen((m) => receivedByMaster.add(m.$2));
    ana.applicationMessages.listen((m) => receivedByAna.add(m.$2));
    final auth = EnvelopeAuthenticator();
    final fromAna = auth.sign(anaId, 50, Uint8List.fromList([66]), oldKey);
    await ana.debugSendRaw(EnvelopeMessage(
      requiresMasterRole: false,
      senderId: anaId,
      sequence: 50,
      hmac: fromAna.hmac,
      payload: fromAna.payload,
    ));
    const marinaId = ParticipantId('marina');
    final fromMaster =
        auth.sign(marinaId, 50, Uint8List.fromList([77]), oldKey);
    await masterTransport.send(
      masterConnections.last,
      _frame(EnvelopeMessage(
        requiresMasterRole: false,
        senderId: marinaId,
        sequence: 50,
        hmac: fromMaster.hmac,
        payload: fromMaster.payload,
      )),
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(receivedByMaster, isEmpty, reason: 'old key at the master');
    expect(receivedByAna, isEmpty, reason: 'old key at the singer');
  });

  test('rejoin() with no answer fails with session.rejoin-timeout', () async {
    await join();
    await drop();
    master.dispose(); // still listening, but nobody answers

    final watch = Stopwatch()..start();
    final result = await ana
        .rejoin(timeout: const Duration(milliseconds: 300))
        .timeout(const Duration(seconds: 5));

    expect(code(result), 'session.rejoin-timeout');
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('a room that ended refuses the return', () async {
    await join();
    await drop();
    await master.endRoom();

    final result = await ana.rejoin();

    expect(code(result), 'session.rejoin-refused');
    expect(anaAtMaster()!.state, ParticipantState.disconnected);
  });

  test(
      'when the old address no longer answers the room is found again by '
      'its id', () async {
    await join();
    await proxy.close();
    await until(() => anaAtMaster()?.state == ParticipantState.away);
    anaBus.announce(DiscoveredRoom(
      id: room.id,
      host: '127.0.0.1',
      port: room.port,
      masterName: 'Marina',
    ));

    final result = await ana.rejoin();

    expect(code(result), isNull);
    await until(() => anaAtMaster()?.state == ParticipantState.connected);
  });

  test(
      'leaving on purpose is not a lost room and allows no return '
      '(REH-48)', () async {
    await join();
    await drop();
    expect(code(await ana.rejoin()), isNull);
    var lost = 0;
    ana.masterConnectionLost.listen((_) => lost++);

    await ana.leaveRoom();
    await until(() => anaAtMaster()?.state == ParticipantState.away);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(lost, 0);
    expect(code(await ana.rejoin(timeout: const Duration(seconds: 1))),
        'session.rejoin-refused');
  });
}

Uint8List _frame(SessionWireMessage m) {
  final payload = m.encode();
  final out = Uint8List(4 + payload.length);
  out.buffer.asByteData().setUint32(0, payload.length);
  out.setRange(4, out.length, payload);
  return out;
}
