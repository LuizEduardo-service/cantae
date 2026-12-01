import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

import '../core/failures.dart';
import '../core/result.dart';

/// The secrets of "Passar mestre" (AD-018). Each person's one-time key is
/// derived locally on both sides and never travels; the key list the new
/// master needs travels sealed with AES-GCM under a key derived (HKDF) from
/// the old master's session key with the new master.
abstract final class HandoverSecrets {
  /// The length of a person's one-time key (the HMAC-SHA-256 output).
  static const oneTimeKeyLength = 32;

  /// The length of the nonce each person gets in its `MasterChanged`. Not
  /// the 32-byte return challenge nonce: the codec refuses any other size.
  static const handoverNonceLength = 16;

  static const _keyLabel = 'cantae-handover';
  static const _sealLabel = 'cantae-handover-seal';
  static const _nonceLength = 12;
  static const _macLength = 16;

  static final _cipher = AesGcm.with256bits();
  static final _kdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  /// `HMAC-SHA-256(sessionKey, "cantae-handover" ‖ nonce ‖ newMasterId)`.
  static Uint8List personKey(
    Uint8List sessionKey,
    Uint8List nonce,
    String newMasterId,
  ) =>
      Uint8List.fromList(
        crypto.Hmac(crypto.sha256, sessionKey).convert([
          ...utf8.encode(_keyLabel),
          ...nonce,
          ...utf8.encode(newMasterId),
        ]).bytes,
      );

  /// `nonce ‖ cipher text ‖ tag`.
  static Future<Uint8List> seal(Uint8List sessionKey, Uint8List bytes) async {
    final box = await _cipher.encrypt(
      bytes,
      secretKey: await _sealKey(sessionKey),
    );
    return box.concatenation();
  }

  /// The bytes [seal] closed, or `session.handover-sealed-invalid` for a
  /// wrong key, tampered or truncated bytes.
  static Future<Result<Uint8List, Failure>> open(
    Uint8List sessionKey,
    Uint8List sealed,
  ) async {
    try {
      final box = SecretBox.fromConcatenation(
        sealed,
        nonceLength: _nonceLength,
        macLength: _macLength,
      );
      final clear = await _cipher.decrypt(
        box,
        secretKey: await _sealKey(sessionKey),
      );
      return Result.success(Uint8List.fromList(clear));
    } catch (_) {
      // Authentication or length errors from the cipher: fail closed.
      return Result.failure(
        NetworkFailure(code: 'session.handover-sealed-invalid'),
      );
    }
  }

  static Future<SecretKey> _sealKey(Uint8List sessionKey) => _kdf.deriveKey(
        secretKey: SecretKey(sessionKey),
        info: utf8.encode(_sealLabel),
      );
}
