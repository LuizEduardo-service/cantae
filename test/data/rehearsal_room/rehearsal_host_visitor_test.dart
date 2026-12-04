import 'dart:io';
import 'dart:math';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, master side of a Visitante in the room (VIS-13, VIS-14,
// VIS-15, VIS-20, VIS-40, VIS-41, VIS-42, VIS-45):
// - a person never hears its approved role, or hears it after the song
//   data (the device starts loading as a Cantor);
// - a Visitante without audio never gets the room state (it sends no
//   "ready"), so its header and lyrics stand still;
// - a Cantor still loading gets the state like a Visitante;
// - a forged track request from a Visitante without audio gets track
//   bytes;
// - a forged naipe choice from a Visitante shows on its row;
// - a forged room state or song data from a Visitante changes the room;
// - a forged handover answer from a Visitante makes the master answer;
// - "N de M prontos" counts a Visitante, or "Na sala" leaves it out;
// - the row does not say the person is a Visitante without audio.
void main() {
  late Directory tmp;
  late RoomLoopback loop;
  late RecordingAudioEngine engine;
  late RehearsalHost host;
  late RoomSessionController ana;
  late RoomSessionController pedro;
  late ReceivedMessages atAna;
  late ReceivedMessages atPedro;
  late Song aveVerum;
  const anaId = ParticipantId('ana');
  const pedroId = ParticipantId('pedro');

  File trackFile(String name, int size) {
    final random = Random(name.hashCode);
    return File('${tmp.path}/$name')
      ..writeAsBytesSync(List.generate(size, (_) => random.nextInt(256)));
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('rehearsal_host_visitor_');
    aveVerum = Song(
      id: 'song-ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      tracks: [
        SongTrack(
          id: 't-soprano',
          filePath: trackFile('soprano.mp3', 3000).path,
          naipe: Naipe.soprano,
        ),
        SongTrack(
          id: 't-baixo',
          filePath: trackFile('baixo.mp3', 2000).path,
          naipe: Naipe.bass,
        ),
      ],
    );
    loop = await RoomLoopback.start(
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
    pedro = loop.singer('pedro');
    atAna = ReceivedMessages(ana);
    atPedro = ReceivedMessages(pedro);
  });

  tearDown(() async {
    await atAna.cancel();
    await atPedro.cancel();
    host.dispose();
    await loop.close();
    await engine.close();
    await tmp.delete(recursive: true);
  });

  RehearsalPerson row(ParticipantId id) =>
      host.current.people.firstWhere((p) => p.id == id);

  Future<void> fromAna(RoomApplicationMessage m) async {
    expect((await ana.sendEnvelope(m.encode())).isSuccess, isTrue);
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  Future<void> joinAnaAsVisitante() =>
      loop.join(ana, 'ana', 'Ana', memberRole: MemberRole.visitor);

  test(
      'a Visitante gets its role, then the song data, then the room state '
      'without sending ready (VIS-20)', () async {
    await host.setSong(aveVerum);

    await joinAnaAsVisitante();
    await atAna.next<RoomPlaybackStateMessage>();

    final kinds = atAna.all
        .map((e) => e.$2.runtimeType)
        .where((t) =>
            t == RoomAccessMessage ||
            t == SongManifestMessage ||
            t == RoomPlaybackStateMessage)
        .toList();
    expect(kinds.take(3), [
      RoomAccessMessage,
      SongManifestMessage,
      RoomPlaybackStateMessage,
    ]);
    final access = atAna.of<RoomAccessMessage>().single;
    expect(access.role, MemberRole.visitor);
    expect(access.audio, AudioAccessGrant.none);
    expect(atAna.of<RoomPlaybackStateMessage>().first.state.songId,
        'song-ave-verum');
  });

  test('a Cantor approved as Visitante hears the Visitante role (VIS-12)',
      () async {
    await loop.join(ana, 'ana', 'Ana', asVisitor: true);

    final access = await atAna.next<RoomAccessMessage>();

    expect(access.role, MemberRole.visitor);
    expect(row(anaId).role, MemberRole.visitor);
  });

  test(
      'a Visitante without audio follows start and pause; a Cantor still '
      'loading does not (VIS-20)', () async {
    await host.setSong(aveVerum);
    await joinAnaAsVisitante();
    await loop.join(pedro, 'pedro', 'Pedro');
    await atPedro.next<RoomAccessMessage>();

    expect(host.start().isSuccess, isTrue);
    await until(() => atAna
        .of<RoomPlaybackStateMessage>()
        .any((m) => m.state.phase == RoomPhase.playing));
    expect(host.pause().isSuccess, isTrue);
    await until(() => atAna
        .of<RoomPlaybackStateMessage>()
        .any((m) => m.state.phase == RoomPhase.paused));

    expect(atPedro.of<RoomPlaybackStateMessage>(), isEmpty);
    final access = atPedro.of<RoomAccessMessage>().single;
    expect(access.role, MemberRole.singer);
  });

  test('a new song reaches a Visitante as song data and a stopped state',
      () async {
    await joinAnaAsVisitante();
    await atAna.next<RoomPlaybackStateMessage>();

    await host.setSong(aveVerum);

    await until(() => atAna
        .of<RoomPlaybackStateMessage>()
        .any((m) => m.state.songId == 'song-ave-verum'));
    expect(atAna.of<SongManifestMessage>().single.manifest.songId,
        'song-ave-verum');
  });

  test(
      'a forged track request from a Visitante without audio sends no track '
      'byte (VIS-40, VIS-41)', () async {
    await host.setSong(aveVerum);
    await joinAnaAsVisitante();
    final m = (await atAna.next<SongManifestMessage>()).manifest;

    await fromAna(TrackRequestMessage(
      songId: m.songId,
      songRevision: m.songRevision,
      trackIds: const ['t-soprano', 't-baixo'],
    ));
    await settle();

    expect(atAna.of<TransferBeginMessage>(), isEmpty);
    expect(atAna.of<ChunkDataMessage>(), isEmpty);
  });

  test(
      'a forged naipe, room state, song data or handover answer from a '
      'Visitante changes nothing (VIS-42)', () async {
    await host.setSong(aveVerum);
    await joinAnaAsVisitante();
    await atAna.next<RoomPlaybackStateMessage>();
    final before = host.current.state;

    await fromAna(const NaipeChoiceMessage(
        songId: 'song-ave-verum', naipe: Naipe.soprano));
    await fromAna(RoomPlaybackStateMessage(RoomPlaybackState(
      songId: 'song-ave-verum',
      songRevision: before.songRevision,
      phase: RoomPhase.playing,
      anchorEpochMs: 1,
      stateRevision: before.stateRevision + 5,
      loopStartMs: 0,
      loopEndMs: 1000,
      metronomeOn: true,
    )));
    await fromAna(const HandoverAcceptedMessage());
    await fromAna(const HandoverCancelledMessage());
    await settle();

    expect(row(anaId).naipe, isNull);
    final after = host.current.state;
    expect(after.phase, before.phase);
    expect(after.stateRevision, before.stateRevision);
    expect(after.hasLoop, isFalse);
    expect(after.metronomeOn, before.metronomeOn);
    expect(atAna.of<HandoverCancelledMessage>(), isEmpty);
  });

  test(
      '"N de M prontos" counts only the master and Cantores; "Na sala" '
      'counts everyone (VIS-13, VIS-14, VIS-15)', () async {
    await host.setSong(aveVerum);
    await joinAnaAsVisitante();
    await loop.join(pedro, 'pedro', 'Pedro');
    final m = (await atPedro.next<SongManifestMessage>()).manifest;
    await atAna.next<SongManifestMessage>();

    // Both say ready; only the Cantor counts.
    await fromAna(ReadyMessage(songId: m.songId, songRevision: m.songRevision));
    await pedro.sendEnvelope(
        ReadyMessage(songId: m.songId, songRevision: m.songRevision).encode());
    await until(() => row(pedroId).status == PersonStatus.ready);
    await settle();

    final view = host.current;
    expect(view.readyCount, 2, reason: 'the master and Pedro');
    expect(view.totalCount, 2, reason: 'the master and Pedro');
    expect(view.people, hasLength(2), reason: '"Na sala" lists Ana too');
    expect(row(anaId).role, MemberRole.visitor);
    expect(row(anaId).audio, AudioAccess.none);
    expect(row(pedroId).role, MemberRole.singer);
  });

  // Failure modes, the audio request on the master (VIS-30, VIS-31,
  // VIS-32, VIS-33, VIS-43, VIS-44, Edge Case cancelar × liberar):
  // - a request does not show on the Visitante's row, or the master is not
  //   told who asked;
  // - a repeated request shows twice;
  // - a cancel leaves the row at "pediu áudio";
  // - "Liberar áudio" does not reach the Visitante, or its track request
  //   is still refused;
  // - "Recusar" leaves the request open, or the Visitante never hears it;
  // - a cancel arriving after the grant takes the audio away;
  // - the grant does not count as master activity, or the Visitante's
  //   request does;
  // - the master grants a Cantor, or grants twice.
  group('audio request', () {
    late List<String> asked;

    setUp(() {
      asked = [];
      host.audioRequests.listen(asked.add);
    });

    Future<void> joinAndAsk() async {
      await joinAnaAsVisitante();
      await atAna.next<RoomAccessMessage>();
      await fromAna(const AudioRequestMessage());
      await until(() => row(anaId).audio == AudioAccess.requested);
    }

    test(
        'a request shows on the row and names who asked, once (VIS-31, '
        'VIS-43)', () async {
      await joinAndAsk();

      await fromAna(const AudioRequestMessage());
      await settle();

      expect(row(anaId).audio, AudioAccess.requested);
      expect(asked, ['Ana']);
    });

    test('a cancel puts the row back to no audio (VIS-30)', () async {
      await joinAndAsk();

      await fromAna(const AudioRequestCancelledMessage());

      await until(() => row(anaId).audio == AudioAccess.none);
    });

    // Regression (phase 3 review): "Recusar" tapped as the cancel arrives
    // told the Visitante "não liberou" for a request it had withdrawn.
    test('"Recusar" after the cancel sends nothing', () async {
      await joinAndAsk();
      await fromAna(const AudioRequestCancelledMessage());
      await until(() => row(anaId).audio == AudioAccess.none);

      final refused = host.refuseAudio(anaId);
      await settle();

      expect(refused.when(success: (_) => null, failure: (f) => f.code),
          'room.no-audio-request');
      expect(atAna.of<RoomAccessMessage>().map((m) => m.audio),
          [AudioAccessGrant.none]);
    });

    test(
        '"Liberar áudio" tells the Visitante and its track request is served '
        '(VIS-32)', () async {
      await host.setSong(aveVerum);
      await joinAndAsk();
      final m = (await atAna.next<SongManifestMessage>()).manifest;

      expect(host.grantAudio(anaId).isSuccess, isTrue);

      final access = await atAna.next<RoomAccessMessage>(count: 2);
      expect(access.role, MemberRole.visitor);
      expect(access.audio, AudioAccessGrant.granted);
      expect(row(anaId).audio, AudioAccess.granted);
      final baixo = m.tracks.firstWhere((t) => t.trackId == 't-baixo');
      final done = ChunkedFileReceiver(
        controller: ana,
        storageRoot: Directory('${tmp.path}/ana'),
        maxWholeTrackRetries: 0,
      )
          .receiveTrack(
            trackId: baixo.trackId,
            expectedSha256: baixo.sha256,
            totalSizeBytes: baixo.sizeBytes,
            extension: baixo.extension,
          )
          .last;
      await fromAna(TrackRequestMessage(
        songId: m.songId,
        songRevision: m.songRevision,
        trackIds: const ['t-baixo'],
      ));

      final outcome = await done.timeout(const Duration(seconds: 5));
      expect(outcome.phase, TransferPhase.available);
      expect(
          atAna.of<TransferBeginMessage>().map((b) => b.trackId), ['t-baixo']);
    });

    test('"Recusar" tells the Visitante and the request closes (VIS-33)',
        () async {
      await joinAndAsk();

      expect(host.refuseAudio(anaId).isSuccess, isTrue);

      final access = await atAna.next<RoomAccessMessage>(count: 2);
      expect(access.audio, AudioAccessGrant.refused);
      expect(row(anaId).audio, AudioAccess.none);
      // Not final: the Visitante may ask again.
      await fromAna(const AudioRequestMessage());
      await until(() => row(anaId).audio == AudioAccess.requested);
      expect(asked, ['Ana', 'Ana']);
    });

    test('a cancel arriving after the grant keeps the audio (Edge Case)',
        () async {
      await joinAndAsk();
      host.grantAudio(anaId);

      await fromAna(const AudioRequestCancelledMessage());
      await fromAna(const AudioRequestMessage());
      await settle();

      expect(row(anaId).audio, AudioAccess.granted);
      expect(asked, ['Ana'], reason: 'a request with audio is ignored');
      expect(
          atAna.of<RoomAccessMessage>().last.audio, AudioAccessGrant.granted);
    });

    test('the master grants only a Visitante, and only once', () async {
      await joinAndAsk();
      await loop.join(pedro, 'pedro', 'Pedro');

      String? code(Result<Unit, RoomFailure> r) =>
          r.when(success: (_) => null, failure: (f) => f.code);
      expect(code(host.grantAudio(pedroId)), 'room.not-a-visitor');
      expect(code(host.refuseAudio(pedroId)), 'room.not-a-visitor');
      expect(code(host.grantAudio(anaId)), isNull);
      expect(code(host.grantAudio(anaId)), 'room.audio-already-granted');
      expect(code(host.refuseAudio(anaId)), 'room.audio-already-granted');
      expect(row(anaId).audio, AudioAccess.granted);
    });
  });

  group('audio answers and room activity', () {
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
        probeInterval: const Duration(milliseconds: 20),
      );
    });

    for (final answer in ['grant', 'refuse']) {
      test(
          'the request does not count as activity; "$answer" does '
          '(Assumptions, atividade)', () async {
        await joinAnaAsVisitante();
        await atAna.next<RoomAccessMessage>();
        clock = t0 + 25 * minute;
        await until(() => host.current.closingSoon, reason: 'no warning');

        await fromAna(const AudioRequestMessage());
        await until(() => row(anaId).audio == AudioAccess.requested);
        expect(host.current.closingSoon, isTrue);

        answer == 'grant' ? host.grantAudio(anaId) : host.refuseAudio(anaId);

        expect(host.current.closingSoon, isFalse);
      });
    }
  });
}
