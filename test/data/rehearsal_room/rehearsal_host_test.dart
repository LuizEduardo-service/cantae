import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_click_track_builder.dart';
import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, master side of the room preparation (REH-01, REH-07,
// REH-08, REH-09, REH-11, REH-14, REH-15, REH-16, REH-17, REH-34, REH-35,
// REH-66, REH-69, REH-70):
// - a person who connects after the song was chosen never gets the song
//   data, or gets it without hashes, sizes, naipes, delays or lyrics;
// - changing the song does not reach the people already in the room, or
//   the room is still announced with the old song name;
// - an empty track request starts a transfer;
// - a track request or a "ready" for a song the master already replaced
//   starts a transfer or marks the person ready;
// - a naipe that is not in the song shows on the person's row;
// - a singer sends master-only messages (song data, room state, clock
//   probe, room ended) and the master changes anything;
// - the master's own track cannot be read and the room still looks ready
//   to start;
// - the ready count does not count the master, or counts a person who is
//   still loading.
//
// Failure modes, playback and probes (REH-18, REH-19, REH-21..REH-26,
// REH-42..REH-44):
// - the state reaches a singer in the master's clock, so a phone whose
//   clock is ahead starts late (or early);
// - the start is anchored less than 2 s ahead, or the master's own engine
//   is scheduled for another instant;
// - pause and continue leave the singer at another position than the
//   master;
// - a person still loading gets the state, or a person who becomes ready
//   while the song plays waits for the next start;
// - the end of the song leaves someone playing or away from 0:00;
// - unanswered probes never mark the connection weak, a slow reply
//   (> 150 ms) does not either, or three good replies do not clear it.
//
// Failure modes, ending and leaving (REH-51, REH-52, REH-54, REH-57):
// - the room closes before the singers hear it ended, so they take it for
//   a drop and try to return;
// - the master's own audio keeps playing after the end;
// - a person who left stays on the list or keeps the slot, or nobody is
//   told who left;
// - a person whose connection dropped vanishes at once (no "sem rede"),
//   still counts as connected, or never leaves the list after 2 min.
//
// Failure modes, loop and metronome (CTL-01, CTL-02, CTL-03, CTL-07,
// CTL-11, CTL-13, CTL-15, CTL-16, CTL-19, CTL-21, CTL-44):
// - marking the loop start already sends something to the singers;
// - the loop end reaches only some ready people, or not the master's own
//   engine;
// - an end at or before the start still sends a loop, or keeps the marked
//   start;
// - "Desligar loop" sends the song back to 0:00 instead of the room
//   position;
// - the metronome toggle changes only the master's phone;
// - a song change keeps the old loop, a marked start, or the old
//   metronome instead of the new song's "ligar ao abrir";
// - the song ends with a start still marked, so the next end marks a loop
//   from a stale position;
// - the song data leaves the tempo out;
// - a click that cannot be prepared makes the master's phone not ready.
//
// Failure modes, room inactivity (CTL-25, CTL-26, CTL-27, CTL-28, CTL-29,
// CTL-30):
// - the warning shows before 25 min, or never;
// - "Manter aberta" or another master action leaves the warning up, or
//   does not restart the 30 min;
// - a room playing a long time closes, or warns;
// - at 30 min the room closes without telling the people why, or the
//   master's audio keeps playing.
void main() {
  late Directory tmp;
  late RoomLoopback loop;
  late RecordingAudioEngine engine;
  late RehearsalHost host;
  late RoomSessionController ana;
  DateTime? masterTime; // null = the real clock
  late ReceivedMessages atAna;
  const anaId = ParticipantId('ana');

  File trackFile(String name, int size) {
    final random = Random(name.hashCode);
    final file = File('${tmp.path}/$name')
      ..writeAsBytesSync(List.generate(size, (_) => random.nextInt(256)));
    return file;
  }

  String shaOf(File f) => sha256.convert(f.readAsBytesSync()).toString();

  late Song aveVerum;
  late Song ubiCaritas;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('rehearsal_host_');
    aveVerum = Song(
      id: 'song-ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: [
        SongTrack(
          id: 't-soprano',
          filePath: trackFile('soprano.mp3', 3000).path,
          naipe: Naipe.soprano,
        ),
        SongTrack(
          id: 't-baixo',
          filePath: trackFile('baixo.m4a', 2000).path,
          naipe: Naipe.bass,
          startDelayMs: 350,
        ),
        SongTrack(
          id: 't-mezzo',
          filePath: trackFile('mezzo.wav', 1500).path,
          naipe: Naipe.custom,
          customNaipe: const CustomNaipe(id: 'cn-1', name: 'Mezzo'),
        ),
      ],
      playbackTrack: SongTrack(
        id: 't-playback',
        filePath: trackFile('playback.mp3', 2500).path,
        naipe: Naipe.soprano,
        isPlayback: true,
      ),
      lyrics: const [
        LyricLine(text: 'Ave verum corpus', onsetMs: 0, naipe: Naipe.soprano),
        LyricLine(text: 'natum de Maria virgine', onsetMs: 4200),
      ],
    );
    ubiCaritas = Song(
      id: 'song-ubi-caritas',
      name: 'Ubi Caritas',
      author: 'Maurice Duruflé',
      tracks: [
        SongTrack(
          id: 'u-tenor',
          filePath: trackFile('tenor.mp3', 1200).path,
          naipe: Naipe.tenor,
        ),
      ],
    );
    masterTime = null;
    loop = await RoomLoopback.start(
      masterNow: () => masterTime ?? DateTime.now(),
      masterTick: const Duration(milliseconds: 50),
    );
    engine = RecordingAudioEngine()..durationOnLoad = 180000;
    host = RehearsalHost(
      controller: loop.master,
      engine: engine,
      sender: ChunkedFileSender(
        controller: loop.master,
        chunkSize: 1024,
        ackTimeout: const Duration(milliseconds: 500),
        resumeProbeTimeout: const Duration(milliseconds: 50),
      ),
    );
    ana = loop.singer('ana');
    atAna = ReceivedMessages(ana);
  });

  tearDown(() async {
    await atAna.cancel();
    host.dispose();
    await loop.close();
    await engine.close();
    await tmp.delete(recursive: true);
  });

  RehearsalPerson? anaRow() =>
      host.current.people.where((p) => p.id == anaId).firstOrNull;

  Future<void> send(RoomApplicationMessage m) async {
    final sent = await ana.sendEnvelope(m.encode());
    expect(sent.isSuccess, isTrue);
  }

  /// Lets messages already on the wire arrive.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  test(
      'a person who connects after the song was chosen gets the song data '
      'with every track, hash, size, naipe, delay and the lyrics (REH-01)',
      () async {
    expect((await host.setSong(aveVerum)).isSuccess, isTrue);

    await loop.join(ana, 'ana', 'Ana');
    final message = await atAna.next<SongManifestMessage>();

    final m = message.manifest;
    expect(m.songId, 'song-ave-verum');
    expect(m.name, 'Ave Verum Corpus');
    expect(m.author, 'W. A. Mozart');
    expect(m.version, 'SATB');
    expect(m.songRevision, host.current.state.songRevision);
    final byId = {for (final t in m.tracks) t.trackId: t};
    expect(byId.keys,
        unorderedEquals(['t-soprano', 't-baixo', 't-mezzo', 't-playback']));
    for (final track in [...aveVerum.tracks, aveVerum.playbackTrack!]) {
      final file = File(track.filePath);
      final sent = byId[track.id]!;
      expect(sent.sha256, shaOf(file), reason: track.id);
      expect(sent.sizeBytes, file.lengthSync(), reason: track.id);
      expect(sent.naipe, track.naipe, reason: track.id);
      expect(sent.startDelayMs, track.startDelayMs, reason: track.id);
      expect(sent.isPlayback, track.isPlayback, reason: track.id);
    }
    expect(byId['t-baixo']!.extension, 'm4a');
    expect(byId['t-mezzo']!.customNaipeName, 'Mezzo');
    expect(byId['t-soprano']!.customNaipeName, isNull);
    expect(m.lyrics.map((l) => (l.text, l.onsetMs, l.naipe)), [
      ('Ave verum corpus', 0, Naipe.soprano),
      ('natum de Maria virgine', 4200, null),
    ]);
  });

  test(
      'changing the song sends the new song data to the people in the room '
      'and announces the new name (REH-14)', () async {
    var hashes = 0;
    host.dispose();
    host = RehearsalHost(
      controller: loop.master,
      engine: engine,
      sender: ChunkedFileSender(controller: loop.master),
      hashFile: (path) async {
        hashes++;
        return sha256.convert(await File(path).readAsBytes()).toString();
      },
    );
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final first = await atAna.next<SongManifestMessage>();

    await host.setSong(ubiCaritas);
    final second = await atAna.next<SongManifestMessage>(count: 2);

    expect(second.manifest.songId, 'song-ubi-caritas');
    expect(
        second.manifest.songRevision, greaterThan(first.manifest.songRevision));
    expect(host.current.song?.id, 'song-ubi-caritas');

    // The same files are not hashed again for a repeated song.
    await host.setSong(aveVerum);
    await atAna.next<SongManifestMessage>(count: 3);
    expect(hashes, 5, reason: '4 tracks of Ave Verum + 1 of Ubi Caritas');
  });

  test('the room is announced with the new song name (REH-14)', () async {
    final announced = <String?>[];
    final sub = loop.master.discoverRooms().listen((r) {
      if (r.available) announced.add(r.songName);
    });
    await host.setSong(aveVerum);
    await host.setSong(ubiCaritas);
    await until(() => announced.contains('Ubi Caritas'));
    await sub.cancel();
    expect(announced.last, 'Ubi Caritas');
  });

  test('a track request gets the requested tracks, and an empty one none',
      () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final m = (await atAna.next<SongManifestMessage>()).manifest;

    await send(TrackRequestMessage(
      songId: m.songId,
      songRevision: m.songRevision,
      trackIds: const [],
    ));
    await settle();
    expect(atAna.of<TransferBeginMessage>(), isEmpty);

    final receiver = ChunkedFileReceiver(
      controller: ana,
      storageRoot: Directory('${tmp.path}/ana'),
      maxWholeTrackRetries: 0,
    );
    final baixo = m.tracks.firstWhere((t) => t.trackId == 't-baixo');
    final done = receiver
        .receiveTrack(
          trackId: baixo.trackId,
          expectedSha256: baixo.sha256,
          totalSizeBytes: baixo.sizeBytes,
          extension: baixo.extension,
        )
        .last;
    await send(TrackRequestMessage(
      songId: m.songId,
      songRevision: m.songRevision,
      trackIds: const ['t-baixo'],
    ));

    final outcome = await done.timeout(const Duration(seconds: 5));
    expect(outcome.phase, TransferPhase.available);
    final path = LibraryStoragePaths.trackFilePath(
      root: Directory('${tmp.path}/ana'),
      sha256: baixo.sha256,
      extension: 'm4a',
    );
    expect(shaOf(File(path)), baixo.sha256);
    expect(atAna.of<TransferBeginMessage>().map((b) => b.trackId), ['t-baixo']);
  });

  test(
      'a track request or a ready for a replaced song is ignored '
      '(REH-66, REH-69)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final old = (await atAna.next<SongManifestMessage>()).manifest;
    await host.setSong(ubiCaritas);
    await atAna.next<SongManifestMessage>(count: 2);

    await send(TrackRequestMessage(
      songId: old.songId,
      songRevision: old.songRevision,
      trackIds: const ['t-soprano'],
    ));
    await send(
        ReadyMessage(songId: old.songId, songRevision: old.songRevision));
    await settle();

    expect(atAna.of<TransferBeginMessage>(), isEmpty);
    expect(anaRow()!.status, PersonStatus.loading);
  });

  test(
      'the same song chosen again: a request or a ready for the old '
      'revision is ignored (REH-67, REH-69)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final old = (await atAna.next<SongManifestMessage>()).manifest;
    await host.setSong(aveVerum);
    final again = (await atAna.next<SongManifestMessage>(count: 2)).manifest;
    expect(again.songId, old.songId);
    expect(again.songRevision, isNot(old.songRevision));

    await send(TrackRequestMessage(
      songId: old.songId,
      songRevision: old.songRevision,
      trackIds: const ['t-soprano'],
    ));
    await send(
        ReadyMessage(songId: old.songId, songRevision: old.songRevision));
    await settle();

    expect(atAna.of<TransferBeginMessage>(), isEmpty);
    expect(anaRow()!.status, PersonStatus.loading);
  });

  test(
      'the rows and the ready count follow loading, ready and failed '
      '(REH-07, REH-08, REH-09)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final m = (await atAna.next<SongManifestMessage>()).manifest;
    await until(() => anaRow() != null);

    expect(anaRow()!.name, 'Ana');
    expect(anaRow()!.status, PersonStatus.loading);
    expect(host.current.localReady, isTrue);
    expect((host.current.readyCount, host.current.totalCount), (1, 2));

    await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
    await until(() => anaRow()!.status == PersonStatus.ready);
    expect((host.current.readyCount, host.current.totalCount), (2, 2));

    await host.setSong(ubiCaritas);
    final next = (await atAna.next<SongManifestMessage>(count: 2)).manifest;
    expect(anaRow()!.status, PersonStatus.loading);
    await send(LoadFailedMessage(
      songId: next.songId,
      songRevision: next.songRevision,
      reasonCode: 'transfer.hash-mismatch',
    ));
    await until(() => anaRow()!.status == PersonStatus.failed);
    expect((host.current.readyCount, host.current.totalCount), (1, 2));
  });

  test(
      'a naipe of the song shows on the row; one outside the song is '
      'ignored (REH-34, REH-35)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    await atAna.next<SongManifestMessage>();
    await until(() => anaRow() != null);

    await send(const NaipeChoiceMessage(
      songId: 'song-ave-verum',
      naipe: Naipe.tenor,
    ));
    await settle();
    expect(anaRow()!.naipe, isNull);

    await send(const NaipeChoiceMessage(
      songId: 'song-ave-verum',
      naipe: Naipe.custom,
      customNaipeName: 'Mezzo',
    ));
    await until(() => anaRow()!.naipe != null);
    expect(anaRow()!.naipe, const NaipeKey(Naipe.custom, customName: 'Mezzo'));

    await send(const NaipeChoiceMessage(
      songId: 'song-ave-verum',
      naipe: Naipe.bass,
    ));
    await until(() => anaRow()!.naipe == const NaipeKey(Naipe.bass));
  });

  test(
      'master-only messages from a singer change nothing on the master '
      '(REH-15)', () async {
    await host.setSong(aveVerum);
    await loop.join(ana, 'ana', 'Ana');
    final m = (await atAna.next<SongManifestMessage>()).manifest;
    await until(() => anaRow() != null);
    final stateBefore = host.current.state;
    engine.clear();

    await send(RoomPlaybackStateMessage(RoomPlaybackState(
      songId: m.songId,
      songRevision: m.songRevision,
      phase: RoomPhase.playing,
      anchorPositionMs: 60000,
      anchorEpochMs: DateTime.now().millisecondsSinceEpoch,
      stateRevision: 999,
    )));
    await send(SongManifestMessage(m));
    await send(const ClockProbeMessage(probeId: 1, t0: 5));
    await send(const RoomEndedMessage());
    await settle();

    expect(engine.calls, isEmpty);
    expect(host.current.state.phase, RoomPhase.stopped);
    expect(host.current.state.stateRevision, stateBefore.stateRevision);
    expect(host.current.song?.id, 'song-ave-verum');
    expect(anaRow()!.status, PersonStatus.loading);
    expect(atAna.of<SongManifestMessage>(), hasLength(1));
  });

  test(
      'without a song the room is not ready; a track the master cannot read '
      'leaves it not ready with localLoadFailed (REH-11, REH-16, REH-70)',
      () async {
    expect(host.current.song, isNull);
    expect(host.current.localReady, isFalse);

    engine.loadError = const FileSystemException('unreadable');
    final result = await host.setSong(aveVerum);

    expect(result.isFailure, isTrue);
    expect(host.current.localLoadFailed, isTrue);
    expect(host.current.localReady, isFalse);
    expect(host.start().isFailure, isTrue, reason: 'Iniciar stays disabled');

    engine.loadError = null;
    await host.setSong(ubiCaritas);
    expect(host.current.localLoadFailed, isFalse);
    expect(host.current.localReady, isTrue, reason: 'REH-17');
  });

  test(
      'the app probes every person every 2 s and counts a miss after 1 s '
      '(REH-42)', () {
    // The tests below pass short intervals; these are the app's values.
    expect(RehearsalHost.defaultProbeInterval, const Duration(seconds: 2));
    expect(RehearsalHost.defaultProbeTimeout, const Duration(seconds: 1));
  });

  group('playback and probes', () {
    const start0 = 1000000;
    var clock = start0;
    StreamSubscription<Object?>? answering;
    var answers = 0;

    void clockedHost({
      Duration probeInterval = const Duration(hours: 1),
      Duration probeTimeout = const Duration(seconds: 1),
      bool realClock = false,
    }) {
      host.dispose();
      host = RehearsalHost(
        controller: loop.master,
        engine: engine,
        sender: ChunkedFileSender(controller: loop.master),
        nowMs: realClock ? null : () => clock,
        probeInterval: probeInterval,
        probeTimeout: probeTimeout,
      );
    }

    /// Ana answers every probe, after [delay], with her clock [anaClock].
    void answerProbes(int Function() anaClock, {Duration? delay}) {
      answering = ana.applicationMessages.listen((event) async {
        final m = RoomApplicationMessage.tryDecode(event.$2);
        if (m is! ClockProbeMessage) return;
        if (delay != null) await Future<void>.delayed(delay);
        answers++;
        await ana.sendEnvelope(
          ClockProbeReplyMessage(probeId: m.probeId, t1: anaClock()).encode(),
        );
      });
    }

    Future<RoomPlaybackState> stateAtAna(int count) async =>
        (await atAna.next<RoomPlaybackStateMessage>(count: count)).state;

    Future<void> engineGot(String call) =>
        until(() => engine.calls.contains(call), reason: 'engine: $call');

    /// Ana joins, gets the song and says she is ready; the answer is the
    /// room state (stopped), state #1 at Ana.
    Future<void> readyAna() async {
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      final m = (await atAna.next<SongManifestMessage>()).manifest;
      await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
      await until(() => anaRow()?.status == PersonStatus.ready);
      final stopped = await stateAtAna(1);
      expect(stopped.phase, RoomPhase.stopped);
    }

    setUp(() {
      clock = start0;
      answers = 0;
      answering = null;
    });

    tearDown(() async => answering?.cancel());

    test(
        'start, pause and continue reach the singer in her own clock, the '
        'start 2 s ahead and the master scheduled for the same instant '
        '(REH-18, REH-19, REH-21, REH-22, REH-23, REH-24)', () async {
      const anaAhead = 7000; // Ana's phone clock runs 7 s ahead.
      clockedHost(probeInterval: const Duration(milliseconds: 50));
      answerProbes(() => clock + anaAhead);
      await readyAna();
      await until(() => anaRow()!.latencyMs != null);
      engine.clear();

      expect(host.start().isSuccess, isTrue);
      final started = await stateAtAna(2);
      await engineGot('playAt:${start0 + 2000}');

      expect(engine.calls, ['seekAllTo:0', 'playAt:${start0 + 2000}']);
      expect(started.phase, RoomPhase.playing);
      expect(started.songId, 'song-ave-verum');
      expect(started.anchorPositionMs, 0);
      expect(started.anchorEpochMs, start0 + 2000 + anaAhead);
      expect(host.current.state.phase, RoomPhase.playing);

      clock = start0 + 2000 + 5000; // 5 s into the song
      engine.clear();
      expect(host.pause().isSuccess, isTrue);
      final paused = await stateAtAna(3);
      await engineGot('seekAllTo:5000');

      expect(engine.calls, ['pause', 'seekAllTo:5000']);
      expect(paused.phase, RoomPhase.paused);
      expect(paused.anchorPositionMs, 5000);
      expect(host.current.state.phase, RoomPhase.paused);
      expect(host.current.state.anchorPositionMs, 5000);

      clock += 30000;
      engine.clear();
      expect(host.start().isSuccess, isTrue);
      final resumed = await stateAtAna(4);
      await engineGot('playAt:${clock + 2000}');

      expect(engine.calls, ['seekAllTo:5000', 'playAt:${clock + 2000}']);
      expect(resumed.phase, RoomPhase.playing);
      expect(resumed.anchorPositionMs, 5000);
      expect(resumed.anchorEpochMs, clock + 2000 + anaAhead);
    });

    test(
        'a person still loading gets no state; once ready while the song '
        'plays she gets the current one (REH-26)', () async {
      clockedHost();
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      final m = (await atAna.next<SongManifestMessage>()).manifest;

      expect(host.start().isSuccess, isTrue, reason: 'REH-17');
      await settle();
      expect(atAna.of<RoomPlaybackStateMessage>(), isEmpty);

      await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
      final current = await stateAtAna(1);

      expect(current.phase, RoomPhase.playing);
      expect(current.anchorPositionMs, 0);
      expect(current.anchorEpochMs, start0 + 2000);
    });

    // Regression (ponytail review, phase 5): the first periodic probe left
    // up to 2 s after the connection, so a singer who already had the song
    // got ready first and received the playing state with offset 0 — off by
    // the whole clock difference until the next state change.
    test(
        'a singer ready before any periodic probe still gets the playing '
        'state in her own clock (REH-18, REH-26)', () async {
      const anaAhead = 7000;
      clockedHost(); // the periodic probe never fires during this test
      answerProbes(() => clock + anaAhead);
      await host.setSong(aveVerum);
      expect(host.start().isSuccess, isTrue);
      await loop.join(ana, 'ana', 'Ana');
      final m = (await atAna.next<SongManifestMessage>()).manifest;

      await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
      final current = await stateAtAna(1);

      expect(current.phase, RoomPhase.playing);
      expect(current.anchorEpochMs, start0 + 2000 + anaAhead);
      expect(answers, greaterThanOrEqualTo(1),
          reason: 'probed as soon as she connected');
    });

    // Regression (bug round, flaky active_room_handover_test): the state of
    // a playing room waits for the first probe to answer or miss. When that
    // probe had already missed before the start, it waited for the next
    // periodic probe instead (up to 3 s with the defaults), so the singer
    // started late, out of the 2 s lead.
    test(
        'a singer whose first probe already went unanswered gets the start '
        'at once, unshifted (REH-18, REH-26)', () async {
      clockedHost(probeTimeout: const Duration(milliseconds: 30));
      await readyAna();
      await settle(); // the probe sent on connection missed by now

      expect(host.start().isSuccess, isTrue);
      final started = await stateAtAna(2);

      expect(started.phase, RoomPhase.playing);
      expect(started.anchorEpochMs, start0 + 2000);
    });

    test('the end of the song stops everyone at 0:00 (REH-25)', () async {
      clockedHost();
      await readyAna();
      host.start();
      await stateAtAna(2);
      await engineGot('playAt:${start0 + 2000}');
      engine.clear();

      engine.emitPosition(180000);
      final ended = await stateAtAna(3);
      await engineGot('seekAllTo:0');

      expect(ended.phase, RoomPhase.stopped);
      expect(ended.anchorPositionMs, 0);
      expect(engine.calls.last, 'seekAllTo:0');
      expect(host.current.state.phase, RoomPhase.stopped);
      expect(host.current.state.anchorPositionMs, 0);
    });

    test(
        '3 probes without an answer make the connection weak; 3 good answers '
        'clear it (REH-42, REH-43, REH-44)', () async {
      clockedHost(
        realClock: true,
        probeInterval: const Duration(milliseconds: 60),
        probeTimeout: const Duration(milliseconds: 30),
      );
      await loop.join(ana, 'ana', 'Ana');
      await until(() => anaRow() != null);
      expect(anaRow()!.weak, isFalse);

      await until(() => anaRow()!.weak);
      expect(atAna.of<ClockProbeMessage>().length, greaterThanOrEqualTo(3));
      expect(
          atAna.of<ClockProbeMessage>().every((p) => p.probeId >= 0), isTrue);

      answerProbes(() => DateTime.now().millisecondsSinceEpoch);
      await until(() => !anaRow()!.weak);
      expect(answers, greaterThanOrEqualTo(3));
      expect(anaRow()!.latencyMs, lessThanOrEqualTo(150));
    });

    test('a reply slower than 150 ms makes the connection weak (REH-43)',
        () async {
      clockedHost(
        realClock: true,
        probeInterval: const Duration(milliseconds: 100),
      );
      answerProbes(
        () => DateTime.now().millisecondsSinceEpoch,
        delay: const Duration(milliseconds: 400),
      );
      await loop.join(ana, 'ana', 'Ana');
      await until(() => anaRow()?.latencyMs != null);

      expect(anaRow()!.latencyMs, greaterThan(150));
      expect(anaRow()!.weak, isTrue);
    });
  });

  group('ending and leaving', () {
    test(
        'ending sends "room ended" before the connection closes and stops '
        'the master audio (REH-54)', () async {
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      await atAna.next<SongManifestMessage>();
      final order = <String>[];
      final subs = [
        ana.applicationMessages.listen((e) {
          if (RoomApplicationMessage.tryDecode(e.$2) is RoomEndedMessage) {
            order.add('ended');
          }
        }),
        ana.masterConnectionLost.listen((_) => order.add('closed')),
      ];
      engine.clear();

      await host.end();
      await until(() => order.length == 2);
      for (final sub in subs) {
        await sub.cancel();
      }

      expect(order, ['ended', 'closed']);
      expect(engine.calls, contains('stop'));
      expect(loop.atMaster('ana')!.state, ParticipantState.disconnected);
    });

    test(
        'a person who leaves is out at once, frees the slot and her name is '
        'announced (REH-57)', () async {
      final left = <String>[];
      final sub = host.departures.listen(left.add);
      await loop.join(ana, 'ana', 'Ana');
      await until(() => anaRow() != null);

      await send(const LeaveRoomMessage());
      await until(() => left.isNotEmpty);
      await sub.cancel();

      expect(left, ['Ana']);
      expect(anaRow(), isNull);
      expect(loop.atMaster('ana')!.state, ParticipantState.disconnected);
      expect(host.current.totalCount, 1);
    });

    test(
        'a drop shows the person as "sem rede", out of the count, and she '
        'leaves the list after 2 min (REH-51, REH-52)', () async {
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      await until(() => anaRow() != null);
      masterTime = DateTime.now();

      loop.proxies['ana']!.cut();
      await until(() => anaRow()?.status == PersonStatus.offline);
      expect(host.current.totalCount, 1);
      expect(loop.atMaster('ana')!.state, ParticipantState.away);

      masterTime = masterTime!.add(const Duration(minutes: 1, seconds: 59));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(anaRow()?.status, PersonStatus.offline, reason: 'within 2 min');

      masterTime = masterTime!.add(const Duration(seconds: 2));
      await until(() => anaRow() == null);
      expect(loop.atMaster('ana')!.state, ParticipantState.disconnected);
    });
  });

  group('loop and metronome', () {
    const start0 = 1000000;
    var clock = start0;
    late FakeClickTrackBuilder clicks;
    StreamSubscription<Object?>? answering;
    const tempo = MetronomeConfig(bpm: 72, beatsPerMeasure: 4);

    Song withTempo(Song song, MetronomeConfig config) => Song(
          id: song.id,
          name: song.name,
          author: song.author,
          tracks: song.tracks,
          metronomeConfig: config,
        );

    setUp(() {
      clock = start0;
      clicks = FakeClickTrackBuilder();
      host.dispose();
      host = RehearsalHost(
        controller: loop.master,
        engine: engine,
        sender: ChunkedFileSender(controller: loop.master),
        clickBuilder: clicks,
        nowMs: () => clock,
        probeInterval: const Duration(hours: 1),
      );
      // Ana's clock equals the master's, so states arrive unshifted.
      answering = ana.applicationMessages.listen((event) async {
        final m = RoomApplicationMessage.tryDecode(event.$2);
        if (m is! ClockProbeMessage) return;
        await ana.sendEnvelope(
          ClockProbeReplyMessage(probeId: m.probeId, t1: clock).encode(),
        );
      });
    });

    tearDown(() async => answering?.cancel());

    Future<RoomPlaybackState> stateAtAna(int count) async =>
        (await atAna.next<RoomPlaybackStateMessage>(count: count)).state;

    /// Ana is ready and the room plays from 0:00 since `start0 + 2000`;
    /// Ana has 2 states. The clock ends 5 s into the song.
    Future<void> playingWithAna(Song song) async {
      await host.setSong(song);
      await loop.join(ana, 'ana', 'Ana');
      final m = (await atAna.next<SongManifestMessage>()).manifest;
      await send(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
      await stateAtAna(1);
      expect(host.start().isSuccess, isTrue);
      await stateAtAna(2);
      clock = start0 + 2000 + 5000;
    }

    test(
        'marking the loop start keeps the room position here and sends '
        'nothing (CTL-01)', () async {
      await playingWithAna(aveVerum);

      expect(host.markLoopStart().isSuccess, isTrue);
      await settle();

      expect(host.current.pendingLoopStartMs, 5000);
      expect(atAna.of<RoomPlaybackStateMessage>(), hasLength(2));
      expect(host.current.state.hasLoop, isFalse);
    });

    test(
        'marking the end sends one state with the loop to the ready person '
        'and plays it here (CTL-02)', () async {
      await playingWithAna(aveVerum);
      host.markLoopStart();
      clock += 10000; // 0:15
      engine.clear();

      expect(host.markLoopEnd().isSuccess, isTrue);
      final looped = await stateAtAna(3);
      await until(() => engine.calls.contains('playAt:${clock + 500}'));
      await settle();

      expect(looped.loopStartMs, 5000);
      expect(looped.loopEndMs, 15000);
      expect(looped.phase, RoomPhase.playing);
      expect(atAna.of<RoomPlaybackStateMessage>(), hasLength(3));
      expect(host.current.pendingLoopStartMs, isNull);
      expect(host.current.state.loopStartMs, 5000);
      expect(host.current.state.loopEndMs, 15000);
      expect(
          engine.calls, ['pause', 'seekAllTo:5000', 'playAt:${clock + 500}']);
    });

    test(
        'an end at the start is refused with room.loop-invalid, sends no loop '
        'and drops the marked start (CTL-03)', () async {
      await playingWithAna(aveVerum);
      host.markLoopStart();

      final result = host.markLoopEnd(); // same instant: end = start
      await settle();

      expect(
        result.when(success: (_) => null, failure: (f) => f.code),
        'room.loop-invalid',
      );
      expect(atAna.of<RoomPlaybackStateMessage>(), hasLength(2));
      expect(host.current.state.hasLoop, isFalse);
      expect(host.current.pendingLoopStartMs, isNull);
    });

    // Verifier follow-up (G-B): the screen never offers it, the host still
    // refuses it.
    test(
        'an end with no marked start is refused with room.no-loop-start and '
        'sends no loop', () async {
      await playingWithAna(aveVerum);
      clock += 10000;

      final result = host.markLoopEnd();
      await settle();

      expect(
        result.when(success: (_) => null, failure: (f) => f.code),
        'room.no-loop-start',
      );
      expect(atAna.of<RoomPlaybackStateMessage>(), hasLength(2));
      expect(host.current.state.hasLoop, isFalse);
      expect(host.current.state.phase, RoomPhase.playing);
    });

    test(
        '"Desligar loop" sends the room continuing from where it is '
        '(CTL-07)', () async {
      await playingWithAna(aveVerum);
      host.markLoopStart();
      clock += 10000;
      host.markLoopEnd(); // loop 0:05–0:15, at the end now
      await stateAtAna(3);
      clock += 3000; // 500 ms breath + 2.5 s into the section

      expect(host.clearLoop().isSuccess, isTrue);
      final cleared = await stateAtAna(4);

      expect(cleared.hasLoop, isFalse);
      expect(cleared.phase, RoomPhase.playing);
      expect(cleared.anchorPositionMs, 7500);
      expect(cleared.anchorEpochMs, clock);
      expect(host.current.state.hasLoop, isFalse);
    });

    test(
        'the metronome button turns the click on and off for everyone '
        '(CTL-15)', () async {
      await playingWithAna(withTempo(aveVerum, tempo));

      expect(host.toggleMetronome().isSuccess, isTrue);
      final on = await stateAtAna(3);
      expect(host.toggleMetronome().isSuccess, isTrue);
      final off = await stateAtAna(4);

      expect(on.metronomeOn, isTrue);
      expect(off.metronomeOn, isFalse);
      expect(host.current.state.metronomeOn, isFalse);
    });

    test(
        'a song change drops the loop and a marked start, and the metronome '
        'follows the new song\'s "ligar ao abrir" (CTL-11, CTL-21)', () async {
      await playingWithAna(aveVerum);
      host.markLoopStart();
      clock += 10000;
      host.markLoopEnd();
      host.markLoopStart();
      host.pause();
      expect(host.current.state.hasLoop, isTrue);
      expect(host.current.pendingLoopStartMs, isNotNull);

      await host.setSong(withTempo(
        ubiCaritas,
        const MetronomeConfig(
            bpm: 60, beatsPerMeasure: 3, enabledByDefault: true),
      ));

      expect(host.current.state.hasLoop, isFalse);
      expect(host.current.pendingLoopStartMs, isNull);
      expect(host.current.state.metronomeOn, isTrue);

      await host.setSong(withTempo(aveVerum, tempo)); // not "ligar ao abrir"
      expect(host.current.state.metronomeOn, isFalse);
      await host.setSong(ubiCaritas); // no tempo
      expect(host.current.state.metronomeOn, isFalse);
    });

    test('the song ending drops a marked loop start (CTL-44)', () async {
      await playingWithAna(aveVerum);
      host.markLoopStart();

      engine.emitPosition(180000);
      final ended = await stateAtAna(3);

      expect(ended.phase, RoomPhase.stopped);
      expect(host.current.pendingLoopStartMs, isNull);
    });

    test('the song data carries the tempo (CTL-13)', () async {
      await host.setSong(withTempo(aveVerum, tempo));
      await loop.join(ana, 'ana', 'Ana');

      final m = (await atAna.next<SongManifestMessage>()).manifest;

      expect(m.tempo?.bpm, 72);
      expect(m.tempo?.beatsPerMeasure, 4);
      expect(m.tempo?.downbeatAccent, isTrue);
    });

    test(
        'the click loads with a song that has a tempo; none without '
        '(CTL-16)', () async {
      await host.setSong(withTempo(aveVerum, tempo));

      expect(engine.calls, contains('add:$metronomeTrackId'));
      expect(engine.volumes[metronomeTrackId], 0);
      expect(host.current.clickFailed, isFalse);

      engine.clear();
      await host.setSong(ubiCaritas);
      expect(engine.calls, isNot(contains('add:$metronomeTrackId')));
      expect(host.current.clickFailed, isFalse);
    });

    test(
        'a click that cannot be prepared keeps the master ready and shows '
        'clickFailed (CTL-19)', () async {
      clicks.fail = true;

      final result = await host.setSong(withTempo(aveVerum, tempo));

      expect(result.isSuccess, isTrue);
      expect(host.current.localReady, isTrue);
      expect(host.current.clickFailed, isTrue);
      expect(host.start().isSuccess, isTrue);
    });
  });

  group('room inactivity', () {
    const t0 = 2000000;
    const minute = 60 * 1000;
    var clock = t0;

    setUp(() {
      clock = t0;
      host.dispose();
      host = RehearsalHost(
        controller: loop.master,
        engine: engine,
        sender: ChunkedFileSender(controller: loop.master),
        nowMs: () => clock,
        // The idle check runs on the probe tick; short here.
        probeInterval: const Duration(milliseconds: 20),
      );
    });

    /// A few probe ticks at the current clock.
    Future<void> ticks() =>
        Future<void>.delayed(const Duration(milliseconds: 120));

    test(
        '25 min without activity shows the warning; 24:59 does not '
        '(CTL-27)', () async {
      clock = t0 + 25 * minute - 1000;
      await ticks();
      expect(host.current.closingSoon, isFalse);

      clock = t0 + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');
    });

    test('"Manter aberta" hides the warning and restarts the 30 min (CTL-28)',
        () async {
      clock = t0 + 25 * minute;
      await until(() => host.current.closingSoon);

      host.noteActivity();
      expect(host.current.closingSoon, isFalse);

      clock = t0 + 25 * minute + 25 * minute - 1000;
      await ticks();
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
    });

    test(
        'a song change, the metronome and start restart the time and hide '
        'the warning (CTL-25, CTL-30)', () async {
      await host.setSong(aveVerum);
      // Pause comes only after playing, which already keeps the room
      // active (CTL-26), so it is not told apart here.
      final actions = <String, void Function()>{
        'song change': () => unawaited(host.setSong(ubiCaritas)),
        'metronome': () => host.toggleMetronome(),
        'start': () => host.start(),
      };
      var lastActionAt = t0;
      for (final action in actions.entries) {
        clock = lastActionAt + 25 * minute;
        await until(() => host.current.closingSoon, reason: action.key);

        action.value();
        lastActionAt = clock;
        await until(() => !host.current.closingSoon, reason: action.key);

        clock = lastActionAt + 24 * minute;
        await ticks();
        expect(host.current.closingSoon, isFalse, reason: action.key);
      }
    });

    // Verifier follow-up (M10): pause, the loop marks and "Passar mestre"
    // each restart the time themselves. While playing every probe tick
    // restarts it too, so each test moves the clock and acts before any
    // tick runs, or acts on a room that is not playing.
    test('pause restarts the time at the pause instant (CTL-25)', () async {
      engine.durationOnLoad = 60 * minute;
      await host.setSong(aveVerum);
      expect(host.start().isSuccess, isTrue);
      await ticks(); // playing: the ticks keep the time at t0

      clock = t0 + 10 * minute; // no tick runs before the pause
      expect(host.pause().isSuccess, isTrue);
      final pausedAt = clock;

      clock = pausedAt + 25 * minute - 1000;
      await ticks();
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
      clock = pausedAt + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');
    });

    test('"Marcar início do loop" restarts the time (CTL-25)', () async {
      engine.durationOnLoad = 60 * minute;
      await host.setSong(aveVerum);
      expect(host.start().isSuccess, isTrue);
      await ticks();

      clock = t0 + 10 * minute; // no tick runs before the mark
      expect(host.markLoopStart().isSuccess, isTrue);
      final markedAt = clock;
      // The song ends before any tick: the room stops with no action.
      engine.emitPosition(60 * minute);
      await until(() => host.current.state.phase == RoomPhase.stopped);

      clock = markedAt + 25 * minute - 1000;
      await ticks();
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
      clock = markedAt + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');
    });

    // A loop end that is set keeps the room playing, and every way out of
    // playing restarts the time on its own; only a paused room shows it.
    test(
        '"Marcar fim do loop" hides the warning and restarts the time '
        '(CTL-25, CTL-30)', () async {
      await host.setSong(aveVerum);
      expect(host.start().isSuccess, isTrue);
      await ticks();
      clock = t0 + 5000;
      expect(host.markLoopStart().isSuccess, isTrue);
      expect(host.pause().isSuccess, isTrue);
      final pausedAt = clock;
      expect(host.current.pendingLoopStartMs, isNotNull);

      clock = pausedAt + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');

      host.markLoopEnd(); // refused paused, but still the master's tap
      final markedAt = clock;
      expect(host.current.closingSoon, isFalse);
      clock = markedAt + 24 * minute;
      await ticks();
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
    });

    test(
        '"Passar mestre" hides the warning and restarts the time, even when '
        'the room stays here (CTL-25, CTL-30)', () async {
      host.dispose();
      host = RehearsalHost(
        controller: loop.master,
        engine: engine,
        sender: ChunkedFileSender(controller: loop.master),
        nowMs: () => clock,
        probeInterval: const Duration(milliseconds: 20),
        handoverTimeout: const Duration(milliseconds: 50),
      );
      await loop.join(ana, 'ana', 'Ana');
      await until(() => host.canReceiveMaster(anaId));
      clock = t0 + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');

      final passing = host.handOver(anaId);
      final triedAt = clock;
      expect(host.current.closingSoon, isFalse);
      expect(
        (await passing).when(success: (_) => null, failure: (f) => f.code),
        'room.handover-failed',
        reason: 'Ana never answers',
      );

      clock = triedAt + 24 * minute;
      await ticks();
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
    });

    // Ponytail review, phase 3: "Desligar loop" is the one loop action that
    // also works paused, where nothing else keeps the room active.
    test(
        '"Desligar loop" on a paused room hides the warning and restarts the '
        'time (CTL-25, CTL-30)', () async {
      await host.setSong(aveVerum);
      host.start();
      await ticks(); // the start is applied before the clock moves
      clock = t0 + 2000 + 5000;
      host.markLoopStart();
      clock = t0 + 2000 + 15000;
      expect(host.markLoopEnd().isSuccess, isTrue);
      expect(host.pause().isSuccess, isTrue);
      final pausedAt = clock;
      expect(host.current.state.hasLoop, isTrue);

      clock = pausedAt + 25 * minute;
      await until(() => host.current.closingSoon, reason: 'no warning');

      expect(host.clearLoop().isSuccess, isTrue);
      expect(host.current.closingSoon, isFalse);
      clock = pausedAt + 25 * minute + 24 * minute;
      await ticks();
      expect(host.current.closingSoon, isFalse);
    });

    test('a room playing for 40 min never warns or closes (CTL-26)', () async {
      engine.durationOnLoad = 50 * minute; // a long piece, still playing
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      expect(host.start().isSuccess, isTrue);

      for (var at = 5; at <= 40; at += 5) {
        clock = t0 + at * minute;
        await ticks();
      }

      expect(host.current.state.phase, RoomPhase.playing);
      expect(host.current.closingSoon, isFalse);
      expect(host.current.endedForInactivity, isFalse);
      expect(atAna.of<RoomEndedMessage>(), isEmpty);
      expect(loop.atMaster('ana')!.state, ParticipantState.connected);
    });

    test(
        '30 min without activity ends the room for everyone, saying why, and '
        'stops the master audio (CTL-29)', () async {
      await host.setSong(aveVerum);
      await loop.join(ana, 'ana', 'Ana');
      await atAna.next<SongManifestMessage>();
      engine.clear();

      clock = t0 + 30 * minute;
      final ended = await atAna.next<RoomEndedMessage>();
      await until(() => engine.calls.contains('stop'));

      expect(ended.reason, RoomEndReason.inactivity);
      expect(host.current.endedForInactivity, isTrue);
      await until(
          () => loop.atMaster('ana')?.state == ParticipantState.disconnected);
    });
  });
}
