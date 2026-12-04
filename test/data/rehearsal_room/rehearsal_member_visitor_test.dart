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
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_loopback.dart';

// Failure modes, a Visitante following the room (VIS-05, VIS-06, VIS-32,
// VIS-34, VIS-36, VIS-37, VIS-40, VIS-45, VIS-46, VIS-47, VIS-49, VIS-50):
// - a Visitante without audio asks for tracks, loads the song or saves it
//   in the Biblioteca;
// - a Visitante that has every file plays nothing, or asks for them anyway;
// - a Visitante with only some files is taken as having the song;
// - the grant does not load the song, or the song is not kept read-only;
// - a granted Visitante plays a naipe mix instead of the full choir;
// - the next song after a grant waits for a new request;
// - a song the Visitante had keeps it "liberado" for the next song it lacks,
//   or the old song plays with the new song's state;
// - a failed load after the grant is not shown;
// - a refusal is not told, so no toast can show;
// - the device cannot tell a Cantor request approved as Visitante;
// - a Cantor ends without audio.
//
// Failure modes, asking for audio and coming back (VIS-29, VIS-30, VIS-38,
// VIS-53):
// - "Pedir áudio" shows nothing until the master answers, or sends more
//   than one request;
// - "Cancelar pedido" leaves the master's row on "pediu áudio";
// - a Cantor, or a Visitante with audio, can send a request;
// - a drop stops the audio of a granted Visitante, or the return loses
//   the grant and the song.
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
  late Song aveVerum;
  late Song ubiCaritas;
  const anaId = ParticipantId('ana');
  final loads = <MemberLoad>[];

  File trackFile(String name, int size) {
    final random = Random(name.hashCode);
    return File('${tmp.path}/master/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(size, (_) => random.nextInt(256)));
  }

  void copyToAna(SongTrack track) {
    final file = File(track.filePath);
    file.copySync(LibraryStoragePaths.trackFilePath(
      root: anaRoot,
      sha256: sha256.convert(file.readAsBytesSync()).toString(),
      extension: 'mp3',
    ));
  }

  RehearsalMember newMember(MemberRole role) => RehearsalMember(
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
        memberRole: role,
        watchdogInterval: const Duration(milliseconds: 20),
        retryDelay: const Duration(milliseconds: 50),
        attemptTimeout: const Duration(milliseconds: 300),
      );

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('rehearsal_member_visitor_');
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
      probeInterval: const Duration(hours: 1),
    );
    atMaster = ReceivedMessages(loop.master);
    ana = loop.singer('ana');
    db = AppDatabase(NativeDatabase.memory());
    anaEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    loads.clear();
  });

  tearDown(() async {
    member.dispose();
    host.dispose();
    await atMaster.cancel();
    await loop.close();
    await db.close();
    await masterEngine.close();
    await anaEngine.close();
    await tmp.delete(recursive: true);
  });

  /// Ana asks as [asked] and the master approves ([asVisitor]: as
  /// Visitante); every load state she goes through lands in [loads].
  Future<void> join({
    MemberRole asked = MemberRole.visitor,
    bool asVisitor = false,
  }) async {
    member = newMember(asked);
    member.view.listen((v) => loads.add(v.load));
    await loop.join(ana, 'ana', 'Ana', memberRole: asked, asVisitor: asVisitor);
  }

  List<String> requested() => [
        for (final r in atMaster.of<TrackRequestMessage>()) ...r.trackIds,
      ];

  Future<List<Song>> library() async => (await DriftSongRepository(db).getAll())
      .when(success: (s) => s, failure: (_) => <Song>[]);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  Future<void> noAudio() =>
      until(() => member.current.load == MemberLoad.noAudio,
          reason: 'Ana never ended without audio');

  Future<void> ready() => until(() => member.current.load == MemberLoad.ready,
      reason: 'Ana never got ready');

  test(
      'a Visitante without the files and without audio asks for no track, '
      'loads nothing and saves nothing (VIS-05, VIS-40, VIS-45)', () async {
    await host.setSong(aveVerum);
    await join();

    await noAudio();
    await settle();

    expect(member.current.visitor, isTrue);
    expect(member.current.audio, VisitorAudio.none);
    expect(member.current.manifest?.songId, 'song-ave-verum');
    expect(requested(), isEmpty);
    expect(atMaster.of<ReadyMessage>(), isEmpty);
    expect(anaEngine.loadedSong, isNull);
    expect(await library(), isEmpty);
  });

  test(
      'a Visitante with every file already here plays the song and asks for '
      'no track (VIS-47, VIS-48)', () async {
    for (final t in [...aveVerum.tracks, aveVerum.playbackTrack!]) {
      copyToAna(t);
    }
    await host.setSong(aveVerum);
    await join();

    await ready();
    await atMaster.next<ReadyMessage>();
    expect(member.current.audio, VisitorAudio.ownSong);
    expect(requested(), isEmpty);
    expect(anaEngine.loadedSong?.id, 'song-ave-verum');

    expect(host.start().isSuccess, isTrue);
    await until(() => anaEngine.calls.any((c) => c.startsWith('playAt:')),
        reason: 'the engine never played');
  });

  test(
      'a Visitante with only some files is treated as not having the song '
      '(VIS-50)', () async {
    copyToAna(aveVerum.tracks[0]);
    copyToAna(aveVerum.tracks[1]);
    await host.setSong(aveVerum);
    await join();

    await noAudio();
    await settle();

    expect(member.current.audio, VisitorAudio.none);
    expect(requested(), isEmpty);
    expect(anaEngine.loadedSong, isNull);
  });

  test(
      'the grant loads every track, keeps the song read-only and plays the '
      'full choir at the same volume (VIS-32, VIS-34, VIS-46)', () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();

    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await ready();
    await atMaster.next<ReadyMessage>();

    expect(member.current.audio, VisitorAudio.granted);
    expect(
        requested(), unorderedEquals(['t-soprano', 't-baixo', 't-playback']));
    expect(loads, contains(MemberLoad.loading),
        reason: '"Carregando a música…" shows until the tracks load');
    final loaded = anaEngine.loadedSong!;
    expect([...loaded.tracks, loaded.playbackTrack!].map((t) => t.id),
        unorderedEquals(['t-soprano', 't-baixo', 't-playback']));
    expect(
        RoomMixPlan.volumes(
          [...loaded.tracks, loaded.playbackTrack!],
          mix: 0.5,
          silenced: false,
        ).values,
        everyElement(1.0),
        reason: 'no naipe: every track at the same volume');
    expect(anaEngine.volumes.values, everyElement(1.0));
    expect((await library()).map((s) => (s.id, s.origin)),
        [('song-ave-verum', SongOrigin.received)]);
  });

  test('after a grant the next song loads without a new request (VIS-36)',
      () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();
    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await ready();

    await host.setSong(ubiCaritas);
    await until(
        () =>
            member.current.load == MemberLoad.ready &&
            anaEngine.loadedSong?.id == 'song-ubi-caritas',
        reason: 'the next song never loaded');

    expect(member.current.audio, VisitorAudio.granted);
    expect(requested(), contains('u-tenor'));
    expect(atMaster.of<AudioRequestMessage>(), isEmpty);
  });

  test(
      'a grant given before any song holds for the first song chosen '
      '(Edge Case, VIS-36)', () async {
    await join();
    await until(() => member.current.visitor);
    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await until(() => member.current.audio == VisitorAudio.granted);

    await host.setSong(aveVerum);
    await ready();

    expect(
        requested(), unorderedEquals(['t-soprano', 't-baixo', 't-playback']));
  });

  test(
      'a song the Visitante had does not carry the audio to the next song it '
      'lacks, and the old song does not play with the new state (VIS-49)',
      () async {
    for (final t in [...aveVerum.tracks, aveVerum.playbackTrack!]) {
      copyToAna(t);
    }
    await host.setSong(aveVerum);
    await join();
    await ready();

    await host.setSong(ubiCaritas);
    await noAudio();
    expect(member.current.audio, VisitorAudio.none);
    anaEngine.clear();

    expect(host.start().isSuccess, isTrue);
    await until(() =>
        member.current.state?.songId == 'song-ubi-caritas' &&
        member.current.state!.stateRevision > 0);
    await settle();

    expect(anaEngine.calls.where((c) => c.startsWith('playAt:')), isEmpty);
    expect(requested(), isEmpty);
  });

  test('a failed load after the grant shows as failed (VIS-37)', () async {
    await host.setSong(aveVerum);
    final baixo = File(aveVerum.tracks[1].filePath);
    // The file changes after the master sent its hash.
    baixo.writeAsBytesSync(List.filled(baixo.lengthSync(), 7));
    await join();
    await noAudio();

    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await until(() => member.current.load == MemberLoad.failed,
        reason: 'the load never failed');

    expect(member.current.failureCode, 'transfer.hash-mismatch');
    expect(member.current.audio, VisitorAudio.granted);
  });

  test('a refusal puts the audio back to none and is told once (VIS-33)',
      () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();
    final refusals = <Object>[];
    member.audioRefusals.listen(refusals.add);
    expect(
        (await ana.sendEnvelope(const AudioRequestMessage().encode()))
            .isSuccess,
        isTrue);
    await until(
        () => host.current.people.any((p) => p.audio == AudioAccess.requested));

    expect(host.refuseAudio(anaId).isSuccess, isTrue);
    await until(() => refusals.isNotEmpty, reason: 'no refusal signal');
    await settle();

    expect(refusals, hasLength(1));
    expect(member.current.audio, VisitorAudio.none);
    expect(member.current.load, MemberLoad.noAudio);
    expect(requested(), isEmpty);
  });

  group('the approved role (VIS-05, VIS-06, VIS-07)', () {
    test('a Cantor request approved as Visitante is told so', () async {
      await host.setSong(aveVerum);
      await join(asked: MemberRole.singer, asVisitor: true);
      await noAudio();

      expect(member.current.visitor, isTrue);
      expect(member.current.approvedAsVisitorFromSinger, isTrue);
      expect(requested(), isEmpty);
    });

    test('a Visitante request approved as asked is not', () async {
      await join();
      await until(() => member.current.visitor);

      expect(member.current.approvedAsVisitorFromSinger, isFalse);
    });

    test('a Cantor never ends without audio', () async {
      await host.setSong(aveVerum);
      await join(asked: MemberRole.singer);
      await ready();

      expect(member.current.visitor, isFalse);
      expect(member.current.approvedAsVisitorFromSinger, isFalse);
      expect(loads, isNot(contains(MemberLoad.noAudio)));
      expect(
          requested(), unorderedEquals(['t-soprano', 't-baixo', 't-playback']));
    });
  });

  group('asking for audio (VIS-29, VIS-30)', () {
    AudioAccess? anaRow() =>
        host.current.people.where((p) => p.id == anaId).firstOrNull?.audio;

    setUp(() async {
      await host.setSong(aveVerum);
      await join();
      await noAudio();
    });

    test('"Pedir áudio" shows the request at once and sends one', () async {
      final asking = member.requestAudio();
      expect(member.current.audio, VisitorAudio.requested);
      await asking;
      await member.requestAudio();

      await until(() => anaRow() == AudioAccess.requested);
      await settle();
      expect(atMaster.of<AudioRequestMessage>(), hasLength(1));
      expect(member.current.audio, VisitorAudio.requested);
    });

    test('"Cancelar pedido" withdraws it on both sides', () async {
      await member.requestAudio();
      await until(() => anaRow() == AudioAccess.requested);

      final cancelling = member.cancelAudioRequest();
      expect(member.current.audio, VisitorAudio.none);
      await cancelling;

      await until(() => anaRow() == AudioAccess.none,
          reason: 'the row stayed on "pediu áudio"');
      expect(atMaster.of<AudioRequestCancelledMessage>(), hasLength(1));
      expect(member.current.load, MemberLoad.noAudio);
    });

    test('a granted Visitante sends no request', () async {
      expect(host.grantAudio(anaId).isSuccess, isTrue);
      await ready();

      await member.requestAudio();
      await settle();

      expect(atMaster.of<AudioRequestMessage>(), isEmpty);
      expect(member.current.audio, VisitorAudio.granted);
    });
  });

  test('a Cantor sends no audio request', () async {
    await host.setSong(aveVerum);
    await join(asked: MemberRole.singer);
    await ready();

    await member.requestAudio();
    await member.cancelAudioRequest();
    await settle();

    expect(atMaster.of<AudioRequestMessage>(), isEmpty);
    expect(atMaster.of<AudioRequestCancelledMessage>(), isEmpty);
  });

  test(
      '"Pedir áudio" before the first access message: the card and the '
      'master row agree (VIS-29)', () async {
    await host.setSong(aveVerum);
    var tapped = false;
    // Subscribed before the member, so the tap lands after the connect but
    // before the member reads the master's first access message.
    final early = ana.applicationMessages.listen((event) {
      if (tapped ||
          RoomApplicationMessage.tryDecode(event.$2) is! RoomAccessMessage) {
        return;
      }
      tapped = true;
      unawaited(member.requestAudio());
    });
    await join();
    await until(() => tapped, reason: 'no access message');
    await settle();
    await early.cancel();

    final row = host.current.people.singleWhere((p) => p.id == anaId).audio;
    expect(member.current.audio, VisitorAudio.requested);
    expect(row, AudioAccess.requested);
    expect(atMaster.of<AudioRequestMessage>(), hasLength(1));
  });

  test(
      '"Pedir áudio" then "Cancelar pedido" before the first access message: '
      'none on both sides, nothing sent (VIS-30)', () async {
    await host.setSong(aveVerum);
    var tapped = false;
    // As above: both taps land before the member reads the access message.
    final early = ana.applicationMessages.listen((event) {
      if (tapped ||
          RoomApplicationMessage.tryDecode(event.$2) is! RoomAccessMessage) {
        return;
      }
      tapped = true;
      unawaited(member.requestAudio());
      unawaited(member.cancelAudioRequest());
    });
    await join();
    await until(() => tapped, reason: 'no access message');
    await settle();
    await early.cancel();

    final row = host.current.people.singleWhere((p) => p.id == anaId).audio;
    expect(member.current.audio, VisitorAudio.none);
    expect(row, AudioAccess.none);
    expect(atMaster.of<AudioRequestMessage>(), isEmpty);
    expect(atMaster.of<AudioRequestCancelledMessage>(), isEmpty);
  });

  test(
      '"Pedir áudio" while offline goes out on the return: the card and the '
      'master row agree (VIS-29)', () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();
    final proxy = loop.proxies['ana']!;

    proxy
      ..blocked = true
      ..cut();
    await until(() => member.current.connection == MemberConnection.offline);
    await member.requestAudio();
    expect(member.current.audio, VisitorAudio.requested);

    proxy.blocked = false;
    await until(() => member.current.connection == MemberConnection.synced);
    await settle();

    final row = host.current.people.singleWhere((p) => p.id == anaId).audio;
    expect(member.current.audio, VisitorAudio.requested);
    expect(row, AudioAccess.requested);
    expect(atMaster.of<AudioRequestMessage>(), hasLength(1));
  });

  test(
      'a granted Visitante keeps playing through a drop and comes back with '
      'its grant and song, without approval (VIS-38, VIS-53)', () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();
    expect(host.grantAudio(anaId).isSuccess, isTrue);
    await ready();
    expect(host.start().isSuccess, isTrue);
    await until(() => anaEngine.calls.any((c) => c.startsWith('playAt:')));
    final proxy = loop.proxies['ana']!;
    anaEngine.clear();
    final requestsBefore = requested().length;

    proxy
      ..blocked = true
      ..cut();
    await until(() => member.current.connection == MemberConnection.offline);
    await until(() => member.current.attempt >= 2);
    expect(anaEngine.calls, isEmpty, reason: 'the audio keeps playing');

    proxy.blocked = false;
    await until(() => member.current.connection == MemberConnection.synced);
    await until(() => host.current.people
        .any((p) => p.id == anaId && p.status == PersonStatus.ready));

    expect(loop.atMaster('ana')!.memberRole, MemberRole.visitor);
    expect(host.current.people.firstWhere((p) => p.id == anaId).audio,
        AudioAccess.granted);
    expect(member.current.visitor, isTrue);
    expect(member.current.audio, VisitorAudio.granted);
    expect(member.current.load, MemberLoad.ready);
    expect(requested().length, requestsBefore, reason: 'nothing downloaded');
    expect(anaEngine.calls.where((c) => c.startsWith('load:')), isEmpty);
  });

  test(
      'a request open when the Visitante drops is closed on both sides on '
      'the return (review, phase 4)', () async {
    await host.setSong(aveVerum);
    await join();
    await noAudio();
    await member.requestAudio();
    await until(() => host.current.people
        .any((p) => p.id == anaId && p.audio == AudioAccess.requested));
    final proxy = loop.proxies['ana']!;

    proxy
      ..blocked = true
      ..cut();
    await until(() => member.current.connection == MemberConnection.offline);
    proxy.blocked = false;
    await until(() => member.current.connection == MemberConnection.synced);
    await until(() => member.current.audio == VisitorAudio.none);
    await settle();

    expect(host.current.people.firstWhere((p) => p.id == anaId).audio,
        AudioAccess.none,
        reason: 'the row says "pediu áudio" while the card says "sem áudio"');
  });
}
