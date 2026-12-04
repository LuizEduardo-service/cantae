import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';

abstract class SessionWireMessage {
  const SessionWireMessage();

  Uint8List encode();

  static SessionWireMessage decode(Uint8List bytes) {
    final tag = bytes[0];
    final body = Uint8List.sublistView(bytes, 1);
    switch (tag) {
      case 0x01:
        return JoinRequestMessage._decodeBody(body);
      case 0x02:
        return JoinRejectedMessage._decodeBody(body);
      case 0x03:
        return HandshakeInitMessage._decodeBody(body);
      case 0x04:
        return HandshakeResponseMessage._decodeBody(body);
      case 0x05:
        return EnvelopeMessage._decodeBody(body);
      case 0x06:
        return RejoinRequestMessage._decodeBody(body);
      case 0x07:
        return RejoinChallengeMessage._decodeBody(body);
      case 0x08:
        return RejoinProofMessage._decodeBody(body);
      default:
        throw ArgumentError('Unknown session wire message tag: $tag');
    }
  }

  /// [decode] for bytes from the network: truncated bytes, an unknown tag
  /// or a malformed field give `null` instead of an exception.
  static SessionWireMessage? tryDecode(Uint8List bytes) {
    try {
      return decode(bytes);
    } on ArgumentError {
      // RangeError (truncated bytes) is an ArgumentError too.
      return null;
    } on FormatException {
      return null;
    }
  }
}

/// Length of the return nonce and of its proof (HMAC-SHA-256).
const int rejoinNonceLength = 32;

Uint8List _fixed32(int tag, Uint8List value) {
  final out = BytesBuilder();
  out.addByte(tag);
  out.add(value);
  return out.toBytes();
}

Uint8List _readFixed32(Uint8List body, String field) {
  if (body.length != rejoinNonceLength) {
    throw FormatException('$field must be $rejoinNonceLength bytes');
  }
  return Uint8List.fromList(body);
}

Uint8List _withU16LenString(int tag, String value, [Uint8List? tail]) {
  final valueBytes = utf8.encode(value);
  final out = BytesBuilder();
  out.addByte(tag);
  final lenBytes = ByteData(2)..setUint16(0, valueBytes.length);
  out.add(lenBytes.buffer.asUint8List());
  out.add(valueBytes);
  if (tail != null) {
    out.add(tail);
  }
  return out.toBytes();
}

(String, int) _readU16LenString(Uint8List body, int offset) {
  final len = body.buffer.asByteData(body.offsetInBytes + offset).getUint16(0);
  final value = utf8.decode(
    Uint8List.sublistView(body, offset + 2, offset + 2 + len),
  );
  return (value, offset + 2 + len);
}

class JoinRequestMessage extends SessionWireMessage {
  final String deviceId;
  final String code;

  /// Appended in AD-015. A request without it decodes as version 0.
  final int protocolVersion;

  /// Name typed by the singer; untrusted until sanitized by the master.
  final String displayName;

  /// Appended in AD-020, one byte (0 = Cantor, 1 = Visitante). Missing or
  /// unknown asks as Cantor: the master decides the role anyway.
  final MemberRole memberRole;

  const JoinRequestMessage({
    required this.deviceId,
    required this.code,
    this.protocolVersion = roomProtocolVersion,
    this.displayName = '',
    this.memberRole = MemberRole.singer,
  });

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x01);
    for (final value in [deviceId, code]) {
      out.add(_u16Bytes(utf8.encode(value).length));
      out.add(utf8.encode(value));
    }
    out.add(_u16Bytes(protocolVersion));
    final nameBytes = utf8.encode(displayName);
    out.add(_u16Bytes(nameBytes.length));
    out.add(nameBytes);
    out.addByte(memberRole.index);
    return out.toBytes();
  }

  static Uint8List _u16Bytes(int value) =>
      (ByteData(2)..setUint16(0, value)).buffer.asUint8List();

  static JoinRequestMessage _decodeBody(Uint8List body) {
    final (deviceId, next) = _readU16LenString(body, 0);
    final (code, afterCode) = _readU16LenString(body, next);
    if (body.length < afterCode + 2) {
      return JoinRequestMessage(
        deviceId: deviceId,
        code: code,
        protocolVersion: 0,
      );
    }
    final version =
        body.buffer.asByteData(body.offsetInBytes + afterCode).getUint16(0);
    final (displayName, afterName) = body.length < afterCode + 4
        ? ('', body.length)
        : _readU16LenString(body, afterCode + 2);
    final role = body.length > afterName && body[afterName] == 1
        ? MemberRole.visitor
        : MemberRole.singer;
    return JoinRequestMessage(
      deviceId: deviceId,
      code: code,
      protocolVersion: version,
      displayName: displayName,
      memberRole: role,
    );
  }
}

class JoinRejectedMessage extends SessionWireMessage {
  final String reasonCode;

  const JoinRejectedMessage({required this.reasonCode});

  @override
  Uint8List encode() => _withU16LenString(0x02, reasonCode);

