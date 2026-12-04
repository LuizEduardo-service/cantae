// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. The old master and the person must derive the same one-time key from
//    the same session key, nonce and new master, or the return to the new
//    master fails (CTL-35).
// 2. Another nonce, another new master or another session key must give
//    another key, so a key from one handover is useless in the next.
// 3. The key must be exactly HMAC-SHA-256(sessionKey, "cantae-handover" ‖
//    nonce ‖ newMasterId) (AD-018), so both sides agree on the bytes.
// 4. The sealed offer must not carry the key list in clear (envelopes are
//    signed, not encrypted), and two seals must not reuse a nonce.
// 5. Opening with the right key must give the exact bytes back.
// 6. Opening with a wrong key, with one flipped byte (nonce, body or tag),
//    or with truncated bytes must fail with
//    `session.handover-sealed-invalid`, never throw (CTL-42).

import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _bytes(int length, int seed) =>
    Uint8List.fromList([for (var i = 0; i < length; i++) (seed + i) % 256]);

final _sessionKey = _bytes(32, 7);
final _otherSessionKey = _bytes(32, 99);
final _nonce = _bytes(16, 1);
const _pedro = 'device-pedro';

/// A key list as the offer carries it: the person keys are the secret part.
final _offerBody = Uint8List.fromList([
  ...utf8.encode('Sala de Pedro'),
  ..._bytes(32, 200),
]);

String? _failureCode(Result<Uint8List, Failure> result) =>
    result.when(success: (_) => null, failure: (f) => f.code);

Uint8List _opened(Result<Uint8List, Failure> result) => result.when(
      success: (bytes) => bytes,
      failure: (f) => fail('expected the bytes, got $f'),
    );

bool _contains(List<int> haystack, List<int> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}

void main() {
  group('personKey', () {
    test('both sides derive the same 32-byte key', () {
      final master = HandoverSecrets.personKey(_sessionKey, _nonce, _pedro);
      final person = HandoverSecrets.personKey(
        Uint8List.fromList(_sessionKey),
        Uint8List.fromList(_nonce),
        _pedro,
      );
      expect(master, hasLength(32));
      expect(person, equals(master));
    });

    test('is HMAC-SHA-256(sessionKey, "cantae-handover" ‖ nonce ‖ id)', () {
      final expected = Hmac(sha256, _sessionKey).convert([
        ...utf8.encode('cantae-handover'),
        ..._nonce,
        ...utf8.encode(_pedro),
      ]).bytes;
      expect(
        HandoverSecrets.personKey(_sessionKey, _nonce, _pedro),
        equals(expected),
      );
    });

    test('another nonce gives another key', () {
      expect(
        HandoverSecrets.personKey(_sessionKey, _bytes(16, 2), _pedro),
        isNot(equals(HandoverSecrets.personKey(_sessionKey, _nonce, _pedro))),
      );
    });

    test('another new master gives another key', () {
      expect(
        HandoverSecrets.personKey(_sessionKey, _nonce, 'device-ana'),
        isNot(equals(HandoverSecrets.personKey(_sessionKey, _nonce, _pedro))),
      );
    });

    test('another session key gives another key', () {
      expect(
        HandoverSecrets.personKey(_otherSessionKey, _nonce, _pedro),
        isNot(equals(HandoverSecrets.personKey(_sessionKey, _nonce, _pedro))),
      );
    });
  });

  group('seal and open', () {
    test('open with the same session key gives the exact bytes back', () async {
      final sealed = await HandoverSecrets.seal(_sessionKey, _offerBody);
      final result = await HandoverSecrets.open(_sessionKey, sealed);
      expect(_opened(result), equals(_offerBody));
    });

    test('the sealed bytes do not carry the keys in clear', () async {
      final sealed = await HandoverSecrets.seal(_sessionKey, _offerBody);
      expect(_contains(sealed, _bytes(32, 200)), isFalse);
      expect(_contains(sealed, utf8.encode('Sala de Pedro')), isFalse);
    });

    test('two seals of the same bytes differ (fresh nonce)', () async {
      final first = await HandoverSecrets.seal(_sessionKey, _offerBody);
      final second = await HandoverSecrets.seal(_sessionKey, _offerBody);
      expect(second, isNot(equals(first)));
    });

    test('open with a wrong key fails closed', () async {
      final sealed = await HandoverSecrets.seal(_sessionKey, _offerBody);
      final result = await HandoverSecrets.open(_otherSessionKey, sealed);
      expect(
        _failureCode(result),
        equals('session.handover-sealed-invalid'),
      );
    });

    test('one flipped byte anywhere fails closed', () async {
      final sealed = await HandoverSecrets.seal(_sessionKey, _offerBody);
      // First byte (nonce), a body byte and the last byte (tag).
      for (final index in [0, 20, sealed.length - 1]) {
        final tampered = Uint8List.fromList(sealed);
        tampered[index] ^= 0x01;
        final result = await HandoverSecrets.open(_sessionKey, tampered);
        expect(
          _failureCode(result),
          equals('session.handover-sealed-invalid'),
          reason: 'byte $index flipped',
        );
      }
    });

    test('truncated bytes fail closed', () async {
      final sealed = await HandoverSecrets.seal(_sessionKey, _offerBody);
      for (final length in [0, 10, 27, sealed.length - 1]) {
        final result = await HandoverSecrets.open(
          _sessionKey,
          Uint8List.sublistView(sealed, 0, length),
        );
        expect(
          _failureCode(result),
          equals('session.handover-sealed-invalid'),
          reason: '$length bytes',
        );
      }
    });
  });
}
