// Failure modes (written before the code, CLAUDE.md rule 3):
// encode (PKG-05)
// 1. A field is lost or renamed on the way out: a round trip must give back
//    every manifest field (tracks, custom naipe, tempo, lyrics).
// decode (PKG-12, PKG-13)
// 2. Bytes that are not UTF-8 crash the parser: must be `package.corrupt`.
// 3. Text that is not JSON, or JSON that is not an object: `corrupt`.
// 4. `formatVersion` missing or of another type ("1"): `corrupt`.
// 5. A newer file (version 2) with a body this app cannot read must report
//    `package.newer-version`, not `corrupt`: the version is read first.
// 6. A naipe outside the enum names: `corrupt`, never a crash.
// 7. A number sent as a string (`sizeBytes: "3"`): `corrupt`, never coerced.
// 8. `lyrics` that is not a list: `corrupt`.
// 9. An unknown extra key must be ignored, so a later minor addition still
//    opens.

import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/data/package/package_manifest_json.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

final _full = RoomSongManifest(
  songId: '3f0c9a7e-1b2d-4c5e-8f90-a1b2c3d4e5f6',
  songRevision: 0,
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  version: 'SATB',
  tempo: const ManifestTempo(bpm: 72, beatsPerMeasure: 4, downbeatAccent: true),
  lyrics: const [
    LyricLine(
      text: 'Ave, ave verum corpus',
      onsetMs: 1200,
      naipe: Naipe.soprano,
      dynamics: 'p',
    ),
    LyricLine(text: 'natum de Maria Virgine', onsetMs: null),
  ],
  tracks: [
    ManifestTrack(
      trackId: 't-soprano',
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256: 'a' * 64,
      sizeBytes: 3145728,
      extension: 'mp3',
    ),
    ManifestTrack(
      trackId: 't-baritono',
      naipe: Naipe.custom,
      customNaipeName: 'Barítono',
      startDelayMs: 250,
      isPlayback: false,
      sha256: 'b' * 64,
      sizeBytes: 2048,
      extension: 'm4a',
    ),
    ManifestTrack(
      trackId: 't-playback',
      naipe: Naipe.custom,
      customNaipeName: 'Playback',
      startDelayMs: 0,
      isPlayback: true,
      sha256: 'c' * 64,
      sizeBytes: 4096,
      extension: 'wav',
    ),
  ],
);

Map<String, Object?> _validJson() =>
    jsonDecode(utf8.decode(PackageManifestJson.encode(_full)))
        as Map<String, Object?>;

Map<String, Object?> _song(Map<String, Object?> json) =>
    json['song']! as Map<String, Object?>;

Uint8List _bytes(Object? json) => utf8.encode(jsonEncode(json));

