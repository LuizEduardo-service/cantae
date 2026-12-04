import 'dart:io';

import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/audio_playback_engine_provider.dart';
import 'package:cantae/presentation/providers/click_track_builder_provider.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_click_track_builder.dart';
import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;

// Failure modes (REH-01, REH-54, REH-56):
// - the master's room has no rehearsal, or one without the chosen song;
// - the singer's rehearsal starts listening after the handshake, so the
//   song data sent right after it is lost and the singer waits forever;
// - a refused or cancelled join leaves a rehearsal running;
// - closing the room leaves the rehearsal alive (timers, streams) or the
//   audio playing, or the singers never hear the room ended;
// - the app's providers build the room without a rehearsal.
// - (CTL-16, CTL-19) the app's rehearsals load no click, so the room
//   metronome is never heard.
class _Device {
  _Device(RoomBus bus, String id, Directory tmp)
      : discovery = InMemoryRoomDiscovery(bus),
        engine = RecordingAudioEngine()..durationOnLoad = 120000,
        db = AppDatabase(NativeDatabase.memory()) {
    final root = Directory('${tmp.path}/$id/library/tracks')
      ..createSync(recursive: true);
    notifier = ActiveRoomNotifier(
      newController: (self) => RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: discovery,
        handshakeService: HandshakeService(),
        selfDeviceId: self,
      ),
      profiles: InMemoryLocalProfiles(id),
      rehearsals: RoomRehearsals(
        engine: engine,
        store: ReceivedSongStore(
          songs: DriftSongRepository(db),
          customNaipes: DriftCustomNaipeRepository(db),
        ),
        storageRoot: () async => root,
      ),
    );
  }

  final InMemoryRoomDiscovery discovery;
  final RecordingAudioEngine engine;
  final AppDatabase db;
  late final ActiveRoomNotifier notifier;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RoomBus bus;
  late Directory tmp;
  late Song aveVerum;
  final devices = <_Device>[];

  _Device device(String id) {
    final d = _Device(bus, id, tmp);
    devices.add(d);
    return d;
  }

  setUp(() async {
    bus = RoomBus();
    tmp = await Directory.systemTemp.createTemp('active_room_rehearsal_');
    File track(String name, int size) => File('${tmp.path}/marina/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(size, (i) => (i * 7 + size) % 256));
    aveVerum = Song(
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
    );
  });

  tearDown(() async {
    for (final d in devices) {
      d.notifier.dispose();
      await d.db.close();
      await d.engine.close();
    }
    devices.clear();
    await bus.close();
    // A cancelled transfer may hold its file for a moment (Windows).
    for (var i = 0;; i++) {
      try {
        await tmp.delete(recursive: true);
        break;
      } on FileSystemException {
        if (i == 50) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
  });

  Future<ActiveRoom> host(_Device d, {Song? song}) async =>
      (await d.notifier.host(masterName: 'Marina', song: song))
          .when(success: (r) => r, failure: (f) => fail(f.code));

  Future<DiscoveredRoom> firstRoom(_Device d) async {
    final search = (await d.notifier.search())
        .when(success: (s) => s, failure: (f) => fail(f.code));
    return search
        .firstWhere((r) => r.available)
        .timeout(const Duration(seconds: 5));
  }

  Future<void> approveNext(ActiveRoom master) async {
    final snapshot = await master.controller.snapshots
        .firstWhere((s) => s.participants
            .any((p) => p.state == ParticipantState.pendingApproval))
        .timeout(const Duration(seconds: 5));
    await master.controller.approve(snapshot.participants
        .firstWhere((p) => p.state == ParticipantState.pendingApproval)
        .id);
  }

  Future<ActiveRoom> joined(_Device singer, ActiveRoom master) async {
    final room = await firstRoom(singer);
    final outcome =
        singer.notifier.join(room, master.code!, displayName: 'Ana');
    await approveNext(master);
    expect(
        await outcome.timeout(const Duration(seconds: 5)), JoinOutcome.joined);
    return singer.notifier.state!;
  }

  test('hosting with a song attaches a rehearsal that loads it (REH-01)',
      () async {
    final marina = device('marina');

    final room = await host(marina, song: aveVerum);

    expect(room.songId, 'song-ave-verum');
    expect(room.songName, 'Ave Verum Corpus');
    expect(room.member, isNull);
    final rehearsal = room.host!;
    await until(() => rehearsal.current.localReady,
        reason: 'the master never loaded the song');
    expect(rehearsal.current.song?.id, 'song-ave-verum');
    expect(marina.engine.calls, contains('load:song-ave-verum'));
  });

  test('hosting without a song attaches a rehearsal with no song', () async {
    final room = await host(device('marina'));

    expect(room.songId, isNull);
    expect(room.host, isNotNull);
    expect(room.host!.current.song, isNull);
  });

  test(
      'choosing a song gives it to the rehearsal and keeps its id and name '
      '(REH-14)', () async {
    final marina = device('marina');
    await host(marina);

    final chosen = await marina.notifier.chooseSong(aveVerum);

    expect(chosen.isSuccess, isTrue);
    final room = marina.notifier.state!;
    expect(room.songId, 'song-ave-verum');
    expect(room.songName, 'Ave Verum Corpus');
    expect(room.host!.current.song?.id, 'song-ave-verum');
  });

  test(
      'joining attaches a rehearsal that already hears the song data sent '
      'right after the handshake (REH-01)', () async {
    final marina = device('marina');
    final ana = device('ana');
    final master = await host(marina, song: aveVerum);
    await until(() => master.host!.current.localReady);

    final room = await joined(ana, master);

    expect(room.host, isNull);
    final rehearsal = room.member!;
    await until(() => rehearsal.current.load == MemberLoad.ready,
        reason: 'the song data was lost');
    expect(rehearsal.current.manifest?.songId, 'song-ave-verum');
    expect(ana.engine.calls, contains('load:song-ave-verum'));
  });

  test(
      'joining as Visitante asks the master for that role and follows the '
      'room without loading the song (VIS-03, VIS-40)', () async {
    final marina = device('marina');
    final ana = device('ana');
    final master = await host(marina, song: aveVerum);
    await until(() => master.host!.current.localReady);
    final room = await firstRoom(ana);

    final outcome = ana.notifier.join(room, master.code!,
        displayName: 'Ana', memberRole: MemberRole.visitor);
    final snapshot = await master.controller.snapshots
        .firstWhere((s) => s.participants
            .any((p) => p.state == ParticipantState.pendingApproval))
        .timeout(const Duration(seconds: 5));
    final asked = snapshot.participants
        .firstWhere((p) => p.state == ParticipantState.pendingApproval);
    expect(asked.memberRole, MemberRole.visitor);
    await master.controller.approve(asked.id);
    expect(
        await outcome.timeout(const Duration(seconds: 5)), JoinOutcome.joined);

    final rehearsal = ana.notifier.state!.member!;
    await until(() => rehearsal.current.load == MemberLoad.noAudio,
        reason: 'the Visitante never got the song data');
    expect(rehearsal.current.visitor, isTrue);
    expect(ana.engine.calls, isNot(contains('load:song-ave-verum')));
  });

  test('a refused join leaves no rehearsal running', () async {
    final marina = device('marina');
    final ana = device('ana');
    final master = await host(marina);
    final room = await firstRoom(ana);

    final outcome = ana.notifier.join(room, master.code!, displayName: 'Ana');
    final snapshot = await master.controller.snapshots
        .firstWhere((s) => s.participants
            .any((p) => p.state == ParticipantState.pendingApproval))
        .timeout(const Duration(seconds: 5));
    master.controller.reject(snapshot.participants.first.id);

    expect(await outcome.timeout(const Duration(seconds: 5)),
        isNot(JoinOutcome.joined));
    expect(ana.notifier.state, isNull);
    expect(ana.notifier.pendingMember, isNull);
  });

  test(
      'closing as master ends the room for the singer, stops the audio and '
      'releases the rehearsal (REH-54)', () async {
    final marina = device('marina');
    final ana = device('ana');
    final master = await host(marina, song: aveVerum);
    final singer = await joined(ana, master);
    await until(() => master.host!.current.people.isNotEmpty);
    var hostClosed = false;
    master.host!.view.listen(null, onDone: () => hostClosed = true);

    await marina.notifier.close();

    expect(marina.notifier.state, isNull);
    expect(marina.engine.calls, contains('stop'));
    await until(() => hostClosed, reason: 'the rehearsal was not disposed');
    await until(
        () => singer.member!.current.connection == MemberConnection.ended,
        reason: 'the singer never heard the room ended');
  });

  test(
      'closing as singer tells the master, stops the audio and releases the '
      'rehearsal (REH-56)', () async {
    final marina = device('marina');
    final ana = device('ana');
    final master = await host(marina, song: aveVerum);
    final singer = await joined(ana, master);
    await until(() => master.host!.current.people.isNotEmpty);
    final departures = <String>[];
    master.host!.departures.listen(departures.add);
    var memberClosed = false;
    singer.member!.view.listen(null, onDone: () => memberClosed = true);

    await ana.notifier.close();

    expect(ana.notifier.state, isNull);
    expect(ana.engine.calls, contains('stop'));
    await until(() => memberClosed, reason: 'the rehearsal was not disposed');
    await until(() => departures.contains('Ana'),
        reason: 'the master never heard the singer left');
  });

  test(
      'the app providers attach a rehearsal on the shared engine, with the '
      'library root from its provider', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final engine = RecordingAudioEngine();
    final root = Directory('${tmp.path}/app/library/tracks')
      ..createSync(recursive: true);
    final container = ProviderContainer(overrides: [
      roomDiscoveryProvider.overrideWithValue(InMemoryRoomDiscovery(bus)),
      localProfileRepositoryProvider
          .overrideWithValue(InMemoryLocalProfiles('marina')),
      appDatabaseProvider.overrideWithValue(db),
      audioPlaybackEngineProvider.overrideWithValue(engine),
      libraryStorageRootProvider.overrideWithValue(() async => root),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
      await engine.close();
    });

    final rehearsals = container.read(roomRehearsalsProvider);
    final hosted = await container
        .read(activeRoomProvider.notifier)
        .host(masterName: 'Marina', song: aveVerum);

    expect(rehearsals.engine, same(engine));
    expect(await rehearsals.storageRoot(), same(root));
    final room = hosted.when(success: (r) => r, failure: (f) => fail(f.code));
    await until(() => room.host!.current.localReady);
    expect(engine.calls, contains('load:song-ave-verum'));
  });

  test(
      "the app's rehearsals load the click from its provider with a song "
      'that has a tempo (CTL-16)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final engine = RecordingAudioEngine()..durationOnLoad = 120000;
    final clicks = FakeClickTrackBuilder();
    final root = Directory('${tmp.path}/app/library/tracks')
      ..createSync(recursive: true);
    final container = ProviderContainer(overrides: [
      roomDiscoveryProvider.overrideWithValue(InMemoryRoomDiscovery(bus)),
      localProfileRepositoryProvider
          .overrideWithValue(InMemoryLocalProfiles('marina')),
      appDatabaseProvider.overrideWithValue(db),
      audioPlaybackEngineProvider.overrideWithValue(engine),
      libraryStorageRootProvider.overrideWithValue(() async => root),
      clickTrackBuilderProvider.overrideWithValue(clicks),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
      await engine.close();
    });
    final withTempo = Song(
      id: aveVerum.id,
      name: aveVerum.name,
      author: aveVerum.author,
      tracks: aveVerum.tracks,
      metronomeConfig: const MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
    );

    final hosted = await container
        .read(activeRoomProvider.notifier)
        .host(masterName: 'Marina', song: withTempo);

    final room = hosted.when(success: (r) => r, failure: (f) => fail(f.code));
    await until(() => room.host!.current.localReady);
    expect(clicks.builds.single.config.bpm, 72);
    expect(engine.exemptFromSolo, contains(metronomeTrackId));
    expect(room.host!.current.clickFailed, isFalse);
  });
}
