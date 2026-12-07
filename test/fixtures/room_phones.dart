import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/rehearsal_providers.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_audio_engine.dart';
import 'room_fakes.dart';
import 'room_loopback.dart';

/// A phone running the app's providers on loopback TCP and an in-memory
/// Wi‑Fi ([bus]), with a [RecordingAudioEngine], an in-memory database, a
/// temporary library and a clock the test sets ([nowMs]; `null` = real).
class RoomPhone {
  RoomPhone._(this.container, this.engine, this._db, this.root);

  final ProviderContainer container;
  final RecordingAudioEngine engine;
  final AppDatabase _db;
  final Directory root;

  /// The clock the screens read (`clockProvider`).
  int? nowMs;

  static Future<RoomPhone> start(
    RoomBus bus,
    String deviceId,
    Directory tmp, {
    RecordingAudioEngine? engine,
    Duration probeInterval = const Duration(hours: 1),
    Duration probeTimeout = const Duration(seconds: 1),
    bool rehearsalClock = false,
    ClickTrackBuilder? clickBuilder,
    Duration? handoverTimeout,
    Duration handoverConfirmTimeout =
        RoomRehearsals.defaultHandoverConfirmTimeout,
    List<Override> overrides = const [],
  }) async {
    final recording =
        engine ?? (RecordingAudioEngine()..durationOnLoad = 178000);
    final db = AppDatabase(NativeDatabase.memory());
    final root = Directory('${tmp.path}/$deviceId/library/tracks')
      ..createSync(recursive: true);
    late final RoomPhone phone;
    int nowMs() => phone.nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final store = ReceivedSongStore(
      songs: DriftSongRepository(db),
      customNaipes: DriftCustomNaipeRepository(db),
    );
    final container = ProviderContainer(overrides: [
      // The phone's library is its in-memory database.
      appDatabaseProvider.overrideWithValue(db),
      roomDiscoveryProvider.overrideWithValue(InMemoryRoomDiscovery(bus)),
      // Already onboarded (profile-privacy T13); rooms get names passed in.
      localProfileRepositoryProvider.overrideWithValue(
        InMemoryLocalProfiles(deviceId, displayName: deviceId),
      ),
      roomRehearsalsProvider.overrideWithValue(rehearsalClock
          ? _ClockedRehearsals(
              engine: recording,
              store: store,
              root: root,
              nowMs: nowMs,
              clickBuilder: clickBuilder,
              probeInterval: probeInterval,
              probeTimeout: probeTimeout,
            )
          : RoomRehearsals(
              engine: recording,
              store: store,
              storageRoot: () async => root,
              clickBuilder: clickBuilder,
              probeInterval: probeInterval,
              probeTimeout: probeTimeout,
              handoverTimeout: handoverTimeout,
              handoverConfirmTimeout: handoverConfirmTimeout,
            )),
      clockProvider.overrideWithValue(() => DateTime.fromMillisecondsSinceEpoch(
          phone.nowMs ?? DateTime.now().millisecondsSinceEpoch)),
      ...overrides,
    ]);
    phone = RoomPhone._(container, recording, db, root);
    return phone;
  }

  ActiveRoomNotifier get rooms => container.read(activeRoomProvider.notifier);
  ActiveRoom? get room => container.read(activeRoomProvider);

  /// Hosts a room as Marina, with [song].
  Future<ActiveRoom> host({Song? song}) async =>
      (await rooms.host(masterName: 'Marina', song: song))
          .when(success: (r) => r, failure: (f) => fail(f.code));

  /// Finds the room [master] hosts, asks to join as [name] in [memberRole]
  /// and has the master approve it ([asVisitor]: as Visitante). Returns
  /// this phone's room.
  Future<ActiveRoom> joinRoom(
    RoomPhone master,
    String name, {
    MemberRole memberRole = MemberRole.singer,
    bool asVisitor = false,
  }) async {
    final search = (await rooms.search())
        .when(success: (s) => s, failure: (f) => fail(f.code));
    final found = await search
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
    final joining = rooms.join(found, master.room!.code!,
        displayName: name, memberRole: memberRole);
    final hosted = master.room!.controller;
    ParticipantSession? pending() => hosted.currentSnapshot?.participants
        .where((p) => p.state == ParticipantState.pendingApproval)
        .firstOrNull;
    await until(() => pending() != null);
    await hosted.approve(pending()!.id, asVisitor: asVisitor);
    expect(
        await joining.timeout(const Duration(seconds: 5)), JoinOutcome.joined);
    await until(() =>
        hosted.currentSnapshot?.participants
            .any((p) => p.state == ParticipantState.connected) ??
        false);
    return room!;
  }

  Future<void> dispose() async {
    container.dispose();
    await _db.close();
    await engine.close();
  }
}

/// [RoomRehearsals] whose host and member read [nowMs] (the phone's test
/// clock) instead of the system clock, so two phones share one clock.
class _ClockedRehearsals extends RoomRehearsals {
  _ClockedRehearsals({
    required super.engine,
    required this.store,
    required this.root,
    required this.nowMs,
    required this.probeInterval,
    required this.probeTimeout,
    this.clickBuilder,
  }) : super(
          store: store,
          storageRoot: () async => root,
          clickBuilder: clickBuilder,
          probeInterval: probeInterval,
          probeTimeout: probeTimeout,
        );

  final ReceivedSongStore store;
  final Directory root;
  final int Function() nowMs;
  final Duration probeInterval;
  final Duration probeTimeout;
  final ClickTrackBuilder? clickBuilder;

  @override
  RehearsalHost host(RoomSessionController controller) => RehearsalHost(
        controller: controller,
        engine: engine,
        sender: ChunkedFileSender(controller: controller),
        clickBuilder: clickBuilder,
        nowMs: nowMs,
        probeInterval: probeInterval,
        probeTimeout: probeTimeout,
      );

