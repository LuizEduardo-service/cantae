import 'dart:io';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/frame_codec.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/session/session_wire_message.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';
import '../../fixtures/room_phones.dart' show aveVerumIn, deleteSoon;

// Failure modes, a singer following the room to its new master (CTL-34,
// CTL-35, CTL-37, CTL-39, CTL-40, CTL-42):
// - the singer asks the new master for approval, or its engine pauses,
//   seeks or restarts while it changes master;
// - the status shows "Sem rede" or "Conexão fraca" during the change;
// - a refusal (a stale host of the room still announced) ends the return
//   at once instead of being tried again;
// - with no new master in 2 min the singer keeps trying for ever;
// - a `MasterChanged` forged on the Wi‑Fi (not signed by the master) sends
//   the singer to another room;
// - the offer for this device never reaches the owner, or its answer
//   never reaches the master;
// - nothing tells the screen the new master's name.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;
  late Directory anaRoot;
  late RoomLoopback loop;
  late RecordingAudioEngine masterEngine;
  late RecordingAudioEngine anaEngine;
  late RehearsalHost host;
  late RoomSessionController ana;
  late RoomSessionController pedro;
  late ReceivedMessages atPedro;
  late AppDatabase db;
  late RehearsalMember member;
  late RoomSongManifest manifest;
  final views = <RehearsalMemberView>[];
  final cleanups = <Future<void> Function()>[];
  const anaId = ParticipantId('ana');
  const pedroId = ParticipantId('pedro');
  int? clock; // null = the real clock
  int now() => clock ?? DateTime.now().millisecondsSinceEpoch;

  setUp(() async {
    clock = null;
    views.clear();
    cleanups.clear();
    tmp = await Directory.systemTemp.createTemp('member_handover_');
    anaRoot = Directory('${tmp.path}/ana/library/tracks')
      ..createSync(recursive: true);
    loop = await RoomLoopback.start();
    masterEngine = RecordingAudioEngine()..durationOnLoad = 178000;
    host = RehearsalHost(
      controller: loop.master,
      engine: masterEngine,
      sender: ChunkedFileSender(controller: loop.master),
      probeInterval: const Duration(hours: 1),
      handoverTimeout: const Duration(seconds: 2),
    );
    ana = loop.singer('ana');
    pedro = loop.singer('pedro');
    atPedro = ReceivedMessages(pedro);
    db = AppDatabase(NativeDatabase.memory());
    anaEngine = RecordingAudioEngine()..durationOnLoad = 178000;
    member = RehearsalMember(
      controller: ana,
      engine: anaEngine,
      receiver: ChunkedFileReceiver(
        controller: ana,
        storageRoot: anaRoot,
        maxWholeTrackRetries: 0,
      ),
      store: ReceivedSongStore(
        songs: DriftSongRepository(db),
        customNaipes: DriftCustomNaipeRepository(db),
      ),
      storageRoot: anaRoot,
      nowMs: now,
      watchdogInterval: const Duration(milliseconds: 20),
      retryDelay: const Duration(milliseconds: 50),
      attemptTimeout: const Duration(milliseconds: 300),
    );
    member.view.listen(views.add);
    await host.setSong(aveVerumIn(tmp));
    await loop.join(ana, 'ana', 'Ana');
    await loop.join(pedro, 'pedro', 'Pedro');
    manifest = (await atPedro.next<SongManifestMessage>()).manifest;
    await pedro.sendEnvelope(ReadyMessage(
      songId: manifest.songId,
      songRevision: manifest.songRevision,
    ).encode());
    await until(() => member.current.load == MemberLoad.ready);
    await until(() => host.canReceiveMaster(pedroId));
    expect(host.start().isSuccess, isTrue);
    await until(() => anaEngine.calls.any((c) => c.startsWith('playAt')));
  });

  tearDown(() async {
    for (final cleanup in cleanups.reversed) {
      await cleanup();
    }
    member.dispose();
    host.dispose();
    await atPedro.cancel();
    await loop.close();
    await db.close();
    await masterEngine.close();
    await anaEngine.close();
    await deleteSoon(tmp);
  });

  /// Pedro opens the offer and accepts it, without hosting yet. Returns
  /// the opened offer and the old master's handover result.
  Future<(HandoverOffer, Result<Object?, RoomFailure>)> pedroAccepts() async {
    final passing = host.handOver(pedroId, myName: 'Marina');
    final sealed = (await atPedro.next<HandoverOfferMessage>()).sealed;
    final offer = (await RoomHandover.open(pedro, sealed))
        .when(success: (o) => o, failure: (f) => fail(f.code));
    await pedro.sendEnvelope(const HandoverAcceptedMessage().encode());
    return (offer, await passing);
  }

  /// Pedro's phone hosts the room from [offer] on Ana's Wi‑Fi.
  Future<RoomSessionController> pedroHosts(HandoverOffer offer) async {
    final pedroRoom = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(loop.busOf(ana)),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('pedro'),
    );
    final created = await pedroRoom.createRoom(
      masterName: 'Pedro',
      id: RoomId(offer.roomId),
      code: offer.code,
      generation: offer.generation,
      returning: [
        for (final p in [...offer.people, offer.formerMaster])
          ReturningPerson(
              id: ParticipantId(p.deviceId), displayName: p.name, key: p.key),
      ],
    );
    expect(created.isSuccess, isTrue);
    final pedroEngine = RecordingAudioEngine(duration: 178000);
    final newHost = RehearsalHost.adopt(
      controller: pedroRoom,
      engine: pedroEngine,
      sender: ChunkedFileSender(controller: pedroRoom),
      song: host.current.song!,
      manifest: manifest,
      state: offer.state,
      people: [...offer.people, offer.formerMaster],
      probeInterval: const Duration(hours: 1),
      probeTimeout: const Duration(milliseconds: 100),
    );
    cleanups.add(() async {
      newHost.dispose();
      pedroRoom.dispose();
      await pedroEngine.close();
    });
    return pedroRoom;
  }

  ParticipantState? stateAt(RoomSessionController room, ParticipantId id) =>
      room.currentSnapshot?.participants
          .where((p) => p.id == id)
          .firstOrNull
          ?.state;

  test(
      'a master change returns to the new master without approval and '
      'without touching the engine (CTL-35, CTL-37)', () async {
    final changes = <String>[];
    member.masterChanges.listen(changes.add);
    anaEngine.clear();
    views.clear();

    final (offer, result) = await pedroAccepts();
    expect(result.isSuccess, isTrue);
    final pedroRoom = await pedroHosts(offer);

    await until(() => stateAt(pedroRoom, anaId) == ParticipantState.connected);
    final snapshots = <ParticipantState?>[];
    pedroRoom.snapshots.listen((s) => snapshots
        .add(s.participants.where((p) => p.id == anaId).firstOrNull?.state));
    await until(() => views.isNotEmpty && member.current.masterName == 'Pedro');
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(changes, ['Pedro']);
    expect(member.current.masterName, 'Pedro');
    expect(member.current.load, MemberLoad.ready);
    expect(snapshots, isNot(contains(ParticipantState.pendingApproval)));
    expect(anaEngine.calls, isEmpty, reason: 'no pause, seek or restart');
    expect(views.map((v) => v.connection).toSet(), {MemberConnection.synced},
        reason: 'no "Sem rede" nor "Conexão fraca" during the change');
  });

  test('a stale host still announced refuses, and the return is retried',
      () async {
    final (offer, _) = await pedroAccepts();
    final stale = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(loop.busOf(ana)),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('caio'),
    );
    cleanups.add(() async => stale.dispose());
    await stale.createRoom(
      id: RoomId(offer.roomId),
      code: offer.code,
      generation: offer.generation,
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(member.current.connection, MemberConnection.synced,
        reason: 'refused, but still trying');

    await stale.endRoom();
    final pedroRoom = await pedroHosts(offer);

    await until(() => stateAt(pedroRoom, anaId) == ParticipantState.connected);
    expect(member.current.connection, MemberConnection.synced);
  });

  test('no new master within 2 min: "Não deu para voltar à sala" (CTL-40)',
      () async {
    await pedroAccepts();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(member.current.connection, MemberConnection.synced);

    clock = DateTime.now().millisecondsSinceEpoch +
        const Duration(minutes: 2, seconds: 1).inMilliseconds;

    await until(
        () => member.current.connection == MemberConnection.rejoinFailed);
    expect(anaEngine.calls, isNot(contains('stop')));
  });

  test('a MasterChanged forged on the Wi‑Fi changes nothing (CTL-42)',
      () async {
    final changes = <String>[];
    member.masterChanges.listen(changes.add);
    final forged = MasterChangedMessage(
      newMasterDeviceId: 'caio',
      newMasterName: 'Caio',
      generation: 1,
      nonce: Uint8List(HandoverSecrets.handoverNonceLength),
    ).encode();

    loop.proxies['ana']!.inject(encodeFrame(EnvelopeMessage(
      requiresMasterRole: true,
      senderId: const ParticipantId('marina'),
      sequence: 100000,
      hmac: Uint8List(32),
      payload: forged,
    ).encode()));
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(changes, isEmpty);
    expect(member.current.masterName, isNull);
    expect(member.current.connection, MemberConnection.synced);
    expect(loop.atMaster('ana')?.state, ParticipantState.connected);
  });

  test(
      'the offer for this device reaches the owner, and its answer the '
      'master (CTL-34, CTL-39)', () async {
    final offers = <HandoverOffer>[];
    member.handoverOffers.listen(offers.add);
    final cancels = <Object>[];
    member.handoverCancels.listen(cancels.add);

    final passing = host.handOver(anaId, myName: 'Marina');
    await until(() => offers.isNotEmpty);
    expect(offers.single.newMasterName, 'Ana');
    expect(offers.single.people.single.deviceId, 'pedro');
    expect(offers.single.formerMaster.name, 'Marina');

    await member.answerHandover(accepted: false);

    final result = await passing;
    expect(result.when(success: (_) => null, failure: (f) => f.code),
        'room.handover-failed');
    await until(() => cancels.isNotEmpty, reason: 'the master confirms');
  });
}
