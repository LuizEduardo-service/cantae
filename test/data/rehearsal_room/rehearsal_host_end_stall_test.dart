import 'dart:async';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/session_transport.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

/// The master's TCP, where writes to [stalled] connections never finish:
/// a phone whose Wi‑Fi froze while the socket stays open, so its send
/// buffer is full.
class _StallingTransport implements SessionTransport {
  final _tcp = TcpSessionTransport();
  final stalled = <ParticipantId>{};
  ParticipantId? lastIncoming;

  @override
  Future<void> listen(int port) => _tcp.listen(port);

  @override
  int get boundPort => _tcp.boundPort;

  @override
  Future<ParticipantId> connect(String host, int port) =>
      _tcp.connect(host, port);

  @override
  Stream<ParticipantId> get incomingConnections =>
      _tcp.incomingConnections.map((id) => lastIncoming = id);

  @override
  Stream<ParticipantId> get closedConnections => _tcp.closedConnections;

  @override
  Stream<Uint8List> receive(ParticipantId id) => _tcp.receive(id);

  @override
  Future<void> send(ParticipantId id, Uint8List bytes) =>
      stalled.contains(id) ? Completer<void>().future : _tcp.send(id, bytes);

  @override
  Future<void> close(ParticipantId id) =>
      stalled.contains(id) ? Future.value() : _tcp.close(id);
}

// Regression (ponytail review, phase 5, "Checked and not findings"):
// "Encerrar" sent `RoomEnded` one person after the other and waited for
// each write. One frozen phone (its socket open, its buffer full) held
// every later person and the end itself for ever: they never heard the
// room ended, and the master's room never closed.
void main() {
  test('a frozen phone does not hold the others nor the end', () async {
    final bus = RoomBus();
    final transport = _StallingTransport();
    final master = RoomSessionController(
      transport: transport,
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    final engine = RecordingAudioEngine();
    await master.createRoom(masterName: 'Marina');
    final host = RehearsalHost(
      controller: master,
      engine: engine,
      sender: ChunkedFileSender(controller: master),
      probeInterval: const Duration(hours: 1),
      handoverTimeout: const Duration(seconds: 1),
    );
    final singers = <String, RoomSessionController>{};
    final received = <String, ReceivedMessages>{};
    final connections = <String, ParticipantId>{};
    final room = await bus.scan().firstWhere((r) => r.available);
    // Bia joins before Ana, so she is told first.
    for (final name in ['bia', 'ana']) {
      final singer = singers[name] = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(name),
      );
      received[name] = ReceivedMessages(singer);
      await singer.discoverRooms().firstWhere((r) => r.available);
      final joining = singer.requestJoin(room.id, master.roomCode!);
      await until(() =>
          master.currentSnapshot?.participants.any((p) =>
              p.id == ParticipantId(name) &&
              p.state == ParticipantState.pendingApproval) ??
          false);
      connections[name] = transport.lastIncoming!;
      await master.approve(ParticipantId(name));
      expect((await joining).isSuccess, isTrue);
      await until(() => host.canReceiveMaster(ParticipantId(name)));
    }
    transport.stalled.add(connections['bia']!);

    final ending = host.end();

    final ended = await received['ana']!.next<RoomEndedMessage>();
    expect(ended.reason, RoomEndReason.master);
    await ending.timeout(const Duration(seconds: 5));
    expect(engine.calls, contains('stop'));

    host.dispose();
    for (final r in received.values) {
      await r.cancel();
    }
    for (final s in singers.values) {
      s.dispose();
    }
    master.dispose();
    await engine.close();
    await bus.close();
  });
}
