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
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_click_track_builder.dart';
import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, singer side of the room preparation (REH-02, REH-03,
// REH-04, REH-09, REH-10, REH-34, REH-66, REH-67):
// - a track whose file is already on the device is downloaded again, or
//   two tracks with the same file are both requested;
// - a track request goes out before its reception listens, so the first
//   chunks are lost and the song never loads;
// - the song is loaded or reported ready with a track missing or with a
//   wrong hash;
// - the received song does not show in the library;
// - a wrong hash leaves the singer waiting forever instead of failing,
//   and "Tentar de novo" downloads everything again;
// - song data invalid or older than the current one is used;
// - a song change in the middle of a transfer leaves `.partial` files
//   behind, or the old transfer keeps writing them;
// - the naipe chosen never reaches the master.
//
// Failure modes, following the room (REH-20, REH-22, REH-24, REH-27,
// REH-40, REH-41):
// - the singer's engine starts at another instant or position than the
//   master's, or pause / continue leave them apart;
// - the probe answer carries the wrong clock, so the master cannot shift
//   the state into the singer's clock;
// - silence from the master is never shown, or is shown before 5 s, or
//   "Conexão fraca" stays after the master is heard again.
//
// Failure modes, away from the room (REH-45, REH-46, REH-49, REH-50,
// REH-55, REH-56, REH-68, REH-72):
// - a drop stops or pauses the singer's audio;
// - the singer gives up after one attempt, never counts the attempts, or
//   "Reconectar agora" waits for the next scheduled one;
// - after the return the singer keeps playing although the master paused
//   during the drop;
// - a paused singer that drops shows as playing;
// - the attempts go on past 2 min, or after the master refused;
// - "room ended" is taken as a drop and the singer tries to return;
// - leaving is not told to the master;
// - a Wi‑Fi drop that leaves the socket open keeps the singer on
//   "Conexão fraca" for ever.
//
// Failure modes, loop and metronome (CTL-10, CTL-12, CTL-16, CTL-19,
// CTL-22, CTL-23):
// - a singer ready while the room loops starts at the unlooped position
//   (past the loop end) or at the loop start instead of the room position;
// - a singer ready with the metronome on has no click in the engine;
// - a click that cannot be prepared keeps the singer from being ready;
// - a loop or metronome state sent by another singer reaches this phone;
// - a loop with one end, an end at or before the start, or an end past the
//   song moves the engine or shows on the screen.
//
// Failure modes, end reason (CTL-29):
// - the singer cannot tell "the master ended" from "closed for
//   inactivity", so the Biblioteca shows the wrong toast;
// - a room closed for inactivity is taken as a drop and the singer tries
//   to return.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tmp;
  late Directory anaRoot;
  late RoomLoopback loop;
  late RecordingAudioEngine masterEngine;
  late RecordingAudioEngine anaEngine;
  late RehearsalHost host;
  late RoomSessionController ana;
  late AppDatabase db;
  late RehearsalMember member;
  late ReceivedMessages atMaster;
  late ReceivedMessages atAna;
  late Song aveVerum;
  late Song ubiCaritas;
  const anaId = ParticipantId('ana');
  int? clock; // null = the real clock
  var anaAhead = 0; // how far Ana's phone clock runs ahead of the master's
  int masterNow() => clock ?? DateTime.now().millisecondsSinceEpoch;
  int anaNow() => masterNow() + anaAhead;

  File trackFile(String name, int size, {int seed = 0}) {
    final random = Random(seed == 0 ? name.hashCode : seed);
    return File('${tmp.path}/master/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(size, (_) => random.nextInt(256)));
  }

  String shaOf(File f) => sha256.convert(f.readAsBytesSync()).toString();

  String contentPath(File f, String extension) =>
      LibraryStoragePaths.trackFilePath(
        root: anaRoot,
        sha256: shaOf(f),
        extension: extension,
      );

  RehearsalMember newMember({
    Duration retryDelay = const Duration(milliseconds: 50),
    ClickTrackBuilder? clickBuilder,
  }) =>
      RehearsalMember(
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
        clickBuilder: clickBuilder,
        nowMs: anaNow,
        watchdogInterval: const Duration(milliseconds: 20),
        retryDelay: retryDelay,
        attemptTimeout: const Duration(milliseconds: 300),
      );

  setUp(() async {
    clock = null;
    anaAhead = 0;
    tmp = await Directory.systemTemp.createTemp('rehearsal_member_');
    anaRoot = Directory('${tmp.path}/ana/library/tracks')
      ..createSync(recursive: true);
    aveVerum = Song(
      id: 'song-ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      tracks: [
        SongTrack(
          id: 't-soprano',
          filePath: trackFile('soprano.mp3', 5000).path,
          naipe: Naipe.soprano,
        ),
        SongTrack(
          id: 't-baixo',
          filePath: trackFile('baixo.mp3', 4000).path,
          naipe: Naipe.bass,
          startDelayMs: 350,
        ),
        // Same bytes as the soprano file: one hash, one download.
        SongTrack(
          id: 't-soprano-2',
          filePath:
              trackFile('soprano-copia.mp3', 5000, seed: 'soprano.mp3'.hashCode)
                  .path,
          naipe: Naipe.soprano,
        ),
      ],
      playbackTrack: SongTrack(
        id: 't-playback',
        filePath: trackFile('playback.mp3', 3000).path,
        naipe: Naipe.soprano,
        isPlayback: true,
      ),
    );
    ubiCaritas = Song(
      id: 'song-ubi-caritas',
      name: 'Ubi Caritas',
      author: 'Maurice Duruflé',
      tracks: [
        SongTrack(
          id: 'u-tenor',
          filePath: trackFile('tenor.mp3', 2000).path,
          naipe: Naipe.tenor,
        ),
      ],
    );

    loop = await RoomLoopback.start();
    masterEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    host = RehearsalHost(
      controller: loop.master,
      engine: masterEngine,
      sender: ChunkedFileSender(
        controller: loop.master,
        chunkSize: 1024,
        ackTimeout: const Duration(milliseconds: 200),
        resumeProbeTimeout: const Duration(milliseconds: 50),
      ),
      nowMs: masterNow,
      probeInterval: const Duration(hours: 1),
    );
    atMaster = ReceivedMessages(loop.master);

    ana = loop.singer('ana');
    atAna = ReceivedMessages(ana);
    db = AppDatabase(NativeDatabase.memory());
    anaEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    member = newMember();
  });

  tearDown(() async {
    member.dispose();
    host.dispose();
    await atMaster.cancel();
    await atAna.cancel();
    await loop.close();
    await db.close();
    await masterEngine.close();
    await anaEngine.close();
    await tmp.delete(recursive: true);
  });

  RehearsalPerson? anaRow() =>
      host.current.people.where((p) => p.id == anaId).firstOrNull;

  Future<void> anaReady() =>
      until(() => member.current.load == MemberLoad.ready,
          reason: 'Ana never got ready');

  List<List<String>> requests() =>
      [for (final r in atMaster.of<TrackRequestMessage>()) r.trackIds];

  test(
      'the first room downloads every file once, keeps the song in the '
      'library, loads it and tells the master it is ready (REH-02, REH-03, '
      'REH-04)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');

    await anaReady();
    final ready = await atMaster.next<ReadyMessage>();

    expect(requests(), [
      ['t-soprano', 't-baixo', 't-playback'],
    ]);
    expect(ready.songId, 'song-ave-verum');
    expect(ready.songRevision, host.current.state.songRevision);
    await until(() => anaRow()?.status == PersonStatus.ready);

    final loaded = anaEngine.loadedSong!;
    expect(anaEngine.calls.first, 'load:song-ave-verum');
    final soprano = File(aveVerum.tracks[0].filePath);
    final byId = {for (final t in loaded.tracks) t.id: t};
    expect(byId['t-soprano']!.filePath, contentPath(soprano, 'mp3'));
    expect(byId['t-soprano-2']!.filePath, contentPath(soprano, 'mp3'));
    expect(byId['t-baixo']!.startDelayMs, 350);
    for (final track in [...loaded.tracks, loaded.playbackTrack!]) {
      final original = [...aveVerum.tracks, aveVerum.playbackTrack!]
          .firstWhere((t) => t.id == track.id);
      expect(shaOf(File(track.filePath)), shaOf(File(original.filePath)),
          reason: track.id);
    }

    final library = await DriftSongRepository(db).getAll();
    final songs = library.when(success: (s) => s, failure: (_) => <Song>[]);
    expect(songs.map((s) => (s.id, s.origin)),
        [('song-ave-verum', SongOrigin.received)]);
  });

  test(
      'files already on the device (an earlier room) transfer no byte '
      '(REH-02)', () async {
    for (final track in [...aveVerum.tracks, aveVerum.playbackTrack!]) {
      final file = File(track.filePath);
      file.copySync(contentPath(file, 'mp3'));
    }
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');

    await anaReady();
    await atMaster.next<ReadyMessage>();

    expect(atAna.of<TransferBeginMessage>(), isEmpty);
    expect(atAna.of<ChunkDataMessage>(), isEmpty);
    expect(requests().expand((ids) => ids), isEmpty);
  });

  test(
      'a wrong hash fails the load; "Tentar de novo" asks only for the '
      'missing track (REH-09, REH-10)', () async {
    await host.setSong(aveVerum);
    final baixo = File(aveVerum.tracks[1].filePath);
    final good = baixo.readAsBytesSync();
    // The file changes after the master sent its hash.
    baixo.writeAsBytesSync(List.filled(good.length, 7));
    await loop.join(ana, 'ana', 'Ana');

    final failed = await atMaster.next<LoadFailedMessage>();
    expect(failed.reasonCode, 'transfer.hash-mismatch');
    expect(member.current.load, MemberLoad.failed);
    expect(member.current.failureCode, 'transfer.hash-mismatch');
    await until(() => anaRow()?.status == PersonStatus.failed);
    expect(requests().first, ['t-soprano', 't-baixo', 't-playback']);
    expect(requests().skip(1), everyElement(['t-baixo']),
        reason: 'new attempts ask only for the wrong track');
    expect(requests().length, greaterThan(1), reason: 'REH-09 new attempts');

    baixo.writeAsBytesSync(good);
    final before = requests().length;
    await member.retryLoad();
    await anaReady();

    expect(requests().skip(before), [
      ['t-baixo'],
    ]);
    await atMaster.next<ReadyMessage>();
  });

  test(
      'a song change in the middle of a transfer deletes the partial files '
      'and prepares the new song (REH-66)', () async {
    final big = Song(
      id: 'song-jesus-alegria',
      name: 'Jesus, Alegria dos Homens',
      author: 'J. S. Bach',
      tracks: [
        SongTrack(
          id: 'b-coro',
          filePath: trackFile('coro.mp3', 3 * 1024 * 1024).path,
          naipe: Naipe.soprano,
        ),
      ],
    );
    await host.setSong(big);
    await loop.join(ana, 'ana', 'Ana');
    final partial =
        File('${anaRoot.path}${Platform.pathSeparator}b-coro.partial');
    await until(() => partial.existsSync(), reason: 'transfer never began');

    await host.setSong(ubiCaritas);
    await until(() => member.current.manifest?.songId == 'song-ubi-caritas');
    await until(() => !partial.existsSync(), reason: 'partial kept');
    await anaReady();

    expect(member.current.song?.id, 'song-ubi-caritas');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(partial.existsSync(), isFalse, reason: 'old transfer wrote again');
  });

  test('song data older or invalid is not used (REH-67)', () async {
    await host.setSong(aveVerum);
    await host.setSong(ubiCaritas);
    await loop.join(ana, 'ana', 'Ana');
    await anaReady();
    final current = member.current.manifest!;

    await loop.master.sendEnvelopeTo(
      anaId,
      SongManifestMessage(RoomSongManifest(
        songId: 'song-ave-verum',
        songRevision: current.songRevision - 1,
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        version: '',
        tracks: const [],
        lyrics: const [],
      )).encode(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(member.current.manifest!.songId, 'song-ubi-caritas');
    expect(member.current.load, MemberLoad.ready);

    await loop.master.sendEnvelopeTo(
      anaId,
      SongManifestMessage(RoomSongManifest(
        songId: 'song-ave-verum',
        songRevision: current.songRevision + 1,
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        version: '',
        tracks: const [
          ManifestTrack(
            trackId: 'x',
            naipe: Naipe.soprano,
            startDelayMs: 0,
            isPlayback: false,
            sha256: 'not-a-hash',
            sizeBytes: 10,
            extension: 'mp3',
          ),
        ],
        lyrics: const [],
      )).encode(),
    );
    final failed = await atMaster.next<LoadFailedMessage>();
    expect(failed.reasonCode, 'room.manifest-invalid');
    expect(member.current.load, MemberLoad.failed);
  });

  test('the naipe chosen shows on the master (REH-34)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    await anaReady();

    await member.chooseNaipe(const NaipeKey(Naipe.bass));

    await until(() => anaRow()?.naipe == const NaipeKey(Naipe.bass));
  });

  // DIV-14: the singer's division reaches the master's row.
  test('Soprano 2 chosen here shows as Soprano 2 on the master', () async {
    final divided = Song(
      id: 'song-divided',
      name: 'Ave Maria',
      author: 'Arcadelt',
      tracks: [
        SongTrack(
          id: 't-s1',
          filePath: trackFile('s1.mp3', 3000).path,
          naipe: Naipe.soprano,
          division: 1,
        ),
        SongTrack(
          id: 't-s2',
          filePath: trackFile('s2.mp3', 3000).path,
          naipe: Naipe.soprano,
          division: 2,
        ),
      ],
    );
    await host.setSong(divided);
    await loop.join(ana, 'ana', 'Ana');
    await anaReady();

    await member.chooseNaipe(const NaipeKey(Naipe.soprano, division: 2));

    await until(
        () => anaRow()?.naipe == const NaipeKey(Naipe.soprano, division: 2));
  });

  group('following the room', () {
    test(
        'start, pause and continue put both engines on the same instant and '
        'position, in each phone clock (REH-20, REH-22, REH-24)', () async {
      const start0 = 5000000;
      clock = start0;
      anaAhead = 7000;
      host.dispose();
      host = RehearsalHost(
        controller: loop.master,
        engine: masterEngine,
        sender: ChunkedFileSender(controller: loop.master),
        nowMs: masterNow,
        probeInterval: const Duration(milliseconds: 50),
      );
      await host.setSong(ubiCaritas);
      await loop.join(ana, 'ana', 'Ana');
      await anaReady();
      await until(() => anaRow()?.status == PersonStatus.ready);
      await until(() => anaRow()!.latencyMs != null, reason: 'no probe reply');
      // The stopped state answering her "ready" is applied asynchronously;
      // under load its pause/seek could land inside the first step.
      await until(() => anaEngine.calls.contains('seekAllTo:0'),
          reason: 'stopped state never applied');

      Future<void> step(String name, void Function() act, String last) async {
        masterEngine.clear();
        anaEngine.clear();
        act();
        await until(() => masterEngine.calls.contains(last));
        final anaLast = last.startsWith('playAt:')
            ? 'playAt:${int.parse(last.substring(7)) + anaAhead}'
            : last;
        await until(() => anaEngine.calls.contains(anaLast),
            reason: 'Ana: $anaLast');
        // Artifact: both engines, side by side.
        // ignore: avoid_print
        print('[rehearsal-member] $name master=${masterEngine.calls} '
            'ana=${anaEngine.calls}');
      }

      await step('start', () => host.start(), 'playAt:${start0 + 2000}');
      expect(masterEngine.calls, ['seekAllTo:0', 'playAt:${start0 + 2000}']);
      expect(anaEngine.calls, ['seekAllTo:0', 'playAt:${start0 + 9000}']);
      expect(member.current.state?.phase, host.current.state.phase);

      clock = start0 + 2000 + 5000;
      await step('pause', () => host.pause(), 'seekAllTo:5000');
      expect(masterEngine.calls, ['pause', 'seekAllTo:5000']);
      expect(anaEngine.calls, ['pause', 'seekAllTo:5000']);
      expect(member.current.state?.anchorPositionMs, 5000);

      clock = clock! + 20000;
      final at = clock! + 2000;
      await step('continue', () => host.start(), 'playAt:$at');
      expect(masterEngine.calls, ['seekAllTo:5000', 'playAt:$at']);
      expect(anaEngine.calls, ['seekAllTo:5000', 'playAt:${at + 7000}']);
    });

    test(
        '5 s without a message from the master shows "Conexão fraca"; the '
        'next message brings "Sincronizado" back (REH-40, REH-41)', () async {
      clock = 9000000;
      await host.setSong(ubiCaritas);
      await loop.join(ana, 'ana', 'Ana');
      await anaReady();
      await until(() => anaRow()?.status == PersonStatus.ready);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(member.current.connection, MemberConnection.synced);
      final silentFrom = clock!;

      clock = silentFrom + 4999;
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(member.current.connection, MemberConnection.synced);

      clock = silentFrom + 5000;
      await until(() => member.current.connection == MemberConnection.weak);

      host.start();
      await until(() => member.current.connection == MemberConnection.synced);
    });
  });

  group('away from the room', () {
    const c0 = 7000000;
    late CuttingProxy proxy;

    /// Ana is in the room with Ubi Caritas loaded and ready.
    Future<void> readyInRoom() async {
      clock = c0;
      await host.setSong(ubiCaritas);
      await loop.join(ana, 'ana', 'Ana');
      proxy = loop.proxies['ana']!;
      await anaReady();
      await until(() => anaRow()?.status == PersonStatus.ready);
    }

    /// The network goes away: the connection drops and nothing answers.
    Future<void> dropNetwork() async {
      proxy
        ..blocked = true
        ..cut();
      await until(() => member.current.connection == MemberConnection.offline);
    }

    test(
        'a drop while playing leaves the audio alone and counts the '
        'attempts; a pause during the drop is applied on the return '
        '(REH-45, REH-46, REH-49)', () async {
      await readyInRoom();
      host.start();
      await until(() => anaEngine.calls.contains('playAt:${c0 + 2000}'));
      anaEngine.clear();

      await dropNetwork();
      expect(member.current.attempt, 1);
      await until(() => member.current.attempt >= 2);
      expect(anaEngine.calls, isEmpty, reason: 'the audio keeps playing');
      expect(member.current.state!.phase, RoomPhase.playing);

      clock = c0 + 2000 + 5000;
      host.pause();
      proxy.blocked = false;
      await until(() => member.current.connection == MemberConnection.synced);
      await until(() => anaEngine.calls.contains('seekAllTo:5000'));

      expect(anaEngine.calls, ['pause', 'seekAllTo:5000']);
      expect(member.current.state!.phase, RoomPhase.paused);
      expect(loop.atMaster('ana')!.state, ParticipantState.connected);
    });

    test(
        'back in while the room plays, the singer realigns to the room '
        'position 300 ms ahead (REH-49)', () async {
      await readyInRoom();
      host.start();
      await until(() => anaEngine.calls.contains('playAt:${c0 + 2000}'));

      await dropNetwork();
      anaEngine.clear();
      clock = c0 + 2000 + 5000; // The room is at 5000 ms, still playing.
      proxy.blocked = false;
      await until(() => member.current.connection == MemberConnection.synced);
      await until(() => anaEngine.calls.any((c) => c.startsWith('playAt:')));

      expect(anaEngine.calls, [
        'pause',
        'seekAllTo:${5000 + 300}',
        'playAt:${c0 + 2000 + 5000 + 300}',
      ]);
    });

    test('a paused singer that drops stays paused (REH-68)', () async {
      await readyInRoom();
      host.start();
      clock = c0 + 4000;
      host.pause();
      await until(() => member.current.state?.phase == RoomPhase.paused);
      anaEngine.clear();

      await dropNetwork();

      expect(member.current.state!.phase, RoomPhase.paused);
      expect(anaEngine.calls, isEmpty);
    });

    test('"Reconectar agora" tries at once (REH-46)', () async {
      member.dispose();
      member = newMember(retryDelay: const Duration(hours: 1));
      await readyInRoom();

      await dropNetwork();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(member.current.attempt, 1, reason: 'waiting for the next try');

      await member.reconnectNow();
      await until(() => member.current.attempt == 2);
    });

    test('the attempts stop after 2 min with "rejoinFailed" (REH-50)',
        () async {
      await readyInRoom();
      await dropNetwork();
      final lostAt = clock!;

      clock = lostAt + 120000;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(member.current.connection, MemberConnection.offline);

      clock = lostAt + 120001;
      await until(
          () => member.current.connection == MemberConnection.rejoinFailed);
    });

    test('a return the master refuses ends in "rejoinFailed" (REH-50)',
        () async {
      await readyInRoom();
      await dropNetwork();
      await loop.master.endRoom(); // Ana's place is gone.

      proxy.blocked = false;
      await until(
          () => member.current.connection == MemberConnection.rejoinFailed);
    });

    test('"room ended" stops the audio and no return is tried (REH-55)',
        () async {
      await readyInRoom();
      anaEngine.clear();

      await host.end();
      await until(() => member.current.connection == MemberConnection.ended);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(member.current.connection, MemberConnection.ended);
      expect(anaEngine.calls, contains('stop'));
      expect(member.current.attempt, 0);
    });

    for (final reason in RoomEndReason.values) {
      test(
          'the room ending by ${reason.name} reaches the view and no return '
          'is tried (CTL-29)', () async {
        await readyInRoom();
        expect(member.current.endReason, isNull);

        await host.end(reason: reason);
        await until(() => member.current.connection == MemberConnection.ended);
        await Future<void>.delayed(const Duration(milliseconds: 300));

        expect(member.current.endReason, reason);
        expect(member.current.connection, MemberConnection.ended);
        expect(member.current.attempt, 0);
      });
    }

    test('leaving tells the master and stops the audio (REH-56)', () async {
      final left = <String>[];
      host.departures.listen(left.add);
      await readyInRoom();
      anaEngine.clear();

      await member.leave();
      await until(() => left.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(left, ['Ana']);
      expect(anaEngine.calls, contains('stop'));
      expect(member.current.connection, isNot(MemberConnection.offline));
      expect(loop.atMaster('ana')!.state, ParticipantState.disconnected);
    });

    test(
        '10 s of silence with the socket still open: the singer closes it '
        'and returns (REH-72)', () async {
      await readyInRoom();
      await until(() => member.current.state != null,
          reason: 'the state answering her ready never arrived');
      final seen = <MemberConnection>[];
      member.view.listen((v) {
        if (seen.isEmpty || seen.last != v.connection) seen.add(v.connection);
      });
      anaEngine.clear();
      proxy.stall(); // Wi‑Fi gone, no close on either side.
      final silentFrom = clock!;

      clock = silentFrom + 9999;
      await until(() => member.current.connection == MemberConnection.weak);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(seen, [MemberConnection.weak]);

      clock = silentFrom + 10000;
      await until(() => seen.contains(MemberConnection.synced));

      expect(seen, [
        MemberConnection.weak,
        MemberConnection.offline,
        MemberConnection.synced,
      ]);
      expect(anaEngine.calls.where((c) => c == 'stop'), isEmpty);
      await until(() => anaRow()?.status == PersonStatus.ready);
    });
  });

  group('loop and metronome', () {
    const t0 = 3000000;
    late FakeClickTrackBuilder clicks;

    Song withTempo(Song song) => Song(
          id: song.id,
          name: song.name,
          author: song.author,
          tracks: song.tracks,
          metronomeConfig: const MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
        );

    setUp(() {
      clock = t0;
      clicks = FakeClickTrackBuilder();
    });

    /// Ana joins the room and gets ready; the master answers with the
    /// current state. Her member starts now, as in the app, so the test
    /// clock moved before has no silence to count.
    Future<void> anaInRoom() async {
      member.dispose();
      member = newMember(clickBuilder: clicks);
      await loop.join(ana, 'ana', 'Ana');
      await anaReady();
      await until(() => anaRow()?.status == PersonStatus.ready);
      await until(() => member.current.state != null, reason: 'no state');
    }

    test(
        'a singer ready while the room loops plays inside the loop at the '
        'room position (CTL-10)', () async {
      await host.setSong(ubiCaritas);
      host.start();
      clock = t0 + 2000 + 5000; // 0:05
      host.markLoopStart();
      clock = t0 + 2000 + 15000; // 0:15
      expect(host.markLoopEnd().isSuccess, isTrue);
      final loopAt = clock!;
      clock = loopAt + 3000; // 500 ms breath + 2.5 s into the section

      await anaInRoom();
      // 300 ms ahead: 15000 + 3300 past the anchor → 5000 + (3300 − 500).
      await until(() => anaEngine.calls.contains('playAt:${loopAt + 3300}'),
          reason: 'Ana never played');

      expect(anaEngine.calls,
          containsAllInOrder(['seekAllTo:7800', 'playAt:${loopAt + 3300}']));
      expect(member.current.loopStartMs, 5000);
      expect(member.current.loopEndMs, 15000);
    });

    test(
        'a singer ready with the metronome on has the click in the engine '
        '(CTL-16, CTL-22)', () async {
      await host.setSong(withTempo(ubiCaritas));
      expect(host.toggleMetronome().isSuccess, isTrue);

      await anaInRoom();

      expect(anaEngine.calls, contains('add:$metronomeTrackId'));
      expect(anaEngine.exemptFromSolo, contains(metronomeTrackId));
      expect(clicks.builds.single.config.bpm, 72);
      expect(member.current.metronomeOn, isTrue);
      expect(member.current.clickFailed, isFalse);
    });

    test(
        'a click that cannot be prepared leaves the singer ready, with '
        'clickFailed (CTL-19)', () async {
      clicks.fail = true;
      await host.setSong(withTempo(ubiCaritas));

      await anaInRoom();

      expect(member.current.load, MemberLoad.ready);
      expect(member.current.clickFailed, isTrue);
      expect(anaEngine.calls, isNot(contains('add:$metronomeTrackId')));
      expect(atMaster.of<ReadyMessage>(), isNotEmpty);
    });

    test(
        'a loop or metronome state from another singer never reaches this '
        'phone (CTL-12, CTL-23)', () async {
      await host.setSong(withTempo(ubiCaritas));
      await anaInRoom();
      final before = member.current.state!;
      final bruno = loop.singer('bruno');
      await loop.join(bruno, 'bruno', 'Bruno');
      anaEngine.clear();

      await bruno.sendEnvelope(RoomPlaybackStateMessage(RoomPlaybackState(
        songId: ubiCaritas.id,
        songRevision: before.songRevision,
        phase: RoomPhase.playing,
        anchorPositionMs: 15000,
        anchorEpochMs: t0,
        stateRevision: 999,
        loopStartMs: 5000,
        loopEndMs: 15000,
        metronomeOn: true,
      )).encode());
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(anaEngine.calls, isEmpty);
      expect(member.current.state!.stateRevision, before.stateRevision);
      expect(member.current.loopStartMs, isNull);
      expect(member.current.metronomeOn, isFalse);
      expect(host.current.state.hasLoop, isFalse);
      expect(host.current.state.metronomeOn, isFalse);
    });

    test(
        'a loop with an end at the start or past the song changes nothing '
        '(CTL-12)', () async {
      await host.setSong(ubiCaritas);
      await anaInRoom();
      final before = member.current.state!;
      anaEngine.clear();

      RoomPlaybackState looped(int revision, int start, int end) =>
          RoomPlaybackState(
            songId: ubiCaritas.id,
            songRevision: before.songRevision,
            phase: RoomPhase.playing,
            anchorPositionMs: end,
            anchorEpochMs: t0,
            stateRevision: revision,
            loopStartMs: start,
            loopEndMs: end,
          );

      for (final bad in [
        looped(50, 9000, 9000), // end = start: refused by the decoder
        looped(51, 9000, 4000), // end before start
        looped(52, 170000, 180001), // past the 3:00 song
      ]) {
        await loop.master
            .sendEnvelopeTo(anaId, RoomPlaybackStateMessage(bad).encode());
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(anaEngine.calls, isEmpty);
      expect(member.current.state!.stateRevision, before.stateRevision);
      expect(member.current.loopStartMs, isNull);
    });
  });
}
