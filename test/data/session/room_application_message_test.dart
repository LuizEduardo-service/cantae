import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:cantae/data/session/room_application_message.dart';

void main() {
  group('RoomApplicationMessage encode/decode round-trip', () {
    test('TransferBeginMessage', () {
      const message = TransferBeginMessage(
        songId: 'song-1',
        trackId: 'track-1',
        totalSizeBytes: 123456,
        sha256Declared: 'abcdef0123456789',
        chunkSize: 65536,
      );
      final decoded = RoomApplicationMessage.decode(message.encode())
          as TransferBeginMessage;
      expect(decoded.songId, equals('song-1'));
      expect(decoded.trackId, equals('track-1'));
      expect(decoded.totalSizeBytes, equals(123456));
      expect(decoded.sha256Declared, equals('abcdef0123456789'));
      expect(decoded.chunkSize, equals(65536));
    });

    test('ChunkDataMessage', () {
      final bytes = Uint8List.fromList(List.generate(10, (i) => i));
      final message = ChunkDataMessage(
        trackId: 'track-1',
        chunkIndex: 3,
        bytes: bytes,
      );
      final decoded =
          RoomApplicationMessage.decode(message.encode()) as ChunkDataMessage;
      expect(decoded.trackId, equals('track-1'));
      expect(decoded.chunkIndex, equals(3));
      expect(decoded.bytes, equals(bytes));
    });

    test('ChunkAckMessage', () {
      const message = ChunkAckMessage(trackId: 'track-1', chunkIndex: 7);
      final decoded =
          RoomApplicationMessage.decode(message.encode()) as ChunkAckMessage;
      expect(decoded.trackId, equals('track-1'));
      expect(decoded.chunkIndex, equals(7));
    });

    test('TransferCompleteMessage with failureCode present', () {
      const message = TransferCompleteMessage(
        trackId: 'track-1',
        accepted: false,
        failureCode: 'transfer.hash-mismatch',
      );
      final decoded = RoomApplicationMessage.decode(message.encode())
          as TransferCompleteMessage;
      expect(decoded.trackId, equals('track-1'));
      expect(decoded.accepted, isFalse);
      expect(decoded.failureCode, equals('transfer.hash-mismatch'));
    });

    test('TransferCompleteMessage with null failureCode (accepted)', () {
      const message = TransferCompleteMessage(
        trackId: 'track-1',
        accepted: true,
      );
      final decoded = RoomApplicationMessage.decode(message.encode())
          as TransferCompleteMessage;
      expect(decoded.accepted, isTrue);
      expect(decoded.failureCode, isNull);
    });
  });

  group('RoomApplicationMessage.decode rejects malformed input', () {
    test('an unknown tag byte is rejected', () {
      final bytes = Uint8List.fromList([0xFF, 0, 0]);
      expect(
        () => RoomApplicationMessage.decode(bytes),
        throwsA(anything),
      );
    });

    test(
        'a truncated body (declared length exceeds available bytes) is rejected',
        () {
      // ChunkAckMessage tag (0x03) + trackId length-prefix claiming 50 bytes
      // but the body only actually contains 2 bytes after the length prefix.
      final bytes = Uint8List.fromList([0x03, 0, 50, 1, 2]);
      expect(
        () => RoomApplicationMessage.decode(bytes),
        throwsA(anything),
      );
    });

    test('an empty byte sequence is rejected', () {
      expect(
        () => RoomApplicationMessage.decode(Uint8List(0)),
        throwsA(anything),
      );
    });
  });
}
