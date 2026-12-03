import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_loopback.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_phones.dart' show aveVerumIn, deleteSoon;

// Failure modes, old master's side of "Passar mestre" (CTL-31, CTL-38,
// CTL-39, CTL-41, CTL-42):
// - someone still loading the song (or offline) can receive the room, so
//   the new master has no files to send to whoever joins later;
// - start, pause, loop, metronome, song or another handover still work
//   while the room is being passed on;
// - no answer in 10 s, a refusal or the chosen person leaving leaves the
//   controls locked, or drops the others from the room;
// - an "accepted" arriving after the timeout leaves a second host open on
//   the chosen phone;
// - on "accepted" a person gets no `MasterChanged`, gets one with another
//   person's nonce, or the new master gets one too;
// - a pending request stays pending, the room is still announced, or the
//   old master is not told it is now a singer;
// - another singer answering "accepted" or "cancelled" completes or
//   cancels a handover offered to someone else, or a singer sends handover
//   or master-change messages and the master changes anything.
void main() {
  late Directory tmp;
  late RoomLoopback loop;
  late RecordingAudioEngine engine;
  late RehearsalHost host;
  late Song song;
  late RoomSessionController pedro;
  late RoomSessionController ana;
  late ReceivedMessages atPedro;
  late ReceivedMessages atAna;
  const pedroId = ParticipantId('pedro');
  const anaId = ParticipantId('ana');

  String? code<T>(Result<T, RoomFailure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  Future<void> ready(RoomSessionController who, ReceivedMessages at) async {
    final m = (await at.next<SongManifestMessage>()).manifest;
    await who.sendEnvelope(
        ReadyMessage(songId: m.songId, songRevision: m.songRevision).encode());
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('host_handover_');
    song = aveVerumIn(tmp);
    loop =
        await RoomLoopback.start(masterTick: const Duration(milliseconds: 50));
    engine = RecordingAudioEngine()..durationOnLoad = 178000;
    host = RehearsalHost(
      controller: loop.master,
      engine: engine,
      sender: ChunkedFileSender(controller: loop.master),
      handoverTimeout: const Duration(milliseconds: 800),
    );
    pedro = loop.singer('pedro');
    ana = loop.singer('ana');
    atPedro = ReceivedMessages(pedro);
    atAna = ReceivedMessages(ana);
    await loop.join(pedro, 'pedro', 'Pedro');
    await loop.join(ana, 'ana', 'Ana');
    expect((await host.setSong(song)).isSuccess, isTrue);
    await ready(pedro, atPedro);
    await ready(ana, atAna);
    await until(() => host.canReceiveMaster(pedroId));
  });

  tearDown(() async {
    await atPedro.cancel();
    await atAna.cancel();
    host.dispose();
    await loop.close();
    await engine.close();
    await deleteSoon(tmp);
  });

  test('someone still loading the song cannot receive the room (CTL-31)',
      () async {
    final caio = loop.singer('caio');
    await loop.join(caio, 'caio', 'Caio');
    const caioId = ParticipantId('caio');
    await until(() => host.current.people.any((p) => p.id == caioId));

    expect(host.canReceiveMaster(caioId), isFalse);
    expect(code(await host.handOver(caioId)), 'room.handover-not-eligible');
    expect(host.canReceiveMaster(pedroId), isTrue);
    expect(host.current.handingOverTo, isNull);
  });

  // Added in the phase 5 review: the "no song" half of CTL-31 had no test.
  test('without a song anyone connected can receive the room (CTL-31)',
      () async {
    final caio = loop.singer('caio');
    await loop.join(caio, 'caio', 'Caio');
    const caioId = ParticipantId('caio');
    await until(() => host.current.people.any((p) => p.id == caioId));
    expect(host.canReceiveMaster(caioId), isFalse, reason: 'still loading');

    expect((await host.setSong(null)).isSuccess, isTrue);

    expect(host.canReceiveMaster(caioId), isTrue);
    expect(host.canReceiveMaster(pedroId), isTrue);
  });

  test('someone offline cannot receive the room', () async {
    loop.proxies['ana']!.cut();
    await until(() =>
        host.current.people.firstWhere((p) => p.id == anaId).status ==
        PersonStatus.offline);

    expect(code(await host.handOver(anaId)), 'room.handover-not-eligible');
  });

  test('every control is refused while the room is being passed (CTL-38)',
      () async {
    final passing = host.handOver(pedroId);
    await until(() => host.current.handingOverTo == 'Pedro');

    expect(code(host.start()), 'room.handing-over');
    expect(code(host.pause()), 'room.handing-over');
    expect(code(host.markLoopStart()), 'room.handing-over');
    expect(code(host.markLoopEnd()), 'room.handing-over');
    expect(code(host.clearLoop()), 'room.handing-over');
    expect(code(host.toggleMetronome()), 'room.handing-over');
    expect(code(await host.setSong(null)), 'room.handing-over');
    expect(code(await host.handOver(anaId)), 'room.handing-over');
    expect(host.current.state.metronomeOn, isFalse);
    expect(host.current.song, song);
    await passing;
  });

  test(
      'no answer in time: still the master, everyone connected, the chosen '
      'person told to cancel (CTL-39)', () async {
    final result = await host.handOver(pedroId);

    expect(code(result), 'room.handover-failed');
    expect(host.current.handingOverTo, isNull);
    await atPedro.next<HandoverCancelledMessage>();
    expect(loop.atMaster('pedro')?.state, ParticipantState.connected);
    expect(loop.atMaster('ana')?.state, ParticipantState.connected);
    expect(atAna.of<MasterChangedMessage>(), isEmpty);
    expect(code(host.start()), isNull, reason: 'controls unlocked');
  });

  test('an "accepted" after the timeout gets a cancel', () async {
    await host.handOver(pedroId);
    await atPedro.next<HandoverCancelledMessage>();

    await pedro.sendEnvelope(const HandoverAcceptedMessage().encode());

    await atPedro.next<HandoverCancelledMessage>(count: 2);
    expect(host.current.handingOverTo, isNull);
    expect(atAna.of<MasterChangedMessage>(), isEmpty);
  });

  test('the chosen person refusing cancels at once', () async {
    final passing = host.handOver(pedroId);
    await atPedro.next<HandoverOfferMessage>();

    await pedro.sendEnvelope(const HandoverCancelledMessage().encode());

    final stopwatch = Stopwatch()..start();
    expect(code(await passing), 'room.handover-failed');
    expect(stopwatch.elapsedMilliseconds, lessThan(700));
    expect(host.current.handingOverTo, isNull);
  });

  test('the chosen person leaving cancels at once', () async {
    final passing = host.handOver(pedroId);
    await atPedro.next<HandoverOfferMessage>();

    await pedro.sendEnvelope(const LeaveRoomMessage().encode());

    expect(code(await passing), 'room.handover-failed');
    expect(loop.atMaster('ana')?.state, ParticipantState.connected);
  });

  // Verifier follow-up (G-D): every other test passes a short deadline, so
  // only this one sees the real 10 s.
  test(
      'by default the chosen person has 10 s: nothing fails at 9.9 s, it is '
      'cancelled at 10 s (CTL-39)', () async {
    host.dispose();
    host = RehearsalHost(
      controller: loop.master,
      engine: engine,
      sender: ChunkedFileSender(controller: loop.master),
    );
    await until(() => host.canReceiveMaster(pedroId));

    final stopwatch = Stopwatch()..start();
    var done = false;
    final passing = host.handOver(pedroId);
    unawaited(passing.whenComplete(() => done = true));
    await atPedro.next<HandoverOfferMessage>();
    await Future<void>.delayed(
        const Duration(milliseconds: 9900) - stopwatch.elapsed);

    expect(done, isFalse, reason: 'cancelled before 10 s');
    expect(host.current.handingOverTo, 'Pedro');

    expect(code(await passing), 'room.handover-failed');
    expect(stopwatch.elapsedMilliseconds, lessThan(11500));
    expect(host.current.handingOverTo, isNull);
    await atPedro.next<HandoverCancelledMessage>();
    expect(loop.atMaster('pedro')?.state, ParticipantState.connected);
  }, timeout: const Timeout(Duration(seconds: 30)));

  group('accepted', () {
    late RoomSessionController caio;
    late Future<Result<Unit, RoomFailure>> joining;
    final handovers = <HostHandover>[];
    late HandoverOffer offer;
    late Uint8List anaKey;

    Future<Result<Unit, RoomFailure>> passToPedro() async {
      handovers.clear();
      host.handovers.listen(handovers.add);
      final caioBus = RoomBus()..announce(loop.room);
      addTearDown(caioBus.close);
      caio = RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(caioBus),
        handshakeService: HandshakeService(),
        selfDeviceId: const DeviceId('caio'),
      );
      addTearDown(caio.dispose);
      final found = await caio.discoverRooms().firstWhere((r) => r.available);
      joining = caio
          .requestJoin(found.id, loop.master.roomCode!, displayName: 'Caio')
          .then((r) => r.when(
              success: (_) => const Result.success(Unit()),
              failure: (f) => Result.failure(RoomFailure(code: f.code))));
      await until(() =>
          loop.atMaster('caio')?.state == ParticipantState.pendingApproval);
      final passing = host.handOver(pedroId,
          myName: 'Marina', myNaipe: const NaipeKey(Naipe.tenor));
      final sealed = (await atPedro.next<HandoverOfferMessage>()).sealed;
      offer = (await RoomHandover.open(pedro, sealed))
          .when(success: (o) => o, failure: (f) => fail(f.code));
      anaKey = ana.debugSessionKey!;
      await pedro.sendEnvelope(const HandoverAcceptedMessage().encode());
      return passing;
    }

    test('each other person gets MasterChanged with its own nonce (CTL-35)',
        () async {
      expect(code(await passToPedro()), isNull);

      final changed = await atAna.next<MasterChangedMessage>();
      expect(changed.newMasterDeviceId, 'pedro');
      expect(changed.newMasterName, 'Pedro');
      expect(changed.generation, 1);
      expect(changed.nonce.length, HandoverSecrets.handoverNonceLength);
      expect(atPedro.of<MasterChangedMessage>(), isEmpty);

      expect(offer.people.single.deviceId, 'ana');
      expect(offer.people.single.key,
          HandoverSecrets.personKey(anaKey, changed.nonce, 'pedro'));
      expect(offer.formerMaster.name, 'Marina');
      expect(offer.formerMaster.naipe, const NaipeKey(Naipe.tenor));
    });

    test(
        'pending requests are refused, the room stops announcing and the '
        'swap is reported (CTL-34, CTL-41)', () async {
      final watcher = <DiscoveredRoom>[];
      final watching = loop.master.discoverRooms().listen(watcher.add);
      addTearDown(watching.cancel);

      expect(code(await passToPedro()), isNull);

      expect(code(await joining.timeout(const Duration(seconds: 5))),
          'session.master-changed');
      await until(() => watcher.any((r) => !r.available));
      await until(() => handovers.isNotEmpty);
      final done = handovers.single;
      expect(done.roomId, loop.room.id);
      expect(done.newMasterId, pedroId);
      expect(done.newMasterName, 'Pedro');
      expect(done.generation, 1);
      expect(done.song, song);
      expect(done.manifest?.songId, song.id);
      expect(done.state.songId, song.id);
      expect(done.formerMasterKey, offer.formerMaster.key);
      expect(code(host.start()), 'room.handing-over',
          reason: 'this device is no longer the master');
    });
  });

  test(
      'another singer answering or sending handover messages changes '
      'nothing (CTL-42)', () async {
    final passing = host.handOver(pedroId);
    await atPedro.next<HandoverOfferMessage>();

    await ana.sendEnvelope(const HandoverAcceptedMessage().encode());
    await ana.sendEnvelope(const HandoverCancelledMessage().encode());
    await ana.sendEnvelope(MasterChangedMessage(
      newMasterDeviceId: 'ana',
      newMasterName: 'Ana',
      generation: 7,
      nonce: Uint8List(HandoverSecrets.handoverNonceLength),
    ).encode());
    await ana.sendEnvelope(HandoverOfferMessage(Uint8List(40)).encode());
    await atAna.next<HandoverCancelledMessage>();

    expect(host.current.handingOverTo, 'Pedro', reason: 'still waiting');
    await pedro.sendEnvelope(const HandoverAcceptedMessage().encode());
    expect(code(await passing), isNull);
    expect(
        (await atAna.next<MasterChangedMessage>()).newMasterDeviceId, 'pedro');
  });
}
