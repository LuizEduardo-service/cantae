import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';

void main() {
  group('TcpSessionTransport', () {
    test('connect/send/receive round-trip over real loopback TCP', () async {
      final master = TcpSessionTransport();
      final visitor = TcpSessionTransport();
      await master.listen(0);

      final incoming = master.incomingConnections.first;
      final visitorConnId = await visitor.connect(
        '127.0.0.1',
        master.boundPort,
      );
      final masterConnId = await incoming;

      await visitor.send(
        visitorConnId,
        Uint8List.fromList('hello-master'.codeUnits),
      );
      final masterReceived = await master.receive(masterConnId).first;
      expect(
        String.fromCharCodes(masterReceived),
        equals('hello-master'),
      );

      await master.send(
        masterConnId,
        Uint8List.fromList('hello-visitor'.codeUnits),
      );
      final visitorReceived = await visitor.receive(visitorConnId).first;
      expect(
        String.fromCharCodes(visitorReceived),
        equals('hello-visitor'),
      );

      await master.close(masterConnId);
      await visitor.close(visitorConnId);
    });

    test(
        'a clean close() on one side is detected as closedConnections on the peer side',
        () async {
      final master = TcpSessionTransport();
      final visitor = TcpSessionTransport();
      await master.listen(0);

      final incoming = master.incomingConnections.first;
      final visitorConnId = await visitor.connect(
        '127.0.0.1',
        master.boundPort,
      );
      final masterConnId = await incoming;

      final masterClosedFuture = master.closedConnections.first;
      await visitor.close(visitorConnId);

      final closedId = await masterClosedFuture.timeout(
        const Duration(seconds: 5),
      );
      expect(closedId, equals(masterConnId));
    });

    test(
        'an abrupt socket kill (destroy) on one side is detected as closedConnections on the peer side',
        () async {
      final master = TcpSessionTransport();
      final visitor = TcpSessionTransport();
      await master.listen(0);

      final incoming = master.incomingConnections.first;
      final visitorConnId = await visitor.connect(
        '127.0.0.1',
        master.boundPort,
      );
      final masterConnId = await incoming;

      final masterClosedFuture = master.closedConnections.first;
      await visitor.destroy(visitorConnId);

      final closedId = await masterClosedFuture.timeout(
        const Duration(seconds: 5),
      );
      expect(closedId, equals(masterConnId));
    });
    // Regression (flaky-tests): close() closed the receive controller but
    // kept listening to the socket, so bytes the peer sent afterwards were
    // added to a closed controller: "Bad state: Cannot add event after
    // closing", an uncaught error in whichever test was running.
    for (final abrupt in [false, true]) {
      test('bytes arriving after ${abrupt ? 'destroy' : 'close'}() are dropped',
          () async {
        final master = TcpSessionTransport();
        final visitor = TcpSessionTransport();
        await master.listen(0);
        final incoming = master.incomingConnections.first;
        final visitorConnId =
            await visitor.connect('127.0.0.1', master.boundPort);
        final masterConnId = await incoming;

        if (abrupt) {
          await master.destroy(masterConnId);
        } else {
          await master.close(masterConnId);
        }
        await visitor.send(visitorConnId, Uint8List.fromList([1, 2, 3]));
        // Long enough for the loopback bytes to reach the master.
        await Future<void>.delayed(const Duration(milliseconds: 300));

        await visitor.close(visitorConnId);
      });
    }

    test(
        'regression: close() right after send(), while the flush is still in '
        'flight, still closes the connection and the peer sees it', () async {
      final master = TcpSessionTransport();
      final visitor = TcpSessionTransport();
      await master.listen(0);
      final incoming = master.incomingConnections.first;
      final visitorConnId =
          await visitor.connect('127.0.0.1', master.boundPort);
      await incoming;
      final masterClosedFuture = master.closedConnections.first;

      // Not awaited: the send's flush is pending when close() runs.
      final sending = visitor.send(
        visitorConnId,
        Uint8List.fromList(List<int>.filled(64 * 1024, 7)),
      );
      await visitor.close(visitorConnId);
      await sending;

      await masterClosedFuture.timeout(const Duration(seconds: 5));
    });

    // Regression (room-low-screens, RLS-14/15): a singer leaving while the
    // master was still writing to them reset the connection (Windows 10054)
    // and send() rethrew it, an unhandled error in the room under load.
    test(
        'regression: the peer resetting while a send is in flight ends the '
        'connection quietly, reported once as closed', () async {
      final master = TcpSessionTransport();
      await master.listen(0);
      final incoming = master.incomingConnections.first;
      // A raw socket that never reads, so the master's writes back up and the
      // flush is still pending when the reset arrives.
      final peer = await Socket.connect('127.0.0.1', master.boundPort);
      final masterConnId = await incoming;
      final closed = <ParticipantId>[];
      final sub = master.closedConnections.listen(closed.add);

      final sending = master.send(
        masterConnId,
        Uint8List.fromList(List<int>.filled(32 * 1024 * 1024, 7)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      peer.destroy();

      await expectLater(
        sending.timeout(const Duration(seconds: 10)),
        completes,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(closed, [masterConnId]);
      await sub.cancel();
    });
  });
}
