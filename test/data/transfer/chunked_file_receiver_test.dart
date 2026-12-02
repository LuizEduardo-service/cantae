import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';

class _FakeRoomDiscovery implements RoomDiscovery {
  final StreamController<DiscoveredRoom> _bus;

  _FakeRoomDiscovery(this._bus);

  @override
  Future<Result<Unit, NetworkFailure>> advertise(
    RoomId id,
    int port,
    RoomAnnouncement announcement,
  ) async {
    _bus.add(DiscoveredRoom(id: id, host: '127.0.0.1', port: port));
    return const Result.success(Unit());
  }

  @override
  Stream<DiscoveredRoom> discover() => _bus.stream;

  @override
  Future<void> stopAdvertising() async {}
}

/// Same connect+approve helper pattern as `room_session_controller_test.dart`
/// and `chunked_file_sender_test.dart`, for a single master+visitor pair.
Future<ParticipantSession> _connectAndApprove(
  RoomSessionController master,
  RoomSessionController visitor,
  StreamController<DiscoveredRoom> bus,
) async {
  final masterSnapshots = StreamController<RoomSessionSnapshot>.broadcast();
  master.snapshots.listen(masterSnapshots.add);
  final masterSnapshotQueue = StreamIterator(masterSnapshots.stream);

  final discoveredRooms = StreamController<DiscoveredRoom>.broadcast();
  visitor.discoverRooms().listen(discoveredRooms.add);
  final discoveredRoomFuture = discoveredRooms.stream.first;

  await master.createRoom();
  await masterSnapshotQueue.moveNext();
  final code = masterSnapshotQueue.current.room.code;

  final discoveredRoom =
      await discoveredRoomFuture.timeout(const Duration(seconds: 5));
  final joinResultFuture = visitor.requestJoin(discoveredRoom.id, code);

  ParticipantSession? pending;
  while (pending == null) {
    await masterSnapshotQueue.moveNext();
    for (final participant in masterSnapshotQueue.current.participants) {
      if (participant.state == ParticipantState.pendingApproval) {
        pending = participant;
        break;
      }
    }
  }
  await master.approve(pending.id);
  await joinResultFuture.timeout(const Duration(seconds: 5));

  ParticipantSession? connected;
  while (connected == null || connected.state != ParticipantState.connected) {
    await masterSnapshotQueue.moveNext();
    for (final participant in masterSnapshotQueue.current.participants) {
      if (participant.id == pending.id) {
        connected = participant;
      }
    }
  }
  return connected;
}

