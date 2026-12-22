// Failure modes (written before the code, CLAUDE.md rule 3):
// missingTrackIds (REH-02, REH-10)
// 1. Every hash already on the device: nothing is requested.
// 2. No hash on the device: every track is requested.
// 3. Two tracks with the same hash: the file is requested once, not twice.
// 4. Some present, some not: only the missing ones, in manifest order.
// toSong (REH-04)
// 5. The received song must keep each track's start delay, custom naipe name,
//    the playback track (in `playbackTrack`, not among the naipes), the lyrics
//    and `origin: received`.
// 6. A track with no local path must fail with `room.track-missing`, never
//    build a song with a missing file.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/rehearsal_room/manifest_planner.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

final _hashS = 'a' * 64;
final _hashC = 'b' * 64;
final _hashT = 'c' * 64;
final _hashP = 'd' * 64;

ManifestTrack _track(
  String id,
  String sha256, {
  Naipe naipe = Naipe.soprano,
  String? customNaipeName,
  int startDelayMs = 0,
  bool isPlayback = false,
}) =>
    ManifestTrack(
      trackId: id,
      naipe: naipe,
      customNaipeName: customNaipeName,
      startDelayMs: startDelayMs,
      isPlayback: isPlayback,
      sha256: sha256,
      sizeBytes: 3000000,
      extension: 'mp3',
    );

const _lyrics = [
  LyricLine(text: 'Ave, ave verum corpus', onsetMs: 0, naipe: Naipe.soprano),
  LyricLine(text: 'natum de Maria virgine', onsetMs: 4200),
];

RoomSongManifest _manifest(List<ManifestTrack> tracks) => RoomSongManifest(
      songId: 'ave-verum',
      songRevision: 4,
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: tracks,
      lyrics: _lyrics,
    );

final _full = _manifest([
  _track('t-s', _hashS),
  _track('t-c', _hashC, naipe: Naipe.contralto, startDelayMs: 150),
  _track('t-solo', _hashT, naipe: Naipe.custom, customNaipeName: 'Solista'),
  _track('t-pb', _hashP, naipe: Naipe.bass, isPlayback: true),
]);

void main() {
  group('ManifestPlanner.missingTrackIds', () {
    test('every hash on the device requests nothing', () {
      expect(
        ManifestPlanner.missingTrackIds(
          _full,
          {_hashS, _hashC, _hashT, _hashP},
        ),
        isEmpty,
      );
    });

    test('no hash on the device requests every track', () {
      expect(
        ManifestPlanner.missingTrackIds(_full, {}),
        equals(['t-s', 't-c', 't-solo', 't-pb']),
      );
    });

    test('only the missing tracks, in manifest order', () {
      expect(
        ManifestPlanner.missingTrackIds(_full, {_hashC, _hashP}),
        equals(['t-s', 't-solo']),
      );
    });

    test('two tracks with the same hash are requested once', () {
      final manifest = _manifest([
        _track('t-s', _hashS),
        _track('t-c', _hashS, naipe: Naipe.contralto),
        _track('t-t', _hashT, naipe: Naipe.tenor),
      ]);
      expect(
        ManifestPlanner.missingTrackIds(manifest, {}),
        equals(['t-s', 't-t']),
      );
    });
  });

  group('ManifestPlanner.toSong', () {
    const paths = {
      't-s': '/lib/tracks/aaa.mp3',
      't-c': '/lib/tracks/bbb.mp3',
      't-solo': '/lib/tracks/ccc.mp3',
      't-pb': '/lib/tracks/ddd.mp3',
    };

    Song ok(Result<Song, RoomFailure> result) => result.when(
          success: (s) => s,
          failure: (f) => fail('expected a song, got $f'),
        );

    test('keeps the song fields and marks it received', () {
      final song = ok(ManifestPlanner.toSong(_full, paths));
      expect(song.id, equals('ave-verum'));
      expect(song.name, equals('Ave Verum Corpus'));
      expect(song.author, equals('W. A. Mozart'));
      expect(song.version, equals('SATB'));
      expect(song.origin, equals(SongOrigin.received));
    });

    test('keeps the lyrics', () {
      final song = ok(ManifestPlanner.toSong(_full, paths));
      expect(
          song.lyrics.map((l) => l.text).toList(),
          equals([
            'Ave, ave verum corpus',
            'natum de Maria virgine',
          ]));
      expect(song.lyrics.map((l) => l.onsetMs).toList(), equals([0, 4200]));
      expect(song.lyrics.first.naipe, equals(Naipe.soprano));
    });

    test('keeps each track with its path, naipe and start delay', () {
      final song = ok(ManifestPlanner.toSong(_full, paths));
      expect(song.tracks.map((t) => t.id).toList(),
          equals(['t-s', 't-c', 't-solo']));
      final contralto = song.tracks[1];
      expect(contralto.filePath, equals('/lib/tracks/bbb.mp3'));
      expect(contralto.naipe, equals(Naipe.contralto));
      expect(contralto.startDelayMs, equals(150));
      expect(contralto.isPlayback, isFalse);
      expect(contralto.fileSizeBytes, equals(3000000));
    });

    // DIV-20: an imported or received track keeps its division.
    test('keeps the track division', () {
      final m = RoomSongManifest(
        songId: 'ave',
        songRevision: 0,
        name: 'Ave',
        author: 'A',
        version: '',
        tracks: [
          ManifestTrack(
            trackId: 't-s',
            naipe: Naipe.soprano,
            division: 2,
            startDelayMs: 0,
            isPlayback: false,
            sha256: 'a' * 64,
            sizeBytes: 10,
            extension: 'mp3',
          ),
        ],
        lyrics: const [],
      );
      final song = ok(ManifestPlanner.toSong(m, paths));
      expect(song.tracks.single.division, 2);
    });

    test('keeps the custom naipe name', () {
      final song = ok(ManifestPlanner.toSong(_full, paths));
      final solo = song.tracks[2];
      expect(solo.naipe, equals(Naipe.custom));
      expect(solo.customNaipe?.name, equals('Solista'));
    });

    test('two tracks of the same custom naipe share one naipe', () {
      final manifest = _manifest([
        _track('t-1', _hashS, naipe: Naipe.custom, customNaipeName: 'Solista'),
        _track('t-2', _hashC, naipe: Naipe.custom, customNaipeName: 'Solista'),
      ]);
      final song = ok(ManifestPlanner.toSong(
        manifest,
        const {'t-1': '/a.mp3', 't-2': '/b.mp3'},
      ));
      expect(song.tracks[0].customNaipe, equals(song.tracks[1].customNaipe));
    });

    test('puts the playback track in playbackTrack', () {
      final song = ok(ManifestPlanner.toSong(_full, paths));
      final playback = song.playbackTrack;
      expect(playback?.id, equals('t-pb'));
      expect(playback?.isPlayback, isTrue);
      expect(playback?.filePath, equals('/lib/tracks/ddd.mp3'));
      expect(song.tracks.any((t) => t.isPlayback), isFalse);
    });

    test('a track with no local path fails with room.track-missing', () {
      final partial = Map.of(paths)..remove('t-solo');
      final result = ManifestPlanner.toSong(_full, partial);
      expect(
        result.when(success: (_) => null, failure: (f) => f.code),
        equals('room.track-missing'),
      );
    });
  });
}
