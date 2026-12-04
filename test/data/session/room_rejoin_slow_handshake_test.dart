import 'dart:typed_data';

import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

/// The master's handshake keys take [delay] to make: a loaded phone.
class _SlowHandshake extends HandshakeService {
  _SlowHandshake(this.delay);

  final Duration delay;

  @override
  Future<EphemeralKeyPair> generateEphemeralKeyPair() async {
    await Future<void>.delayed(delay);
    return super.generateEphemeralKeyPair();
  }
}

// Regression (bug round #8, flaky rehearsal_member_adopt_test "no
// ReadyMessage #1"): the master accepted the return proof (the person is
// `approved`, the previous key cleared) and then the singer's attempt timed
// out before the handshake ended and closed the socket. The master made
// the person `disconnected`, so every later attempt was refused: 2 min of
// refusals after a handover, `rejoinFailed` at once on a normal return.
// Once the proof is out, the attempt now waits for the handshake up to a
// second, longer limit (the master's own handshake TTL). AD-017 unchanged.
void main() {
  test(
      'a handshake slower than the attempt timeout, after the proof, still '
      'brings the person back', () async {
    final bus = RoomBus();
    const roomId = RoomId('room-1');
    const marinaId = ParticipantId('marina');
    final key = Uint8List.fromList(List.generate(32, (i) => 7 * i));
    final pedro = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: _SlowHandshake(const Duration(milliseconds: 400)),
      selfDeviceId: const DeviceId('pedro'),
    );
    final marina = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
    );
    addTearDown(() async {
      pedro.dispose();
      marina.dispose();
      await bus.close();
    });
    final created = await pedro.createRoom(
      masterName: 'Pedro',
      id: roomId,
      code: '4827',
      generation: 1,
      returning: [
        ReturningPerson(id: marinaId, displayName: 'Marina', key: key),
      ],
    );
    expect(created.isSuccess, isTrue);

    marina.expectHandover(generation: 1, key: key, roomId: roomId);
    final result =
        await marina.rejoin(timeout: const Duration(milliseconds: 200));

    expect(result.when<String?>(success: (_) => null, failure: (f) => f.code),
        isNull);
    await until(() =>
        pedro.currentSnapshot?.participants.any(
            (p) => p.id == marinaId && p.state == ParticipantState.connected) ??
        false);
  });
}