void main() {
  group('ChunkedFileReceiver (XFER-05, XFER-06, XFER-07, XFER-10)', () {
    // Regression (flaky-tests): the first attempt only started listening
    // after `await File(finalPath).exists()`. A TransferBegin or chunk that
    // arrived during that disk check was dropped, the transfer stalled and
    // the progress stream never finished (a 5 s timeout under load).
    test('messages arriving while the dedup check is still running are kept',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot = Directory.systemTemp.createTempSync('receiver_slow');
      addTearDown(() => storageRoot.deleteSync(recursive: true));

      final bytes = Uint8List.fromList([1, 2, 3]);
      final expectedSha256 = sha256.convert(bytes).toString();
      final checkStarted = Completer<void>();
      final checkAnswer = Completer<bool>();
      final receiver = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        fileExists: (_) {
          checkStarted.complete();
          return checkAnswer.future;
        },
      );
      final arrived = visitor.applicationMessages.take(2).toList();
      final done = receiver
          .receiveTrack(
            trackId: 'track-slow',
            expectedSha256: expectedSha256,
            totalSizeBytes: bytes.length,
          )
          .toList();
      await checkStarted.future;

      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-slow',
          totalSizeBytes: bytes.length,
          sha256Declared: expectedSha256,
          chunkSize: 64 * 1024,
        ).encode(),
      );
      await master.sendEnvelopeTo(
        participant.id,
        ChunkDataMessage(trackId: 'track-slow', chunkIndex: 0, bytes: bytes)
            .encode(),
      );
      await arrived.timeout(const Duration(seconds: 5));
      checkAnswer.complete(false);

      final progress = await done.timeout(const Duration(seconds: 5));
      expect(progress.last.phase, TransferPhase.available);
      final finalPath = LibraryStoragePaths.trackFilePath(
        root: storageRoot,
        sha256: expectedSha256,
        extension: 'bin',
      );
      expect(await File(finalPath).readAsBytes(), bytes);
    });

    test(
        'full happy path with ChunkedFileSender: reassembled file hash-matches and is promoted to its content-addressed path',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });

      final participant = await _connectAndApprove(master, visitor, bus);

      final sourceDir = Directory.systemTemp.createTempSync('receiver_src');
      final storageRoot = Directory.systemTemp.createTempSync('receiver_store');
      addTearDown(() {
        sourceDir.deleteSync(recursive: true);
        storageRoot.deleteSync(recursive: true);
      });

      final fileBytes = Uint8List.fromList(List.generate(130, (i) => i % 256));
      final expectedSha256 = sha256.convert(fileBytes).toString();
      final sourceFile = File('${sourceDir.path}/track.bin')
        ..writeAsBytesSync(fileBytes);

      final receiver = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
      );
      final progressEvents = <TransferProgress>[];
      final receiveDone = receiver
          .receiveTrack(
            trackId: 'track-happy',
            expectedSha256: expectedSha256,
            totalSizeBytes: fileBytes.length,
          )
          .listen(progressEvents.add)
          .asFuture<void>();

      final sender = ChunkedFileSender(controller: master, chunkSize: 50);
      final sendResult = await sender.sendTrack(
        songId: 'song-1',
        track: SongTrack(
          id: 'track-happy',
          filePath: sourceFile.path,
          naipe: Naipe.soprano,
        ),
        to: participant.id,
      );
      expect(sendResult.isSuccess, isTrue);

      await receiveDone.timeout(const Duration(seconds: 5));

      expect(progressEvents.last.phase, equals(TransferPhase.available));
      final finalPath = LibraryStoragePaths.trackFilePath(
        root: storageRoot,
        sha256: expectedSha256,
        extension: 'bin',
      );
      final promotedFile = File(finalPath);
      expect(await promotedFile.exists(), isTrue);
      expect(await promotedFile.readAsBytes(), equals(fileBytes));
    });

    test(
        'a hash mismatch is never promoted; after exhausting whole-track retries it surfaces ValidationFailure(transfer.hash-mismatch)',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });

      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_mismatch');
      addTearDown(() => storageRoot.deleteSync(recursive: true));

      const trackId = 'track-mismatch';
      const declaredSha256 = 'this-hash-will-never-match';
      final chunkBytes = Uint8List.fromList([1, 2, 3, 4, 5]);

      final receiver = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
      );
      final progressEvents = <TransferProgress>[];
      final receiveDone = receiver
          .receiveTrack(
            trackId: trackId,
            expectedSha256: declaredSha256,
            totalSizeBytes: chunkBytes.length,
          )
          .listen(progressEvents.add)
          .asFuture<void>();

      // Drive 3 attempts (initial + 2 retries) manually: each attempt is a
      // fresh TransferBegin followed by the one chunk, mirroring what a real
      // resending sender does on a hash-mismatch signal.
      for (var attempt = 0; attempt < 3; attempt++) {
        await master.sendEnvelopeTo(
          participant.id,
          TransferBeginMessage(
            songId: 'song-1',
            trackId: trackId,
            totalSizeBytes: chunkBytes.length,
            sha256Declared: declaredSha256,
            chunkSize: 64 * 1024,
          ).encode(),
        );
        await master.sendEnvelopeTo(
          participant.id,
          ChunkDataMessage(trackId: trackId, chunkIndex: 0, bytes: chunkBytes)
              .encode(),
        );
        // Give the receiver time to hash-check and discard before the next
        // TransferBegin is sent, so each attempt is processed independently.
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }

      await receiveDone.timeout(const Duration(seconds: 5));

      expect(progressEvents.last.phase, equals(TransferPhase.failed));
      expect(
        progressEvents.last.failureCode,
        equals('transfer.hash-mismatch'),
      );
      final finalPath = LibraryStoragePaths.trackFilePath(
        root: storageRoot,
        sha256: declaredSha256,
        extension: 'bin',
      );
      expect(await File(finalPath).exists(), isFalse);
    });

    test(
        'a file already present at the final content-addressed path is never re-transferred (dedup skip, zero chunk writes)',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });

      await _connectAndApprove(master, visitor, bus);
      final storageRoot = Directory.systemTemp.createTempSync('receiver_dedup');
      addTearDown(() => storageRoot.deleteSync(recursive: true));

      const expectedSha256 = 'already-have-this-one';
      final finalPath = LibraryStoragePaths.trackFilePath(
        root: storageRoot,
        sha256: expectedSha256,
        extension: 'bin',
      );
      await File(finalPath).create(recursive: true);
      await File(finalPath).writeAsBytes([9, 9, 9]);

      var writeChunkCalls = 0;
      final receiver = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        writeChunk: ({
          required partialFilePath,
          required chunkIndex,
          required chunkSize,
          required bytes,
        }) async {
          writeChunkCalls++;
        },
      );

      final progress = await receiver
          .receiveTrack(
            trackId: 'track-dedup',
            expectedSha256: expectedSha256,
            totalSizeBytes: 999999,
          )
          .toList()
          .timeout(const Duration(seconds: 2));

      expect(progress, hasLength(1));
      expect(progress.single.phase, equals(TransferPhase.available));
      expect(writeChunkCalls, equals(0));
    });

    test(
        'a write failure (simulated insufficient storage) aborts with StorageFailure(transfer.insufficient-storage) without affecting a concurrent transfer to another participant',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitorA = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-a'),
      );
      final visitorB = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-b'),
      );
      addTearDown(() {
        master.dispose();
        visitorA.dispose();
        visitorB.dispose();
        bus.close();
      });

      final masterSnapshots = StreamController<RoomSessionSnapshot>.broadcast();
      master.snapshots.listen(masterSnapshots.add);
      final masterSnapshotQueue = StreamIterator(masterSnapshots.stream);

      // Subscribe both visitors' discovery streams before createRoom() so
      // the (broadcast) advertise event isn't missed for lack of a listener.
      final discoveredForA = StreamController<DiscoveredRoom>.broadcast();
      visitorA.discoverRooms().listen(discoveredForA.add);
      final discoveredRoomAFuture = discoveredForA.stream.first;
      final discoveredForB = StreamController<DiscoveredRoom>.broadcast();
      visitorB.discoverRooms().listen(discoveredForB.add);
      final discoveredRoomBFuture = discoveredForB.stream.first;

      await master.createRoom();
      await masterSnapshotQueue.moveNext();
      final code = masterSnapshotQueue.current.room.code;

      final discoveredRoomA =
          await discoveredRoomAFuture.timeout(const Duration(seconds: 5));
      final joinA = visitorA.requestJoin(discoveredRoomA.id, code);
      ParticipantSession? pendingA;
      while (pendingA == null) {
        await masterSnapshotQueue.moveNext();
        for (final p in masterSnapshotQueue.current.participants) {
          if (p.state == ParticipantState.pendingApproval) {
            pendingA = p;
          }
        }
      }
      await master.approve(pendingA.id);
      await joinA.timeout(const Duration(seconds: 5));

      final discoveredRoomB =
          await discoveredRoomBFuture.timeout(const Duration(seconds: 5));
      final joinB = visitorB.requestJoin(discoveredRoomB.id, code);
      ParticipantSession? pendingB;
      while (pendingB == null) {
        await masterSnapshotQueue.moveNext();
        for (final p in masterSnapshotQueue.current.participants) {
          if (p.state == ParticipantState.pendingApproval &&
              p.id != pendingA.id) {
            pendingB = p;
          }
        }
      }
      await master.approve(pendingB.id);
      await joinB.timeout(const Duration(seconds: 5));

      // Wait until both participants show connected (handshake complete)
      // before sending — sendEnvelopeTo requires a connected participant.
      var bothConnected = false;
      while (!bothConnected) {
        await masterSnapshotQueue.moveNext();
        final snapshot = masterSnapshotQueue.current;
        bothConnected = snapshot.participants
                .where((p) =>
                    p.id == pendingA!.id &&
                    p.state == ParticipantState.connected)
                .isNotEmpty &&
            snapshot.participants
                .where((p) =>
                    p.id == pendingB!.id &&
                    p.state == ParticipantState.connected)
                .isNotEmpty;
      }

      final storageRootA =
          Directory.systemTemp.createTempSync('receiver_fail_a');
      final storageRootB = Directory.systemTemp.createTempSync('receiver_ok_b');
      addTearDown(() {
        storageRootA.deleteSync(recursive: true);
        storageRootB.deleteSync(recursive: true);
      });

      final receiverA = ChunkedFileReceiver(
        controller: visitorA,
        storageRoot: storageRootA,
        writeChunk: ({
          required partialFilePath,
          required chunkIndex,
          required chunkSize,
          required bytes,
        }) async {
          throw const FileSystemException('simulated disk full');
        },
      );
      final chunkBytes = Uint8List.fromList([1, 2, 3]);
      final sha256ForB = sha256.convert(chunkBytes).toString();
      final receiverB = ChunkedFileReceiver(
        controller: visitorB,
        storageRoot: storageRootB,
      );

      final progressAFuture = receiverA
          .receiveTrack(
            trackId: 'track-fail',
            expectedSha256: 'does-not-matter',
            totalSizeBytes: chunkBytes.length,
          )
          .toList();
      final progressBFuture = receiverB
          .receiveTrack(
            trackId: 'track-ok',
            expectedSha256: sha256ForB,
            totalSizeBytes: chunkBytes.length,
          )
          .toList();

      await master.sendEnvelopeTo(
        pendingA.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-fail',
          totalSizeBytes: chunkBytes.length,
          sha256Declared: 'does-not-matter',
          chunkSize: 64 * 1024,
        ).encode(),
      );
      await master.sendEnvelopeTo(
        pendingA.id,
        ChunkDataMessage(
                trackId: 'track-fail', chunkIndex: 0, bytes: chunkBytes)
            .encode(),
      );

      await master.sendEnvelopeTo(
        pendingB.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-ok',
          totalSizeBytes: chunkBytes.length,
          sha256Declared: sha256ForB,
          chunkSize: 64 * 1024,
        ).encode(),
      );
      await master.sendEnvelopeTo(
        pendingB.id,
        ChunkDataMessage(trackId: 'track-ok', chunkIndex: 0, bytes: chunkBytes)
            .encode(),
      );

      final progressA =
          await progressAFuture.timeout(const Duration(seconds: 5));
      final progressB =
          await progressBFuture.timeout(const Duration(seconds: 5));

      expect(progressA.last.phase, equals(TransferPhase.failed));
      expect(
        progressA.last.failureCode,
        equals('transfer.insufficient-storage'),
      );
      expect(progressB.last.phase, equals(TransferPhase.available));
    });
    // Regression (rehearsal-room T22): cancelling the progress subscription
    // left the reception listening, so a replaced song's chunks kept being
    // written to `.partial` files the singer had already deleted (REH-66).
    test('a cancelled reception writes and acknowledges nothing more',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_cancel');
      addTearDown(() => storageRoot.deleteSync(recursive: true));
      final acks = <RoomApplicationMessage>[];
      master.applicationMessages.listen((e) {
        final m = RoomApplicationMessage.tryDecode(e.$2);
        if (m is ChunkAckMessage) acks.add(m);
      });

      final bytes = Uint8List.fromList(List.generate(10, (i) => i));
      final subscription = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
      )
          .receiveTrack(
            trackId: 'track-old',
            expectedSha256: sha256.convert(bytes).toString(),
            totalSizeBytes: bytes.length,
          )
          .listen((_) {});
      await subscription.cancel();

      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-old',
          totalSizeBytes: bytes.length,
          sha256Declared: sha256.convert(bytes).toString(),
          chunkSize: 4,
        ).encode(),
      );
      await master.sendEnvelopeTo(
        participant.id,
        ChunkDataMessage(trackId: 'track-old', chunkIndex: 0, bytes: bytes)
            .encode(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final partial =
          File('${storageRoot.path}${Platform.pathSeparator}track-old.partial');
      expect(partial.existsSync(), isFalse);
      expect(acks, isEmpty);
    });

    // Regression (ponytail review, phase 6): a chunk write already running
    // when the reception was cancelled finished after the singer deleted
    // the `.partial`, and the default writer created it again (REH-66,
    // flaky "partial kept" in rehearsal_member_test).
    test('a chunk write still running at cancel leaves no partial file behind',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_cancel_write');
      addTearDown(() => storageRoot.deleteSync(recursive: true));
      final partial =
          File('${storageRoot.path}${Platform.pathSeparator}track-old.partial');

      final writeStarted = Completer<void>();
      final release = Completer<void>();
      Future<void> heldWriter({
        required String partialFilePath,
        required int chunkIndex,
        required int chunkSize,
        required Uint8List bytes,
      }) async {
        if (!writeStarted.isCompleted) writeStarted.complete();
        await release.future;
        final file = File(partialFilePath);
        if (!file.existsSync()) file.createSync(recursive: true);
        file.writeAsBytesSync(bytes, mode: FileMode.append);
      }

      final bytes = Uint8List.fromList(List.generate(10, (i) => i));
      final subscription = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        writeChunk: heldWriter,
      )
          .receiveTrack(
            trackId: 'track-old',
            expectedSha256: sha256.convert(bytes).toString(),
            totalSizeBytes: bytes.length,
          )
          .listen((_) {});
      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-old',
          totalSizeBytes: bytes.length,
          sha256Declared: sha256.convert(bytes).toString(),
          chunkSize: 4,
        ).encode(),
      );
      await master.sendEnvelopeTo(
        participant.id,
        ChunkDataMessage(trackId: 'track-old', chunkIndex: 0, bytes: bytes)
            .encode(),
      );
      await writeStarted.future.timeout(const Duration(seconds: 5));

      await subscription.cancel();
      if (partial.existsSync()) partial.deleteSync(); // what the singer does
      release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(partial.existsSync(), isFalse);
    });

    // Regression (validation G7): the chunk handlers run concurrently. When
    // the last two chunks finished writing together, both saw every chunk
    // received after their ack and both completed the attempt: "Bad state:
    // Future already completed" (seen as a flaky REH-72 test under load).
    test('the last two chunks finishing together complete the track once',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_last_two');
      addTearDown(() => storageRoot.deleteSync(recursive: true));

      // Both writes wait until both have started, then finish together.
      var started = 0;
      final bothStarted = Completer<void>();
      Future<void> pairedWriter({
        required String partialFilePath,
        required int chunkIndex,
        required int chunkSize,
        required Uint8List bytes,
      }) async {
        if (++started == 2) bothStarted.complete();
        await bothStarted.future;
        final file = File(partialFilePath);
        if (!file.existsSync()) file.createSync(recursive: true);
        final raf = file.openSync(mode: FileMode.append);
        raf
          ..setPositionSync(chunkIndex * chunkSize)
          ..writeFromSync(bytes)
          ..closeSync();
      }

      final bytes = Uint8List.fromList(List.generate(8, (i) => i));
      final sha = sha256.convert(bytes).toString();
      final phases = <TransferPhase>[];
      final done = Completer<void>();
      ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        writeChunk: pairedWriter,
      )
          .receiveTrack(
              trackId: 'track-2', expectedSha256: sha, totalSizeBytes: 8)
          .listen((p) => phases.add(p.phase), onDone: done.complete);
      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-2',
          totalSizeBytes: 8,
          sha256Declared: sha,
          chunkSize: 4,
        ).encode(),
      );
      for (final i in [0, 1]) {
        await master.sendEnvelopeTo(
          participant.id,
          ChunkDataMessage(
            trackId: 'track-2',
            chunkIndex: i,
            bytes: Uint8List.sublistView(bytes, i * 4, i * 4 + 4),
          ).encode(),
        );
      }

      await done.future.timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(phases.last, TransferPhase.available);
    });

    // Regression (REH-40/41 flaky under load, Windows errno 32 on rename):
    // the sender resends a chunk whose ack came late, so a second write of
    // that chunk can start while the first is still running. The first
    // write finished the track, and the `.partial` was hashed and renamed
    // while the second write still held it open.
    test(
        'a resent chunk still being written does not keep the file open '
        'when the track completes', () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      final release = Completer<void>();
      addTearDown(() {
        if (!release.isCompleted) release.complete();
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_resent_chunk');

      // The first write of chunk 1 finishes only once its resend opened the
      // file (or 300 ms passed); the resend keeps it open until released.
      final resendOpened = Completer<void>();
      final writesOf = <int, int>{};
      var open = 0;
      Future<void> slowWriter({
        required String partialFilePath,
        required int chunkIndex,
        required int chunkSize,
        required Uint8List bytes,
      }) async {
        final call = writesOf[chunkIndex] = (writesOf[chunkIndex] ?? 0) + 1;
        if (chunkIndex == 1 && call == 1) {
          await resendOpened.future
              .timeout(const Duration(milliseconds: 300), onTimeout: () {});
        }
        final file = File(partialFilePath);
        if (!file.existsSync()) file.createSync(recursive: true);
        final raf = file.openSync(mode: FileMode.append);
        open++;
        try {
          raf
            ..setPositionSync(chunkIndex * chunkSize)
            ..writeFromSync(bytes);
          if (chunkIndex == 1 && call == 2) {
            resendOpened.complete();
            await release.future;
          }
        } finally {
          raf.closeSync();
          open--;
        }
      }

      final bytes = Uint8List.fromList(List.generate(8, (i) => i));
      final sha = sha256.convert(bytes).toString();
      final phases = <TransferPhase>[];
      int? openWhenAvailable;
      final done = Completer<void>();
      ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        writeChunk: slowWriter,
      )
          .receiveTrack(
              trackId: 'track-3', expectedSha256: sha, totalSizeBytes: 8)
          .listen((p) {
        phases.add(p.phase);
        if (p.phase == TransferPhase.available) openWhenAvailable = open;
      }, onDone: done.complete);
      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-3',
          totalSizeBytes: 8,
          sha256Declared: sha,
          chunkSize: 4,
        ).encode(),
      );
      // Chunk 1 is sent twice: its ack was late, so the sender resent it.
      for (final i in [0, 1, 1]) {
        await master.sendEnvelopeTo(
          participant.id,
          ChunkDataMessage(
            trackId: 'track-3',
            chunkIndex: i,
            bytes: Uint8List.sublistView(bytes, i * 4, i * 4 + 4),
          ).encode(),
        );
      }

      await done.future.timeout(const Duration(seconds: 5));
      expect(phases.last, TransferPhase.available);
      expect(openWhenAvailable, 0,
          reason: 'the file was renamed while a write still held it open');
      if (!release.isCompleted) release.complete();
      while (open > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      storageRoot.deleteSync(recursive: true);
    });

    // Regression (REH-66 flaky when its file ran alone): two chunk writes
    // still running at cancel both clean the `.partial` up when they
    // finish. Both saw it, the first deleted it, and the second delete
    // threw (errno 2, or errno 5 while the file was still being deleted)
    // as an uncaught error.
    test('two chunk writes running at cancel both leave without an error',
        () async {
      final bus = StreamController<DiscoveredRoom>.broadcast();
      final master = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('master-device'),
      );
      final visitor = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: _FakeRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('visitor-device'),
      );
      addTearDown(() {
        master.dispose();
        visitor.dispose();
        bus.close();
      });
      final participant = await _connectAndApprove(master, visitor, bus);
      final storageRoot =
          Directory.systemTemp.createTempSync('receiver_cancel_two');
      addTearDown(() => storageRoot.deleteSync(recursive: true));
      final partial =
          File('${storageRoot.path}${Platform.pathSeparator}track-two.partial');

      var started = 0;
      final bothStarted = Completer<void>();
      final release = Completer<void>();
      var finished = 0;
      Future<void> heldWriter({
        required String partialFilePath,
        required int chunkIndex,
        required int chunkSize,
        required Uint8List bytes,
      }) async {
        if (++started == 2) bothStarted.complete();
        await release.future;
        final file = File(partialFilePath);
        if (!file.existsSync()) file.createSync(recursive: true);
        final raf = file.openSync(mode: FileMode.append);
        raf
          ..setPositionSync(chunkIndex * chunkSize)
          ..writeFromSync(bytes)
          ..closeSync();
        finished++;
      }

      final bytes = Uint8List.fromList(List.generate(12, (i) => i));
      final sha = sha256.convert(bytes).toString();
      final subscription = ChunkedFileReceiver(
        controller: visitor,
        storageRoot: storageRoot,
        writeChunk: heldWriter,
      )
          .receiveTrack(
              trackId: 'track-two', expectedSha256: sha, totalSizeBytes: 12)
          .listen((_) {});
      await master.sendEnvelopeTo(
        participant.id,
        TransferBeginMessage(
          songId: 'song-1',
          trackId: 'track-two',
          totalSizeBytes: 12,
          sha256Declared: sha,
          chunkSize: 4,
        ).encode(),
      );
      for (final i in [0, 1]) {
        await master.sendEnvelopeTo(
          participant.id,
          ChunkDataMessage(
            trackId: 'track-two',
            chunkIndex: i,
            bytes: Uint8List.sublistView(bytes, i * 4, i * 4 + 4),
          ).encode(),
        );
      }
      await bothStarted.future.timeout(const Duration(seconds: 5));

      await subscription.cancel();
      release.complete();
      while (finished < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(partial.existsSync(), isFalse);
    });
  });
}