  static JoinRejectedMessage _decodeBody(Uint8List body) {
    final (reasonCode, _) = _readU16LenString(body, 0);
    return JoinRejectedMessage(reasonCode: reasonCode);
  }
}

class HandshakeInitMessage extends SessionWireMessage {
  final Uint8List publicKey;

  const HandshakeInitMessage({required this.publicKey});

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x03);
    out.add((ByteData(2)..setUint16(0, publicKey.length)).buffer.asUint8List());
    out.add(publicKey);
    return out.toBytes();
  }

  static HandshakeInitMessage _decodeBody(Uint8List body) {
    final len = body.buffer.asByteData(body.offsetInBytes).getUint16(0);
    final key = Uint8List.sublistView(body, 2, 2 + len);
    return HandshakeInitMessage(publicKey: key);
  }
}

class HandshakeResponseMessage extends SessionWireMessage {
  final Uint8List publicKey;

  const HandshakeResponseMessage({required this.publicKey});

  @override
  Uint8List encode() {
    final out = BytesBuilder();
    out.addByte(0x04);
    out.add((ByteData(2)..setUint16(0, publicKey.length)).buffer.asUint8List());
    out.add(publicKey);
    return out.toBytes();
  }

  static HandshakeResponseMessage _decodeBody(Uint8List body) {
    final len = body.buffer.asByteData(body.offsetInBytes).getUint16(0);
    final key = Uint8List.sublistView(body, 2, 2 + len);
    return HandshakeResponseMessage(publicKey: key);
  }
}

class EnvelopeMessage extends SessionWireMessage {
  final bool requiresMasterRole;
  final ParticipantId senderId;
  final int sequence;
  final Uint8List hmac;
  final Uint8List payload;

  const EnvelopeMessage({
    required this.requiresMasterRole,
    required this.senderId,
    required this.sequence,
    required this.hmac,
    required this.payload,
  });

  @override
  Uint8List encode() {
    final senderIdBytes = utf8.encode(senderId.value);
    final out = BytesBuilder();
    out.addByte(0x05);
    out.addByte(requiresMasterRole ? 1 : 0);
    out.add(
        (ByteData(2)..setUint16(0, senderIdBytes.length)).buffer.asUint8List());
    out.add(senderIdBytes);
    out.add((ByteData(8)..setInt64(0, sequence)).buffer.asUint8List());
    out.add(hmac);
    out.add((ByteData(4)..setUint32(0, payload.length)).buffer.asUint8List());
    out.add(payload);
    return out.toBytes();
  }

  static EnvelopeMessage _decodeBody(Uint8List body) {
    var offset = 0;
    final requiresMasterRole = body[offset] == 1;
    offset += 1;
    final (senderId, afterSender) = _readU16LenString(body, offset);
    offset = afterSender;
    final sequence =
        body.buffer.asByteData(body.offsetInBytes + offset).getInt64(0);
    offset += 8;
    final hmac = Uint8List.sublistView(body, offset, offset + 32);
    offset += 32;
    final payloadLen =
        body.buffer.asByteData(body.offsetInBytes + offset).getUint32(0);
    offset += 4;
    final payload = Uint8List.sublistView(body, offset, offset + payloadLen);
    return EnvelopeMessage(
      requiresMasterRole: requiresMasterRole,
      senderId: ParticipantId(senderId),
      sequence: sequence,
      hmac: hmac,
      payload: payload,
    );
  }
}

/// A device that dropped asks to return to the room (REH-47, AD-017).
class RejoinRequestMessage extends SessionWireMessage {
  final String deviceId;
  final int protocolVersion;

  const RejoinRequestMessage({
    required this.deviceId,
    this.protocolVersion = roomProtocolVersion,
  });

  @override
  Uint8List encode() => _withU16LenString(
        0x06,
        deviceId,
        (ByteData(2)..setUint16(0, protocolVersion)).buffer.asUint8List(),
      );

  static RejoinRequestMessage _decodeBody(Uint8List body) {
    final (deviceId, next) = _readU16LenString(body, 0);
    if (body.length != next + 2) {
      throw const FormatException('RejoinRequest needs its version');
    }
    final version =
        body.buffer.asByteData(body.offsetInBytes + next).getUint16(0);
    return RejoinRequestMessage(deviceId: deviceId, protocolVersion: version);
  }
}

/// The master's random nonce the returning device must sign.
class RejoinChallengeMessage extends SessionWireMessage {
  final Uint8List nonce;

  const RejoinChallengeMessage({required this.nonce});

  @override
  Uint8List encode() => _fixed32(0x07, nonce);

  static RejoinChallengeMessage _decodeBody(Uint8List body) =>
      RejoinChallengeMessage(nonce: _readFixed32(body, 'nonce'));
}

/// `HMAC-SHA-256(previousSessionKey, nonce ‖ deviceId)`.
class RejoinProofMessage extends SessionWireMessage {
  final Uint8List hmac;

  const RejoinProofMessage({required this.hmac});

  @override
  Uint8List encode() => _fixed32(0x08, hmac);

  static RejoinProofMessage _decodeBody(Uint8List body) =>
      RejoinProofMessage(hmac: _readFixed32(body, 'proof'));
}
