// Failure modes (written before the code, CLAUDE.md rule 3). Every one must
// come back as `room.manifest-invalid`, never as an exception:
// 1. Empty song id or empty track id.
// 2. Hash with 63 or 65 characters, or with a non-hex character.
// 3. Size 0 or above 100 MB (the transfer cap, ChunkPlanner).
// 4. Negative start delay.
// 5. 33 tracks (limit is 32).
// 6. A custom naipe with no name (or a blank one).
// 7. Data the received `Song` could not hold: empty song name, a named naipe
//    on a standard naipe, an extension outside mp3 | m4a | wav | aac (the
//    extension becomes part of a file path).
// 8. Two tracks with the same id (they would share one local path).
// A valid manifest must pass unchanged, including exactly 32 tracks and
// exactly 100 MB.
//
// Tempo (rehearsal-room-controls T4, CTL-13):
// 9. A song without tempo must stay valid (the tempo is optional).
// 10. A tempo outside 30–300 bpm or 2–16 beats per measure must be
//     `room.manifest-invalid` (the bounds of `MetronomeConfig`); the bounds
//     themselves pass.
// 11. The song's tempo must travel whole: bpm, beats per measure and the
//     downbeat accent, including an accent switched off.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

final _hash = 'a' * 64;
const _maxBytes = 100 * 1024 * 1024;

ManifestTrack _track({
  String trackId = 't-soprano',
  Naipe naipe = Naipe.soprano,
  String? customNaipeName,
  int startDelayMs = 0,
  String? sha256,
  int sizeBytes = 4200000,
  String extension = 'mp3',
  bool isPlayback = false,
  int? division,
}) =>
    ManifestTrack(
      trackId: trackId,
      naipe: naipe,
      customNaipeName: customNaipeName,
      startDelayMs: startDelayMs,
      isPlayback: isPlayback,
      division: division,
      sha256: sha256 ?? _hash,
      sizeBytes: sizeBytes,
      extension: extension,
    );

RoomSongManifest _manifest({
  String songId = 'ave-verum',
  String name = 'Ave Verum Corpus',
  List<ManifestTrack>? tracks,
  ManifestTempo? tempo,
}) =>
    RoomSongManifest(
      songId: songId,
      songRevision: 2,
      name: name,
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: tracks ?? [_track()],
      lyrics: const [LyricLine(text: 'Ave, ave verum corpus', onsetMs: 0)],
      tempo: tempo,
    );

String? _failureCode(Result<RoomSongManifest, RoomFailure> result) =>
    result.when(success: (_) => null, failure: (f) => f.code);

void _expectInvalid(RoomSongManifest manifest) {
  expect(
    _failureCode(RoomSongManifest.validate(manifest)),
    equals('room.manifest-invalid'),
  );
}

