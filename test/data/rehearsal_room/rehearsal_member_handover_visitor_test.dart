import 'dart:io';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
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

// Failure modes, a Visitante following the room to its new master (VIS-51,
// VIS-52):
// - the Visitante is asked to join again, or comes back as Cantor;
// - a granted Visitante loses its grant, so its engine stops or the next
//   song needs a new request;
// - a pending request stays "Pedido enviado" on the Visitante's phone
//   after the master changed.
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
  final cleanups = <Future<void> Function()>[];
  const anaId = ParticipantId('ana');
  const pedroId = ParticipantId('pedro');

  setUp(() async {
    cleanups.clear();
    tmp = await Directory.systemTemp.createTemp('member_handover_visitor_');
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
      memberRole: MemberRole.visitor,
      watchdogInterval: const Duration(milliseconds: 20),
      retryDelay: const Duration(milliseconds: 50),
      attemptTimeout: const Duration(milliseconds: 300),
    );
    await host.setSong(aveVerumIn(tmp));
    await loop.join(ana, 'ana', 'Ana', memberRole: MemberRole.visitor);
    await loop.join(pedro, 'pedro', 'Pedro');
    manifest = (await atPedro.next<SongManifestMessage>()).manifest;
    await pedro.sendEnvelope(ReadyMessage(
      songId: manifest.songId,
      songRevision: manifest.songRevision,
    ).encode());
    await until(() => member.current.load == MemberLoad.noAudio);
    await until(() => host.canReceiveMaster(pedroId));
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

  /// Marina passes the room to Pedro, whose phone hosts it from the offer
  /// on Ana's Wi‑Fi, with each person's role and grant (AD-018, AD-020).
  Future<(RoomSessionController, RehearsalHost)> passToPedro() async {
    final passing = host.handOver(pedroId, myName: 'Marina');
    final sealed = (await atPedro.next<HandoverOfferMessage>()).sealed;
    final offer = (await RoomHandover.open(pedro, sealed))
        .when(success: (o) => o, failure: (f) => fail(f.code));
    await pedro.sendEnvelope(const HandoverAcceptedMessage().encode());
    expect((await passing).isSuccess, isTrue);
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
            id: ParticipantId(p.deviceId),
            displayName: p.name,
            key: p.key,
            memberRole: p.memberRole,
          ),
      ],
    );
    expect(created.isSuccess, isTrue);
    final pedroEngine = RecordingAudioEngine(duration: 178000);
    final newHost = RehearsalHost.adopt(
      controller: pedroRoom,
      engine: pedroEngine,
      sender: ChunkedFileSender(controller: pedroRoom),
      song: host.current.song,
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
    return (pedroRoom, newHost);
  }

  AudioAccess? audioAt(RehearsalHost h) =>
      h.current.people.where((p) => p.id == anaId).firstOrNull?.audio;

  test(
      'a granted Visitante returns to the new master as Visitante, keeps '
      'its grant and its audio plays on (VIS-51)', () async {
    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await until(() => member.current.load == MemberLoad.ready);
    expect(host.start().isSuccess, isTrue);
    await until(() => anaEngine.calls.any((c) => c.startsWith('playAt')));
    anaEngine.clear();

    final (pedroRoom, newHost) = await passToPedro();
    await until(() => member.current.masterName == 'Pedro');
    await until(() =>
        pedroRoom.currentSnapshot?.participants
            .where((p) => p.id == anaId)
            .firstOrNull
            ?.state ==
        ParticipantState.connected);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(
        pedroRoom.currentSnapshot!.participants
            .firstWhere((p) => p.id == anaId)
            .memberRole,
        MemberRole.visitor);
    expect(audioAt(newHost), AudioAccess.granted);
    expect(member.current.visitor, isTrue);
    expect(member.current.audio, VisitorAudio.granted);
    expect(member.current.load, MemberLoad.ready);
    expect(anaEngine.calls, isEmpty, reason: 'no pause, seek or restart');
  });

  test(
      'a pending request is dropped: the Visitante shows no audio again '
      '(VIS-52)', () async {
    await member.requestAudio();
    await until(() => audioAt(host) == AudioAccess.requested);

    final (_, newHost) = await passToPedro();
    await until(() => member.current.masterName == 'Pedro');
    await until(() => audioAt(newHost) != null);
    await until(() => member.current.audio == VisitorAudio.none,
        reason: 'the card stayed on "Pedido enviado"');
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(audioAt(newHost), AudioAccess.none);
    expect(member.current.visitor, isTrue);
    expect(member.current.load, MemberLoad.noAudio);
  });
}
