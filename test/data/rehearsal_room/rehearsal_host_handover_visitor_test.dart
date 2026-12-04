import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';
import '../../fixtures/room_phones.dart' show aveVerumIn, deleteSoon;

// Failure modes, "Passar mestre" with Visitantes (VIS-16, VIS-51, VIS-52):
// - a Visitante (with the song or not) can receive the room;
// - the offer drops a Visitante's role or grant, so the new master treats
//   it as a Cantor or makes it ask for audio again;
// - a pending request travels to the new master, or the Visitante is
//   never told it was dropped and keeps showing "Pedido enviado";
// - the new master seeds a granted Visitante without audio, so its track
//   request is refused after the return;
// - the new master seeds a Visitante as Cantor.
void main() {
  late Directory tmp;
  late Song song;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('host_handover_visitor_');
    song = aveVerumIn(tmp);
  });

  tearDown(() => deleteSoon(tmp));

  group('old master', () {
    late RoomLoopback loop;
    late RecordingAudioEngine engine;
    late RehearsalHost host;
    late RoomSessionController pedro;
    late RoomSessionController ana;
    late RoomSessionController bia;
    late ReceivedMessages atPedro;
    late ReceivedMessages atAna;
    late ReceivedMessages atBia;
    const pedroId = ParticipantId('pedro');
    const anaId = ParticipantId('ana');
    const biaId = ParticipantId('bia');

    String? code<T>(Result<T, RoomFailure> r) =>
        r.when(success: (_) => null, failure: (f) => f.code);

    Future<void> ready(RoomSessionController who, ReceivedMessages at) async {
      final m = (await at.next<SongManifestMessage>()).manifest;
      await who.sendEnvelope(
          ReadyMessage(songId: m.songId, songRevision: m.songRevision)
              .encode());
    }

    setUp(() async {
      loop = await RoomLoopback.start(
          masterTick: const Duration(milliseconds: 50));
      engine = RecordingAudioEngine()..durationOnLoad = 178000;
      host = RehearsalHost(
        controller: loop.master,
        engine: engine,
        sender: ChunkedFileSender(controller: loop.master),
        handoverTimeout: const Duration(milliseconds: 800),
      );
      pedro = loop.singer('pedro');
      ana = loop.singer('ana');
      bia = loop.singer('bia');
      atPedro = ReceivedMessages(pedro);
      atAna = ReceivedMessages(ana);
      atBia = ReceivedMessages(bia);
      await loop.join(pedro, 'pedro', 'Pedro');
      await loop.join(ana, 'ana', 'Ana', memberRole: MemberRole.visitor);
      await loop.join(bia, 'bia', 'Bia', memberRole: MemberRole.visitor);
      expect((await host.setSong(song)).isSuccess, isTrue);
      await ready(pedro, atPedro);
      await until(() => host.canReceiveMaster(pedroId));
    });

    tearDown(() async {
      await atPedro.cancel();
      await atAna.cancel();
      await atBia.cancel();
      host.dispose();
      await loop.close();
      await engine.close();
    });

    test(
        'a Visitante, even with the song ready, cannot receive the room '
        '(VIS-16)', () async {
      await ana.sendEnvelope(const AudioRequestMessage().encode());
      await until(() => host.current.people
          .any((p) => p.id == anaId && p.audio == AudioAccess.requested));
      host.grantAudio(anaId);
      await ready(ana, atAna);
      await until(() => host.current.people
          .any((p) => p.id == anaId && p.status == PersonStatus.ready));

      expect(host.canReceiveMaster(anaId), isFalse);
      expect(host.canReceiveMaster(biaId), isFalse);
      expect(code(await host.handOver(anaId)), 'room.handover-not-eligible');
      expect(atAna.of<HandoverOfferMessage>(), isEmpty);
    });

    test(
        'the offer keeps role and grant; a pending request is dropped and '
        'the Visitante told (VIS-51, VIS-52)', () async {
      await ana.sendEnvelope(const AudioRequestMessage().encode());
      await bia.sendEnvelope(const AudioRequestMessage().encode());
      await until(() =>
          host.current.people
              .where((p) => p.audio == AudioAccess.requested)
              .length ==
          2);
      host.grantAudio(anaId);

      final passing = host.handOver(pedroId, myName: 'Marina');
      final sealed = (await atPedro.next<HandoverOfferMessage>()).sealed;
      final offer = (await RoomHandover.open(pedro, sealed))
          .when(success: (o) => o, failure: (f) => fail(f.code));

      final byId = {for (final p in offer.people) p.deviceId: p};
      expect(byId['ana']!.memberRole, MemberRole.visitor);
      expect(byId['ana']!.audioGranted, isTrue);
      expect(byId['bia']!.memberRole, MemberRole.visitor);
      expect(byId['bia']!.audioGranted, isFalse);
      expect(offer.formerMaster.memberRole, MemberRole.singer);
      final toBia = await atBia.next<RoomAccessMessage>(count: 2);
      expect(toBia.role, MemberRole.visitor);
      expect(toBia.audio, AudioAccessGrant.none);
      expect(host.current.people.firstWhere((p) => p.id == biaId).audio,
          AudioAccess.none);

      await pedro.sendEnvelope(const HandoverCancelledMessage().encode());
      expect(code(await passing), 'room.handover-failed');
    });
  });

  group('new master', () {
    late RoomBus bus;
    late RoomSessionController pedro;
    late RoomSessionController ana;
    late RecordingAudioEngine engine;
    late RehearsalHost host;
    late ReceivedMessages atAna;
    final anaKey = Uint8List.fromList(List.generate(32, (i) => 5 + i));
    const anaId = ParticipantId('ana');
    const biaId = ParticipantId('bia');

    RoomSessionController controllerOf(String id) => RoomSessionController(
          transport: TcpSessionTransport(),
          discovery: InMemoryRoomDiscovery(bus),
          handshakeService: HandshakeService(),
          selfDeviceId: DeviceId(id),
        );

    setUp(() async {
      bus = RoomBus();
      pedro = controllerOf('pedro');
      ana = controllerOf('ana');
      atAna = ReceivedMessages(ana);
      engine = RecordingAudioEngine(duration: 178000);
      final created = await pedro.createRoom(
        masterName: 'Pedro',
        id: const RoomId('room-1'),
        code: '4827',
        generation: 1,
        returning: [
          ReturningPerson(
            id: anaId,
            displayName: 'Ana',
            key: anaKey,
            memberRole: MemberRole.visitor,
          ),
          ReturningPerson(
            id: biaId,
            displayName: 'Bia',
            key: anaKey,
            memberRole: MemberRole.visitor,
          ),
        ],
      );
      expect(created.isSuccess, isTrue);
      host = RehearsalHost.adopt(
        controller: pedro,
        engine: engine,
        sender: ChunkedFileSender(controller: pedro),
        song: song,
        manifest: const RoomSongManifest(
          songId: 'song-ave-verum',
          songRevision: 3,
          name: 'Ave Verum Corpus',
          author: 'W. A. Mozart',
          version: '',
          tracks: [],
          lyrics: [],
        ),
        state: const RoomPlaybackState(
            songId: 'song-ave-verum', songRevision: 3, stateRevision: 4),
        people: [
          HandoverPerson(
            deviceId: 'ana',
            name: 'Ana',
            key: anaKey,
            memberRole: MemberRole.visitor,
            audioGranted: true,
          ),
          HandoverPerson(
            deviceId: 'bia',
            name: 'Bia',
            key: anaKey,
            memberRole: MemberRole.visitor,
          ),
        ],
        probeInterval: const Duration(hours: 1),
      );
    });

    tearDown(() async {
      await atAna.cancel();
      host.dispose();
      pedro.dispose();
      ana.dispose();
      await engine.close();
      await bus.close();
    });

    test(
        'a granted Visitante returns granted and its track request is served '
        '(VIS-51)', () async {
      final seeded = {for (final p in host.current.people) p.id: p};
      expect(seeded[anaId]!.role, MemberRole.visitor);
      expect(seeded[anaId]!.audio, AudioAccess.granted);
      expect(seeded[biaId]!.role, MemberRole.visitor);
      expect(seeded[biaId]!.audio, AudioAccess.none);

      ana.expectHandover(
          generation: 1, key: anaKey, roomId: const RoomId('room-1'));
      expect((await ana.rejoin()).isSuccess, isTrue);

      final access = await atAna.next<RoomAccessMessage>();
      expect(access.role, MemberRole.visitor);
      expect(access.audio, AudioAccessGrant.granted);

      final tenor = File(song.tracks[1].filePath);
      final done = ChunkedFileReceiver(
        controller: ana,
        storageRoot: Directory('${tmp.path}/ana'),
        maxWholeTrackRetries: 0,
      )
          .receiveTrack(
            trackId: 't-tenor',
            expectedSha256: sha256.convert(tenor.readAsBytesSync()).toString(),
            totalSizeBytes: tenor.lengthSync(),
            extension: 'mp3',
          )
          .last;
      await ana.sendEnvelope(const TrackRequestMessage(
        songId: 'song-ave-verum',
        songRevision: 3,
        trackIds: ['t-tenor'],
      ).encode());

      final outcome = await done.timeout(const Duration(seconds: 5));
      expect(outcome.phase, TransferPhase.available);
    });
  });
}
