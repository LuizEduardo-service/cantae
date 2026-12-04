import 'dart:io';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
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

// Failure modes, the old master staying as a singer (CTL-36):
// - becoming a singer pauses, seeks or reloads this phone's engine, or the
//   loop stops repeating (or jumps at another instant);
// - the same song data from the new master starts a download or a reload
//   instead of an immediate "ready";
// - the old master needs the new master's approval to stay, or shows
//   "Sem rede" while it changes side.
// - a room with no song cannot be passed on: the old master has no way to
//   stay as a singer (CTL-31 lets anyone connected take such a room).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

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
  );
  const roomId = RoomId('room-1');
  final marinaKey = Uint8List.fromList(List.generate(32, (i) => 9 * i));

  late Directory tmp;
  late AppDatabase db;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('member_adopt_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  RoomSessionController controllerOf(RoomBus bus, String id) =>
      RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(bus),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(id),
      );

  RehearsalMember adoptOn(
    RoomSessionController controller,
    RecordingAudioEngine engine,
    RoomPlaybackState state, {
    int Function()? nowMs,
  }) =>
      RehearsalMember.adopt(
        controller: controller,
        engine: engine,
        receiver: ChunkedFileReceiver(
          controller: controller,
          storageRoot: tmp,
          maxWholeTrackRetries: 0,
        ),
        store: ReceivedSongStore(
          songs: DriftSongRepository(db),
          customNaipes: DriftCustomNaipeRepository(db),
        ),
        storageRoot: tmp,
        song: song,
        manifest: manifest,
        state: state,
        roomId: roomId,
        generation: 1,
        key: marinaKey,
        masterName: 'Pedro',
        nowMs: nowMs,
        watchdogInterval: const Duration(milliseconds: 20),
        retryDelay: const Duration(milliseconds: 50),
        attemptTimeout: const Duration(milliseconds: 300),
      );

  testWidgets(
      'becoming a singer calls nothing on the engine and the next loop jump '
      'keeps its instant', (tester) async {
    var clock = now + 3000;
    final bus = RoomBus();
    final controller = controllerOf(bus, 'marina');
    final engine = RecordingAudioEngine(duration: 178000);
    final member = adoptOn(controller, engine, looping, nowMs: () => clock);
    await tester.pump();

    expect(engine.calls, isEmpty);
    expect(member.current.load, MemberLoad.ready);
    expect(member.current.state?.stateRevision, 12);
    expect(member.current.masterName, 'Pedro');
    expect(member.current.connection, MemberConnection.synced);

    clock = now + cycle;
    await tester.pump(const Duration(milliseconds: cycle - 3000));

    expect(engine.calls,
        ['pause', 'seekAllTo:$loopStart', 'playAt:${now + cycle + 500}']);
    member.dispose();
    controller.dispose();
    // The return attempt in flight waits for its search to time out.
    await tester.pump(const Duration(seconds: 1));
    await engine.close();
  });

  test(
      'the same song data from the new master answers ready with no reload '
      'and no approval', () async {
    final bus = RoomBus();
    final pedroRoom = controllerOf(bus, 'pedro');
    final marina = controllerOf(bus, 'marina');
    final atPedro = ReceivedMessages(pedroRoom);
    final pedroEngine = RecordingAudioEngine(duration: 178000);
    final marinaEngine = RecordingAudioEngine(duration: 178000);
    final playing = looping.shiftedBy(
        DateTime.now().millisecondsSinceEpoch - looping.anchorEpochMs);
    await pedroRoom.createRoom(
      masterName: 'Pedro',
      id: roomId,
      code: '4827',
      generation: 1,
      returning: [
        ReturningPerson(
          id: const ParticipantId('marina'),
          displayName: 'Marina',
          key: marinaKey,
        ),
      ],
    );
    final host = RehearsalHost.adopt(
      controller: pedroRoom,
      engine: pedroEngine,
      sender: ChunkedFileSender(controller: pedroRoom),
      song: song,
      manifest: manifest,
      state: playing,
      people: [
        HandoverPerson(deviceId: 'marina', name: 'Marina', key: marinaKey),
      ],
      probeInterval: const Duration(hours: 1),
      probeTimeout: const Duration(milliseconds: 100),
    );
    final pending = <ParticipantState?>[];
    pedroRoom.snapshots.listen((s) => pending.addAll(s.participants
        .where((p) => p.state == ParticipantState.pendingApproval)
        .map((p) => p.state)));

    final member = adoptOn(marina, marinaEngine, playing);
    final ready = await atPedro.next<ReadyMessage>();
    await until(() => host.current.people.single.status == PersonStatus.ready);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(ready.songRevision, 3);
    expect(pending, isEmpty, reason: 'no approval asked');
    expect(atPedro.of<TrackRequestMessage>(), isEmpty);
    expect(marinaEngine.calls, isEmpty, reason: 'no load, pause or seek');
    expect(member.current.connection, MemberConnection.synced);
    expect(member.current.load, MemberLoad.ready);

    member.dispose();
    host.dispose();
    await atPedro.cancel();
    pedroRoom.dispose();
    marina.dispose();
    await pedroEngine.close();
    await marinaEngine.close();
    await bus.close();
  });

  test(
      'with no song the old master waits for one and returns to the new '
      'master with no approval (CTL-31, CTL-36)', () async {
    final bus = RoomBus();
    final pedroRoom = controllerOf(bus, 'pedro');
    final marina = controllerOf(bus, 'marina');
    final engine = RecordingAudioEngine();
    await pedroRoom.createRoom(
      masterName: 'Pedro',
      id: roomId,
      code: '4827',
      generation: 1,
      returning: [
        ReturningPerson(
          id: const ParticipantId('marina'),
          displayName: 'Marina',
          key: marinaKey,
        ),
      ],
    );
    final member = RehearsalMember.adopt(
      controller: marina,
      engine: engine,
      receiver: ChunkedFileReceiver(
        controller: marina,
        storageRoot: tmp,
        maxWholeTrackRetries: 0,
      ),
      store: ReceivedSongStore(
        songs: DriftSongRepository(db),
        customNaipes: DriftCustomNaipeRepository(db),
      ),
      storageRoot: tmp,
      song: null,
      manifest: null,
      state: const RoomPlaybackState(songRevision: 2, stateRevision: 5),
      roomId: roomId,
      generation: 1,
      key: marinaKey,
      masterName: 'Pedro',
      watchdogInterval: const Duration(milliseconds: 20),
      retryDelay: const Duration(milliseconds: 50),
      attemptTimeout: const Duration(milliseconds: 300),
    );

    expect(member.current.load, MemberLoad.waiting);
    expect(member.current.masterName, 'Pedro');
    await until(() =>
        pedroRoom.currentSnapshot?.participants.any((p) =>
            p.id == const ParticipantId('marina') &&
            p.state == ParticipantState.connected) ??
        false);
    expect(member.current.connection, MemberConnection.synced);
    expect(engine.calls, isEmpty);

    member.dispose();
    pedroRoom.dispose();
    marina.dispose();
    await engine.close();
    await bus.close();
  });
}
