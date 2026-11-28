import 'dart:io';
import 'dart:math';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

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
void main() {
  late Directory tmp;
  late RoomLoopback loop;
  late RecordingAudioEngine engine;
  late RehearsalHost host;
  late RoomSessionController ana;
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
    loop = await RoomLoopback.start();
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

    engine.loadError = null;
    await host.setSong(ubiCaritas);
    expect(host.current.localLoadFailed, isFalse);
    expect(host.current.localReady, isTrue, reason: 'REH-17');
  });
}