void main() {
  group('a valid manifest', () {
    test('passes and comes back unchanged', () {
      final manifest = _manifest();
      final result = RoomSongManifest.validate(manifest);
      expect(
        result.when(success: (m) => m, failure: (f) => f),
        same(manifest),
      );
    });

    test('with exactly 32 tracks passes', () {
      final tracks = [for (var i = 0; i < 32; i++) _track(trackId: 't-$i')];
      expect(
        _failureCode(RoomSongManifest.validate(_manifest(tracks: tracks))),
        isNull,
      );
    });

    test('with a track of exactly 100 MB passes', () {
      final manifest = _manifest(tracks: [_track(sizeBytes: _maxBytes)]);
      expect(_failureCode(RoomSongManifest.validate(manifest)), isNull);
    });

    test('with a named custom naipe, a playback and every format passes', () {
      final manifest = _manifest(tracks: [
        _track(trackId: 't-1', naipe: Naipe.custom, customNaipeName: 'Solista'),
        _track(trackId: 't-2', extension: 'm4a', startDelayMs: 120),
        _track(trackId: 't-3', extension: 'wav'),
        _track(trackId: 't-4', extension: 'aac'),
      ]);
      expect(_failureCode(RoomSongManifest.validate(manifest)), isNull);
    });
  });

  // DIV-22: the room refuses a manifest that breaks the division rule.
  group('divisions', () {
    test('Soprano 1 and Soprano 2 pass', () {
      final manifest = _manifest(tracks: [
        _track(trackId: 't-1', division: 1),
        _track(trackId: 't-2', division: 2),
      ]);
      expect(_failureCode(RoomSongManifest.validate(manifest)), isNull);
    });

    test('a divided playback is invalid', () {
      _expectInvalid(_manifest(tracks: [
        _track(trackId: 't-1'),
        _track(trackId: 't-p', isPlayback: true, division: 1),
      ]));
    });

    test('Soprano whole next to Soprano 1 is invalid', () {
      _expectInvalid(_manifest(tracks: [
        _track(trackId: 't-1'),
        _track(trackId: 't-2', division: 1),
      ]));
    });
  });

  group('room.manifest-invalid', () {
    test('empty song id', () => _expectInvalid(_manifest(songId: '')));

    test('empty track id', () {
      _expectInvalid(_manifest(tracks: [_track(trackId: '')]));
    });

    test('empty song name', () => _expectInvalid(_manifest(name: '')));

    test('hash with 63 characters', () {
      _expectInvalid(_manifest(tracks: [_track(sha256: 'a' * 63)]));
    });

    test('hash with 65 characters', () {
      _expectInvalid(_manifest(tracks: [_track(sha256: 'a' * 65)]));
    });

    test('hash with a non-hex character', () {
      _expectInvalid(_manifest(tracks: [_track(sha256: '${'a' * 63}g')]));
    });

    test('size 0', () {
      _expectInvalid(_manifest(tracks: [_track(sizeBytes: 0)]));
    });

    test('size one byte above 100 MB', () {
      _expectInvalid(_manifest(tracks: [_track(sizeBytes: _maxBytes + 1)]));
    });

    test('negative start delay', () {
      _expectInvalid(_manifest(tracks: [_track(startDelayMs: -1)]));
    });

    test('33 tracks', () {
      final tracks = [for (var i = 0; i < 33; i++) _track(trackId: 't-$i')];
      _expectInvalid(_manifest(tracks: tracks));
    });

    test('custom naipe with no name', () {
      _expectInvalid(_manifest(tracks: [_track(naipe: Naipe.custom)]));
    });

    test('custom naipe with a blank name', () {
      _expectInvalid(
        _manifest(tracks: [_track(naipe: Naipe.custom, customNaipeName: ' ')]),
      );
    });

    test('a standard naipe carrying a custom name', () {
      _expectInvalid(_manifest(tracks: [_track(customNaipeName: 'Solista')]));
    });

    test('an extension outside mp3 | m4a | wav | aac', () {
      _expectInvalid(_manifest(tracks: [_track(extension: '../evil')]));
    });

    test('one bad track among good ones', () {
      _expectInvalid(
        _manifest(tracks: [_track(), _track(trackId: 't-2', sizeBytes: 0)]),
      );
    });

    // Regression (ponytail review, phase 2): two tracks with one id would
    // share one local path, and the engine would load only one of them.
    test('two tracks with the same id', () {
      _expectInvalid(
        _manifest(tracks: [_track(), _track(naipe: Naipe.tenor)]),
      );
    });
  });

  group('tempo', () {
    ManifestTempo tempo({int bpm = 72, int beatsPerMeasure = 4}) =>
        ManifestTempo(
          bpm: bpm,
          beatsPerMeasure: beatsPerMeasure,
          downbeatAccent: true,
        );

    test('no tempo is valid', () {
      final manifest = _manifest();
      expect(manifest.tempo, isNull);
      expect(_failureCode(RoomSongManifest.validate(manifest)), isNull);
    });

    test('the bounds 30 / 300 bpm and 2 / 16 beats are valid', () {
      for (final t in [
        tempo(bpm: 30),
        tempo(bpm: 300),
        tempo(beatsPerMeasure: 2),
        tempo(beatsPerMeasure: 16),
      ]) {
        expect(
          _failureCode(RoomSongManifest.validate(_manifest(tempo: t))),
          isNull,
        );
      }
    });

    test('29 bpm', () => _expectInvalid(_manifest(tempo: tempo(bpm: 29))));

    test('301 bpm', () => _expectInvalid(_manifest(tempo: tempo(bpm: 301))));

    test('1 beat per measure', () {
      _expectInvalid(_manifest(tempo: tempo(beatsPerMeasure: 1)));
    });

    test('17 beats per measure', () {
      _expectInvalid(_manifest(tempo: tempo(beatsPerMeasure: 17)));
    });

    test('fromSong carries bpm, beats and the accent (CTL-13)', () {
      const song = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        metronomeConfig: MetronomeConfig(
          bpm: 72,
          beatsPerMeasure: 3,
          downbeatAccent: false,
          enabledByDefault: true,
        ),
      );
      final t = ManifestTempo.fromSong(song)!;
      expect(t.bpm, equals(72));
      expect(t.beatsPerMeasure, equals(3));
      expect(t.downbeatAccent, isFalse);
    });

    test('fromSong of a song without tempo is null', () {
      const song = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
      );
      expect(ManifestTempo.fromSong(song), isNull);
    });
  });
}
