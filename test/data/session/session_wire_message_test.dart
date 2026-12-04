import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:cantae/data/session/session_wire_message.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';

void main() {
  group('SessionWireMessage encode/decode round-trip', () {
    test('JoinRequestMessage', () {
      const message = JoinRequestMessage(deviceId: 'device-1', code: '1234');
      final decoded =
          SessionWireMessage.decode(message.encode()) as JoinRequestMessage;
      expect(decoded.deviceId, equals('device-1'));
      expect(decoded.code, equals('1234'));
    });

    test('JoinRejectedMessage', () {
      const message = JoinRejectedMessage(reasonCode: 'session.invalid-code');
      final decoded =
          SessionWireMessage.decode(message.encode()) as JoinRejectedMessage;
      expect(decoded.reasonCode, equals('session.invalid-code'));
    });

    test('HandshakeInitMessage', () {
      final key = Uint8List.fromList(List.generate(32, (i) => i));
      final message = HandshakeInitMessage(publicKey: key);
      final decoded =
          SessionWireMessage.decode(message.encode()) as HandshakeInitMessage;
      expect(decoded.publicKey, equals(key));
    });

    test('HandshakeResponseMessage', () {
      final key = Uint8List.fromList(List.generate(32, (i) => i + 1));
      final message = HandshakeResponseMessage(publicKey: key);
      final decoded = SessionWireMessage.decode(message.encode())
          as HandshakeResponseMessage;
      expect(decoded.publicKey, equals(key));
    });

    test(
        'EnvelopeMessage carries requiresMasterRole, sender, sequence, hmac, and payload',
        () {
      final hmac = Uint8List.fromList(List.generate(32, (i) => i));
      final payload = Uint8List.fromList([9, 9, 9]);
      final message = EnvelopeMessage(
        requiresMasterRole: true,
        senderId: const ParticipantId('device-1'),
        sequence: 42,
        hmac: hmac,
        payload: payload,
      );

      final decoded =
          SessionWireMessage.decode(message.encode()) as EnvelopeMessage;

      expect(decoded.requiresMasterRole, isTrue);
      expect(decoded.senderId, equals(const ParticipantId('device-1')));
      expect(decoded.sequence, equals(42));
      expect(decoded.hmac, equals(hmac));
      expect(decoded.payload, equals(payload));
    });

    test('EnvelopeMessage with requiresMasterRole false round-trips correctly',
        () {
      final message = EnvelopeMessage(
        requiresMasterRole: false,
        senderId: const ParticipantId('device-2'),
        sequence: 0,
        hmac: Uint8List(32),
        payload: Uint8List(0),
      );

      final decoded =
          SessionWireMessage.decode(message.encode()) as EnvelopeMessage;

      expect(decoded.requiresMasterRole, isFalse);
      expect(decoded.payload, isEmpty);
    });
  });

  // Failure modes (ROOM-11, ROOM-34): the name or the version is lost on
  // the wire; accents arrive broken; an older app's request (no version)
  // decodes as the current version and gets in.
  group('JoinRequestMessage v2', () {
    JoinRequestMessage roundTrip(JoinRequestMessage m) =>
        SessionWireMessage.decode(m.encode()) as JoinRequestMessage;

    test('carries the protocol version and the name, with accents', () {
      final decoded = roundTrip(const JoinRequestMessage(
        deviceId: 'device-1',
        code: '4827',
        protocolVersion: 7,
        displayName: 'João Conceição',
      ));

      expect(decoded.deviceId, 'device-1');
      expect(decoded.code, '4827');
      expect(decoded.protocolVersion, 7);
      expect(decoded.displayName, 'João Conceição');
    });

    test('defaults to this app version and an empty name', () {
      final decoded = roundTrip(
        const JoinRequestMessage(deviceId: 'd', code: '1111'),
      );

      expect(decoded.protocolVersion, roomProtocolVersion);
      expect(decoded.displayName, '');
    });

    test('a request in the old format decodes as version 0, no name', () {
      final legacy = Uint8List.fromList([
        0x01,
        0, 1, 0x64, // "d"
        0, 4, 0x34, 0x38, 0x32, 0x37, // "4827"
      ]);

      final decoded = SessionWireMessage.decode(legacy) as JoinRequestMessage;

      expect(decoded.deviceId, 'd');
      expect(decoded.code, '4827');
      expect(decoded.protocolVersion, 0);
      expect(decoded.displayName, '');
    });
  });

  // Failure modes (VIS-03): the requested role is lost on the wire; a v3 app
  // (no role byte) breaks the decoder instead of asking as Cantor; an
  // unknown role byte becomes Visitante or throws; a cut request throws out
  // of tryDecode and kills the listener.
  group('JoinRequestMessage v4 role', () {
    JoinRequestMessage roundTrip(JoinRequestMessage m) =>
        SessionWireMessage.decode(m.encode()) as JoinRequestMessage;

    test('carries Cantor and Visitante (VIS-03)', () {
      for (final role in MemberRole.values) {
        final decoded = roundTrip(JoinRequestMessage(
          deviceId: 'device-1',
          code: '4827',
          displayName: 'Marina',
          memberRole: role,
        ));

        expect(decoded.memberRole, role);
        expect(decoded.displayName, 'Marina');
        expect(decoded.protocolVersion, roomProtocolVersion);
      }
    });

    test('a request without the role byte asks as Cantor', () {
      final v3 = Uint8List.fromList([
        0x01,
        0, 1, 0x64, // "d"
        0, 4, 0x34, 0x38, 0x32, 0x37, // "4827"
        0, 3, // version 3
        0, 2, 0x41, 0x6E, // "An"
      ]);

      final decoded = SessionWireMessage.decode(v3) as JoinRequestMessage;

      expect(decoded.protocolVersion, 3);
      expect(decoded.displayName, 'An');
      expect(decoded.memberRole, MemberRole.singer);
    });

    test('an unknown role byte asks as Cantor', () {
      final bytes = const JoinRequestMessage(
        deviceId: 'd',
        code: '4827',
        displayName: 'Ana',
        memberRole: MemberRole.visitor,
      ).encode();
      bytes[bytes.length - 1] = 9;

      final decoded = SessionWireMessage.decode(bytes) as JoinRequestMessage;

      expect(decoded.memberRole, MemberRole.singer);
    });

    test('a cut request never throws out of tryDecode', () {
      final bytes = const JoinRequestMessage(
        deviceId: 'd',
        code: '4827',
        displayName: 'Ana',
        memberRole: MemberRole.visitor,
      ).encode();
      for (var cut = 0; cut < bytes.length; cut++) {
        expect(
          () => SessionWireMessage.tryDecode(
              Uint8List.sublistView(bytes, 0, cut)),
          returnsNormally,
          reason: 'cut at $cut',
        );
      }
    });
  });

  // Failure modes (REH-47): a return message loses a field on the wire; a
  // nonce that is not 32 bytes is accepted (a short nonce weakens the proof);
  // truncated or garbage bytes throw out of tryDecode and kill the listener.
  group('return to the room', () {
    final nonce = Uint8List.fromList(List.generate(32, (i) => 200 - i));
    final proof = Uint8List.fromList(List.generate(32, (i) => i * 3));

    test('RejoinRequestMessage round-trips device id and version', () {
      final decoded = SessionWireMessage.decode(const RejoinRequestMessage(
        deviceId: 'ana-device',
        // ignore: avoid_redundant_argument_values
        protocolVersion: 3,
      ).encode()) as RejoinRequestMessage;

      expect(decoded.deviceId, 'ana-device');
      expect(decoded.protocolVersion, 3);
    });

    test('RejoinChallengeMessage round-trips the 32-byte nonce', () {
      final decoded = SessionWireMessage.decode(
              RejoinChallengeMessage(nonce: nonce).encode())
          as RejoinChallengeMessage;

      expect(decoded.nonce, nonce);
    });

    test('RejoinProofMessage round-trips the hmac', () {
      final decoded =
          SessionWireMessage.decode(RejoinProofMessage(hmac: proof).encode())
              as RejoinProofMessage;

      expect(decoded.hmac, proof);
    });

    test('a nonce of another length is refused', () {
      for (final length in [0, 16, 31, 33]) {
        final bytes = RejoinChallengeMessage(nonce: Uint8List(length)).encode();
        expect(SessionWireMessage.tryDecode(bytes), isNull,
            reason: 'nonce of $length bytes');
      }
    });

    test('a proof that is not 32 bytes is refused', () {
      final bytes = RejoinProofMessage(hmac: Uint8List(31)).encode();
      expect(SessionWireMessage.tryDecode(bytes), isNull);
    });

    test('truncated bytes of each return message give null, no exception', () {
      final messages = <SessionWireMessage>[
        const RejoinRequestMessage(deviceId: 'ana-device'),
        RejoinChallengeMessage(nonce: nonce),
        RejoinProofMessage(hmac: proof),
      ];
      for (final m in messages) {
        final bytes = m.encode();
        for (var cut = 0; cut < bytes.length; cut++) {
          expect(
              SessionWireMessage.tryDecode(
                  Uint8List.sublistView(bytes, 0, cut)),
              isNull,
              reason: '${m.runtimeType} cut at $cut');
        }
      }
    });
  });

  // Failure modes (user decision 2026-11-28): a truncated or garbage frame
  // throws a RangeError out of decode and kills the connection listener.
  group('tryDecode', () {
    test('an empty frame, an unknown tag and truncated messages give null', () {
      expect(SessionWireMessage.tryDecode(Uint8List(0)), isNull);
      expect(SessionWireMessage.tryDecode(Uint8List.fromList([0x7F, 1, 2])),
          isNull);
      final envelope = EnvelopeMessage(
        requiresMasterRole: false,
        senderId: const ParticipantId('d'),
        sequence: 1,
        hmac: Uint8List(32),
        payload: Uint8List.fromList([1, 2, 3]),
      ).encode();
      for (var cut = 1; cut < envelope.length; cut++) {
        expect(
            SessionWireMessage.tryDecode(
                Uint8List.sublistView(envelope, 0, cut)),
            isNull,
            reason: 'envelope cut at $cut');
      }
    });

    test('a well-formed message decodes', () {
      final decoded = SessionWireMessage.tryDecode(
          const JoinRejectedMessage(reasonCode: 'session.rejected').encode());
      expect((decoded! as JoinRejectedMessage).reasonCode, 'session.rejected');
    });
  });
}