String? _code(Result<(int, RoomSongManifest), PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

void main() {
  test('a full manifest survives encode then decode', () {
    final decoded = PackageManifestJson.decode(
      PackageManifestJson.encode(_full),
    ).when(success: (v) => v, failure: (f) => fail(f.code));

    expect(decoded.$1, 3);
    final m = decoded.$2;
    expect(m.songId, _full.songId);
    expect(m.songRevision, 0);
    expect(m.name, 'Ave Verum Corpus');
    expect(m.author, 'W. A. Mozart');
    expect(m.version, 'SATB');
    expect(m.tempo?.bpm, 72);
    expect(m.tempo?.beatsPerMeasure, 4);
    expect(m.tempo?.downbeatAccent, isTrue);
    expect(
      [for (final l in m.lyrics) (l.text, l.onsetMs, l.naipe, l.dynamics)],
      [
        ('Ave, ave verum corpus', 1200, Naipe.soprano, 'p'),
        ('natum de Maria Virgine', null, null, null),
      ],
    );
    expect(
      [
        for (final t in m.tracks)
          (
            t.trackId,
            t.naipe,
            t.customNaipeName,
            t.startDelayMs,
            t.isPlayback,
            t.sha256,
            t.sizeBytes,
            t.extension,
          ),
      ],
      [
        ('t-soprano', Naipe.soprano, null, 0, false, 'a' * 64, 3145728, 'mp3'),
        (
          't-baritono',
          Naipe.custom,
          'Barítono',
          250,
          false,
          'b' * 64,
          2048,
          'm4a'
        ),
        (
          't-playback',
          Naipe.custom,
          'Playback',
          0,
          true,
          'c' * 64,
          4096,
          'wav'
        ),
      ],
    );
  });

  test('encode writes formatVersion 3 and a null tempo as null', () {
    final noTempo = RoomSongManifest(
      songId: 's',
      songRevision: 7,
      name: 'Asa Branca',
      author: '',
      version: '',
      tracks: _full.tracks,
      lyrics: const [],
    );
    final json = jsonDecode(utf8.decode(PackageManifestJson.encode(noTempo)))
        as Map<String, Object?>;
    expect(json['formatVersion'], 3);
    expect(_song(json).containsKey('tempo'), isTrue);
    expect(_song(json)['tempo'], isNull);
    expect(_song(json).containsKey('songRevision'), isFalse);
  });

  test('bytes that are not UTF-8 are corrupt', () {
    final bytes = Uint8List.fromList([0x7B, 0xFF, 0xFE, 0x7D]);
    expect(_code(PackageManifestJson.decode(bytes)), 'package.corrupt');
  });

  test('text that is not JSON is corrupt', () {
    expect(
      _code(PackageManifestJson.decode(utf8.encode('não é json {'))),
      'package.corrupt',
    );
  });

  test('a JSON array at the root is corrupt', () {
    expect(
        _code(PackageManifestJson.decode(_bytes([1, 2]))), 'package.corrupt');
  });

  test('a missing formatVersion is corrupt', () {
    final json = _validJson()..remove('formatVersion');
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('a formatVersion given as a string is corrupt', () {
    final json = _validJson()..['formatVersion'] = '1';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  // NAI-18: a version-1 file from an older app still opens.
  test('a version-1 file decodes as version 1', () {
    final json = _validJson()..['formatVersion'] = 1;
    final decoded = PackageManifestJson.decode(_bytes(json))
        .when(success: (v) => v, failure: (f) => fail(f.code));
    expect(decoded.$1, 1);
    expect(decoded.$2.name, 'Ave Verum Corpus');
  });

  // DIV-20: each track carries its division; older files have none.
  test('Soprano 1 and 2 survive encode then decode', () {
    ManifestTrack t(String id, int? division) => ManifestTrack(
          trackId: id,
          naipe: Naipe.soprano,
          division: division,
          startDelayMs: 0,
          isPlayback: false,
          sha256: id.padRight(64, 'a'),
          sizeBytes: 1,
          extension: 'mp3',
        );
    final m = RoomSongManifest(
      songId: 's',
      songRevision: 0,
      name: 'Ave',
      author: '',
      version: '',
      tracks: [t('s1', 1), t('s2', 2)],
      lyrics: const [],
    );
    final d = PackageManifestJson.decode(PackageManifestJson.encode(m))
        .when(success: (v) => v.$2, failure: (f) => fail(f.code));
    expect(d.tracks.map((t) => t.division), [1, 2]);
  });

  test('version 1 and 2 files decode with no division', () {
    for (final version in [1, 2]) {
      final json = _validJson()..['formatVersion'] = version;
      for (final t in _song(json)['tracks']! as List) {
        (t as Map).remove('division');
      }
      final d = PackageManifestJson.decode(_bytes(json))
          .when(success: (v) => v.$2, failure: (f) => fail(f.code));
      expect(d.tracks.map((t) => t.division), everyElement(isNull),
          reason: 'version $version');
    }
  });

  test('a division given as a string is corrupt', () {
    final json = _validJson();
    ((_song(json)['tracks']! as List)[0] as Map)['division'] = '1';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('Mezzo-soprano and Barítono survive encode then decode', () {
    final m = RoomSongManifest(
      songId: 's',
      songRevision: 0,
      name: 'Ave',
      author: '',
      version: '',
      tracks: [
        for (final (id, naipe) in [
          ('mz', Naipe.mezzoSoprano),
          ('br', Naipe.baritone),
        ])
          ManifestTrack(
            trackId: id,
            naipe: naipe,
            startDelayMs: 0,
            isPlayback: false,
            sha256: id.padRight(64, 'a'),
            sizeBytes: 1,
            extension: 'mp3',
          ),
      ],
      lyrics: const [
        LyricLine(text: 'Ave', onsetMs: 0, naipe: Naipe.baritone),
        LyricLine(text: 'Maria', onsetMs: 900, naipe: Naipe.mezzoSoprano),
      ],
    );
    final d = PackageManifestJson.decode(PackageManifestJson.encode(m))
        .when(success: (v) => v.$2, failure: (f) => fail(f.code));
    expect(d.tracks.map((t) => t.naipe), [Naipe.mezzoSoprano, Naipe.baritone]);
    expect(d.lyrics.map((l) => l.naipe), [Naipe.baritone, Naipe.mezzoSoprano]);
  });

  test('version 4 with an unknown body is newer-version, not corrupt', () {
    final json = {
      'formatVersion': 4,
      'pieces': [
        {'kind': 'score'},
      ],
    };
    expect(
      _code(PackageManifestJson.decode(_bytes(json))),
      'package.newer-version',
    );
  });

  test('an unknown track naipe is corrupt', () {
    final json = _validJson();
    ((_song(json)['tracks']! as List)[0] as Map)['naipe'] = 'mezzo';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('an unknown lyric naipe is corrupt', () {
    final json = _validJson();
    ((_song(json)['lyrics']! as List)[0] as Map)['naipe'] = 'mezzo';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('sizeBytes given as a string is corrupt', () {
    final json = _validJson();
    ((_song(json)['tracks']! as List)[0] as Map)['sizeBytes'] = '3145728';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('lyrics that are not a list are corrupt', () {
    final json = _validJson();
    _song(json)['lyrics'] = 'Ave, ave verum corpus';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('an empty lyric text is corrupt, not a crash', () {
    final json = _validJson();
    ((_song(json)['lyrics']! as List)[0] as Map)['text'] = '';
    expect(_code(PackageManifestJson.decode(_bytes(json))), 'package.corrupt');
  });

  test('an unknown extra key is ignored', () {
    final json = _validJson()..['createdBy'] = 'Cantaê 1.1';
    _song(json)['arranger'] = 'Maria Souza';
    ((_song(json)['tracks']! as List)[0] as Map)['gain'] = 0.8;
    final decoded = PackageManifestJson.decode(_bytes(json))
        .when(success: (v) => v, failure: (f) => fail(f.code));
    expect(decoded.$1, 3);
    expect(decoded.$2.name, 'Ave Verum Corpus');
    expect(decoded.$2.tracks, hasLength(3));
  });
}
