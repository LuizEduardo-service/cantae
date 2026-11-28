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
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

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

  setUp(() async {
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
      probeInterval: const Duration(hours: 1),
    );
    atMaster = ReceivedMessages(loop.master);

    ana = loop.singer('ana');
    atAna = ReceivedMessages(ana);
    db = AppDatabase(NativeDatabase.memory());
    anaEngine = RecordingAudioEngine()..durationOnLoad = 180000;
    member = RehearsalMember(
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
    );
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
}
