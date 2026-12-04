import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, the new master taking over (CTL-34, CTL-35, CTL-48):
// - taking over pauses, seeks or restarts this phone's engine, or the loop
//   stops repeating (or jumps at another instant than before);
// - a returning person gets another song revision, so it downloads and
//   reloads the song, or gets a state with a new revision, so its engine
//   restarts;
// - the people come back without the naipe they chose, or are not listed
//   until they return;
// - the room inherits the old master's idle time and closes early.
// - a room with no song cannot be taken over (CTL-31 lets anyone connected
//   take it), or the new master restarts the song revision, so the
//   returning people drop its next song as an old one.
void main() {
  const now = 1764529200000;
  const loopStart = 10000;
  const loopEnd = 20000;
  const cycle = loopEnd - loopStart + RoomPlaybackState.loopBreathMs;
  const song = Song(
    id: 'song-ave-verum',
    name: 'Ave Verum Corpus',
    author: 'W. A. Mozart',
  );
  const manifest = RoomSongManifest(
    songId: 'song-ave-verum',
    songRevision: 3,
    name: 'Ave Verum Corpus',
    author: 'W. A. Mozart',
    version: '',
    tracks: [],
    lyrics: [],
  );
  const looping = RoomPlaybackState(
    songId: 'song-ave-verum',
    songRevision: 3,
    phase: RoomPhase.playing,
    anchorPositionMs: loopEnd,
    anchorEpochMs: now,
    stateRevision: 12,
    loopStartMs: loopStart,
    loopEndMs: loopEnd,
    metronomeOn: true,
  );
  final anaKey = Uint8List.fromList(List.generate(32, (i) => 5 + i));

  RoomSessionController controllerOf(RoomBus bus, String id) =>
      RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(id),
      );

  testWidgets(
      'taking over a playing loop calls nothing on the engine and the next '
      'jump keeps its instant', (tester) async {
    var clock = now + 3000;
    final bus = RoomBus();
    final controller = controllerOf(bus, 'pedro');
    final engine = RecordingAudioEngine(duration: 178000);
    final host = RehearsalHost.adopt(
      controller: controller,
      engine: engine,
      sender: ChunkedFileSender(controller: controller),
      song: song,
      manifest: manifest,
      state: looping,
      people: const [],
      nowMs: () => clock,
      probeInterval: const Duration(hours: 1),
    );
    await tester.pump();

    expect(engine.calls, isEmpty);
    expect(host.current.state.stateRevision, 12);
    expect(host.current.localReady, isTrue);
    expect(host.current.song, song);

    clock = now + cycle;
    await tester.pump(const Duration(milliseconds: cycle - 3000));

    expect(engine.calls,
        ['pause', 'seekAllTo:$loopStart', 'playAt:${now + cycle + 500}']);
    host.dispose();
    controller.dispose();
    await engine.close();
  });

  group('on loopback', () {
    late RoomBus bus;
    late RoomSessionController pedro;
    late RoomSessionController ana;
    late RecordingAudioEngine engine;
    late RehearsalHost host;
    late ReceivedMessages atAna;
    int? clock; // null = the real clock
    const anaId = ParticipantId('ana');

    Future<void> adopt(RoomPlaybackState state) async {
      final created = await pedro.createRoom(
        masterName: 'Pedro',
        id: const RoomId('room-1'),
        code: '4827',
        generation: 1,
        returning: [
          ReturningPerson(id: anaId, displayName: 'Ana', key: anaKey),
        ],
      );
      expect(created.isSuccess, isTrue);
      host = RehearsalHost.adopt(
        controller: pedro,
        engine: engine,
        sender: ChunkedFileSender(controller: pedro),
        song: song,
        manifest: manifest,
        state: state,
        people: [
          HandoverPerson(
            deviceId: 'ana',
            name: 'Ana',
            naipe: const NaipeKey(Naipe.soprano),
            key: anaKey,
          ),
        ],
        nowMs: () => clock ?? DateTime.now().millisecondsSinceEpoch,
        probeInterval: const Duration(milliseconds: 20),
        probeTimeout: const Duration(milliseconds: 100),
      );
    }

    setUp(() {
      clock = null;
      bus = RoomBus();
      pedro = controllerOf(bus, 'pedro');
      ana = controllerOf(bus, 'ana');
      atAna = ReceivedMessages(ana);
      engine = RecordingAudioEngine(duration: 178000);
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
        'a returning person gets the same song data and, once ready, a state '
        'with the same revision', () async {
      final playing = looping.shiftedBy(
          DateTime.now().millisecondsSinceEpoch - looping.anchorEpochMs);
      await adopt(playing);
      final before = host.current.people.single;
      expect(before.id, anaId);
      expect(before.status, PersonStatus.offline);
      expect(before.naipe, const NaipeKey(Naipe.soprano));

      ana.expectHandover(
          generation: 1, key: anaKey, roomId: const RoomId('room-1'));
      expect((await ana.rejoin()).isSuccess, isTrue);

      final sent = (await atAna.next<SongManifestMessage>()).manifest;
      expect(sent.songId, manifest.songId);
      expect(sent.songRevision, 3);
      await ana.sendEnvelope(
          const ReadyMessage(songId: 'song-ave-verum', songRevision: 3)
              .encode());
      final state = (await atAna.next<RoomPlaybackStateMessage>()).state;
      expect(state.stateRevision, 12);
      expect(state.loopStartMs, loopStart);
      expect(state.metronomeOn, isTrue);
      await until(
          () => host.current.people.single.status == PersonStatus.ready);
      expect(host.current.people.single.naipe, const NaipeKey(Naipe.soprano));
      expect(engine.calls, isEmpty, reason: 'the engine kept playing');
    });

    test(
        'a room with no song is taken over with its revisions: the next song '
        'reaches the returning people (CTL-31)', () async {
      await pedro.createRoom(
        masterName: 'Pedro',
        id: const RoomId('room-1'),
        code: '4827',
        generation: 1,
        returning: [
          ReturningPerson(id: anaId, displayName: 'Ana', key: anaKey),
        ],
      );
      host = RehearsalHost.adopt(
        controller: pedro,
        engine: engine,
        sender: ChunkedFileSender(controller: pedro),
        song: null,
        manifest: null,
        state: const RoomPlaybackState(songRevision: 2, stateRevision: 5),
        people: [HandoverPerson(deviceId: 'ana', name: 'Ana', key: anaKey)],
        probeInterval: const Duration(hours: 1),
      );
      expect(host.current.song, isNull);
      expect(host.current.localReady, isFalse);
      expect(host.current.state.stateRevision, 5);
      expect(host.current.people.single.status, PersonStatus.offline);

      ana.expectHandover(
          generation: 1, key: anaKey, roomId: const RoomId('room-1'));
      expect((await ana.rejoin()).isSuccess, isTrue);
      await until(
          () => host.current.people.single.status != PersonStatus.offline);
      expect((await host.setSong(song)).isSuccess, isTrue);

      final sent = (await atAna.next<SongManifestMessage>()).manifest;
      expect(sent.songId, song.id);
      expect(sent.songRevision, 3);
    });

    test('the inactivity time starts at zero (CTL-48)', () async {
      final t0 = DateTime.now().millisecondsSinceEpoch;
      clock = t0;
      await adopt(looping.copyPaused());

      clock = t0 + const Duration(minutes: 25).inMilliseconds - 1;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(host.current.closingSoon, isFalse);

      clock = t0 + const Duration(minutes: 25).inMilliseconds;
      await until(() => host.current.closingSoon);
    });
  });
}

extension on RoomPlaybackState {
  /// The same room, paused at the loop start: nothing plays, so only the
  /// master's actions count as activity.
  RoomPlaybackState copyPaused() => RoomPlaybackState(
        songId: songId,
        songRevision: songRevision,
        phase: RoomPhase.paused,
        anchorPositionMs: loopStartMs!,
        anchorEpochMs: anchorEpochMs,
        stateRevision: stateRevision,
        loopStartMs: loopStartMs,
        loopEndMs: loopEndMs,
        metronomeOn: metronomeOn,
      );
}