  /// The new master after a handover reads the same test clock.
  @override
  RehearsalHost adoptHost(
    RoomSessionController controller, {
    required HandoverOffer offer,
    required RehearsalMemberView from,
  }) =>
      RehearsalHost.adopt(
        controller: controller,
        engine: engine,
        sender: ChunkedFileSender(controller: controller),
        song: from.song,
        manifest: from.manifest,
        state: offer.state,
        people: [...offer.people, offer.formerMaster],
        clickFailed: from.clickFailed,
        clickBuilder: clickBuilder,
        nowMs: nowMs,
        probeInterval: probeInterval,
        probeTimeout: probeTimeout,
      );

  /// The old master after a handover reads the same test clock.
  @override
  RehearsalMember adoptMember(
    RoomSessionController controller,
    Directory root,
    HostHandover handover,
  ) =>
      RehearsalMember.adopt(
        controller: controller,
        engine: engine,
        receiver: ChunkedFileReceiver(
          controller: controller,
          storageRoot: root,
          maxWholeTrackRetries: 0,
        ),
        store: store,
        storageRoot: root,
        song: handover.song,
        manifest: handover.manifest,
        state: handover.state,
        roomId: handover.roomId,
        generation: handover.generation,
        key: handover.formerMasterKey,
        masterName: handover.newMasterName,
        clickFailed: handover.clickFailed,
        clickBuilder: clickBuilder,
        nowMs: nowMs,
      );

  @override
  Future<RehearsalMember> member(
    RoomSessionController controller, {
    MemberRole memberRole = MemberRole.singer,
  }) async =>
      RehearsalMember(
        controller: controller,
        memberRole: memberRole,
        engine: engine,
        receiver: ChunkedFileReceiver(
          controller: controller,
          storageRoot: root,
          maxWholeTrackRetries: 0,
        ),
        store: store,
        storageRoot: root,
        clickBuilder: clickBuilder,
        nowMs: nowMs,
      );
}

/// A singer phone driven by hand: it joins, and answers only what the test
/// tells it to (ready, probes, leave).
class HandSinger {
  HandSinger._(this.id, this.controller)
      : messages = ReceivedMessages(controller);

  final ParticipantId id;
  final RoomSessionController controller;
  final ReceivedMessages messages;
  StreamSubscription<void>? _probes;

  /// Asks the room [master] hosts as [name] in [memberRole] and has it
  /// approved, by [approve] when given.
  static Future<HandSinger> join(
    RoomBus bus,
    ActiveRoom master,
    String name, {
    MemberRole memberRole = MemberRole.singer,
    Future<void> Function(ParticipantId id)? approve,
  }) async {
    final controller = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: DeviceId(name.toLowerCase()),
    );
    final singer = HandSinger._(ParticipantId(name.toLowerCase()), controller);
    final found = await controller
        .discoverRooms()
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
    final joining = controller.requestJoin(found.id, master.code!,
        displayName: name, memberRole: memberRole);
    ParticipantSession? at() => master.controller.currentSnapshot?.participants
        .where((p) => p.id == singer.id)
        .firstOrNull;
    await until(() => at()?.state == ParticipantState.pendingApproval);
    await (approve ?? master.controller.approve)(singer.id);
    expect(
        (await joining.timeout(const Duration(seconds: 5))).isSuccess, isTrue,
        reason: 'join of $name');
    await until(() => at()?.state == ParticipantState.connected);
    return singer;
  }

  Future<void> send(RoomApplicationMessage m) async =>
      controller.sendEnvelope(m.encode());

  /// Waits for the song data and says it is ready.
  Future<void> ready() async {
    final m = (await messages.next<SongManifestMessage>()).manifest;
    await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
  }

  /// Answers every clock probe at once, in the master's clock.
  void answerProbes() {
    _probes = controller.applicationMessages.listen((event) {
      final m = RoomApplicationMessage.tryDecode(event.$2);
      if (m is ClockProbeMessage) {
        unawaited(send(ClockProbeReplyMessage(probeId: m.probeId, t1: m.t0)));
      }
    });
  }

  Future<void> dispose() async {
    await _probes?.cancel();
    await messages.cancel();
    controller.dispose();
  }
}

/// "Ave Verum Corpus" with soprano, tenor and playback files under [tmp],
/// and two lyric lines.
Song aveVerumIn(Directory tmp) {
  File track(String name, int size) {
    final random = Random(name.hashCode);
    return File('${tmp.path}/library/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(size, (_) => random.nextInt(256)));
  }

  return Song(
    id: 'song-ave-verum',
    name: 'Ave Verum Corpus',
    author: 'W. A. Mozart',
    tracks: [
      SongTrack(
        id: 't-soprano',
        filePath: track('soprano.mp3', 3000).path,
        naipe: Naipe.soprano,
      ),
      SongTrack(
        id: 't-tenor',
        filePath: track('tenor.mp3', 2000).path,
        naipe: Naipe.tenor,
      ),
    ],
    playbackTrack: SongTrack(
      id: 't-playback',
      filePath: track('playback.mp3', 1500).path,
      naipe: Naipe.soprano,
      isPlayback: true,
    ),
    lyrics: const [
      LyricLine(text: 'Ave verum corpus', onsetMs: 0, naipe: Naipe.soprano),
      LyricLine(text: 'natum de Maria virgine', onsetMs: 4200),
    ],
  );
}

/// Deletes [dir], waiting for a file a cancelled transfer still holds
/// (Windows).
Future<void> deleteSoon(Directory dir) async {
  for (var i = 0;; i++) {
    try {
      await dir.delete(recursive: true);
      return;
    } on FileSystemException {
      if (i == 50) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }
}
