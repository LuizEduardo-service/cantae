// Failure modes (written before the code, CLAUDE.md rule 3):
// checkEntries (PKG-05, PKG-12)
// 1. A track listed in the manifest is missing from the ZIP: must be refused.
// 2. The ZIP holds a file the manifest does not list: must be refused.
// 3. An entry escapes `tracks/` ("../x", "/abs", "tracks\\x"): must be
//    refused, never extracted outside the staging folder.
// 4. The same entry name appears twice: must be refused (which copy wins is
//    undefined).
// 5. Two tracks share a hash: the pack holds one file for both, so a single
//    entry must be accepted, and two would be an extra entry.
// accept (PKG-12, PKG-13)
// 6. Format version 2 (newer app): must report `package.newer-version`, not
//    `corrupt`, even when the body is also invalid.
// 7. Format version 0 (never written): must be `package.corrupt`.
// 8. More than 32 tracks, or zero tracks: must be `package.corrupt`.
// 9. A valid version-1 manifest must come back as is.
// fileName (PKG-01 edge case)
// 10. Every character invalid in a file name (/ \ : * ? " < > | and control
//     characters) must become "-", or the share sheet gets a bad name.
// 11. A name made only of invalid characters must give "musica.cantae", not
//     an empty or dash-only name.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

final _hashS = 'a' * 64;
final _hashC = 'b' * 64;

ManifestTrack _track(String id, String sha256, {String extension = 'mp3'}) =>
    ManifestTrack(
      trackId: id,
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256: sha256,
      sizeBytes: 3000000,
      extension: extension,
    );

RoomSongManifest _manifest(List<ManifestTrack> tracks) => RoomSongManifest(
      songId: 'ave-verum',
      songRevision: 0,
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: tracks,
      lyrics: const [],
    );

final _twoTracks = _manifest([
  _track('t-s', _hashS),
  _track('t-c', _hashC, extension: 'm4a'),
]);

String? _code<S>(Result<S, PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

void main() {
  group('trackEntry / expectedEntries', () {
    test('a track lives at tracks/<sha256>.<ext>', () {
      expect(SongPackage.trackEntry(_track('t', _hashS)), 'tracks/$_hashS.mp3');
    });

    test('the pack holds manifest.json and one entry per distinct hash', () {
      final shared = _manifest([
        _track('t-s', _hashS),
        _track('t-a', _hashS),
        _track('t-c', _hashC),
      ]);
      expect(SongPackage.expectedEntries(shared), {
        'manifest.json',
        'tracks/$_hashS.mp3',
        'tracks/$_hashC.mp3',
      });
    });
  });

  group('checkEntries', () {
    final exact = [
      'manifest.json',
      'tracks/$_hashS.mp3',
      'tracks/$_hashC.m4a',
    ];

    test('the exact set is accepted', () {
      final result = SongPackage.checkEntries(exact, _twoTracks);
      expect(
          result.when(success: (v) => v, failure: (_) => null), const Unit());
    });

    test('a missing track entry is corrupt', () {
      expect(
        _code(SongPackage.checkEntries(exact.take(2), _twoTracks)),
        'package.corrupt',
      );
    });

    test('an extra entry is corrupt', () {
      expect(
        _code(SongPackage.checkEntries([...exact, 'notes.txt'], _twoTracks)),
        'package.corrupt',
      );
    });

    for (final name in ['../x', '/abs', 'tracks\\x']) {
      test('the path "$name" is corrupt', () {
        expect(
          _code(SongPackage.checkEntries([...exact, name], _twoTracks)),
          'package.corrupt',
        );
      });
    }

    test('a duplicate entry name is corrupt', () {
      expect(
        _code(SongPackage.checkEntries(
          [...exact, 'tracks/$_hashS.mp3'],
          _twoTracks,
        )),
        'package.corrupt',
      );
    });

    test('two tracks sharing a hash need one entry, not two', () {
      final shared = _manifest([_track('t-s', _hashS), _track('t-a', _hashS)]);
      final one = ['manifest.json', 'tracks/$_hashS.mp3'];
      expect(_code(SongPackage.checkEntries(one, shared)), isNull);
      expect(
        _code(SongPackage.checkEntries([...one, 'tracks/$_hashS.mp3'], shared)),
        'package.corrupt',
      );
    });
  });

  group('accept', () {
    test('version 1 with a valid manifest is accepted as is', () {
      final result = SongPackage.accept(1, _twoTracks);
      expect(
        result.when(success: (m) => m, failure: (_) => null),
        same(_twoTracks),
      );
    });

    // NAI-18: version 2 carries Mezzo-soprano and Barítono; 1 still reads.
    test('version 2 with a valid manifest is accepted as is', () {
      final result = SongPackage.accept(2, _twoTracks);
      expect(
        result.when(success: (m) => m, failure: (_) => null),
        same(_twoTracks),
      );
    });

    // DIV-20: version 3 carries divisions; 1 and 2 still read.
    test('version 3 with a valid manifest is accepted as is', () {
      final result = SongPackage.accept(3, _twoTracks);
      expect(
        result.when(success: (m) => m, failure: (_) => null),
        same(_twoTracks),
      );
    });

    test('version 4 is newer-version', () {
      expect(_code(SongPackage.accept(4, _twoTracks)), 'package.newer-version');
    });

    test('version 4 is newer-version even with an invalid body', () {
      expect(
        _code(SongPackage.accept(4, _manifest(const []))),
        'package.newer-version',
      );
    });

    // DIV-22: bad divisions are refused as a corrupt file.
    ManifestTrack divided(String id, String sha, Naipe naipe, int? division,
            {String? custom, bool playback = false}) =>
        ManifestTrack(
          trackId: id,
          naipe: naipe,
          customNaipeName: custom,
          division: division,
          startDelayMs: 0,
          isPlayback: playback,
          sha256: sha,
          sizeBytes: 3000000,
          extension: 'mp3',
        );

    test('Soprano 1 and 2 are accepted', () {
      final m = _manifest([
        divided('s1', _hashS, Naipe.soprano, 1),
        divided('s2', _hashC, Naipe.soprano, 2),
      ]);
      expect(_code(SongPackage.accept(3, m)), isNull);
    });

    test('division 3 is corrupt', () {
      final m = _manifest([divided('s3', _hashS, Naipe.soprano, 3)]);
      expect(_code(SongPackage.accept(3, m)), 'package.corrupt');
    });

    test('a division on an extra naipe is corrupt', () {
      final m =
          _manifest([divided('x', _hashS, Naipe.custom, 1, custom: 'Solista')]);
      expect(_code(SongPackage.accept(3, m)), 'package.corrupt');
    });

    test('a division on the playback is corrupt', () {
      final m =
          _manifest([divided('pb', _hashS, Naipe.soprano, 1, playback: true)]);
      expect(_code(SongPackage.accept(3, m)), 'package.corrupt');
    });

    test('Soprano next to Soprano 2 is corrupt', () {
      final m = _manifest([
        divided('s', _hashS, Naipe.soprano, null),
        divided('s2', _hashC, Naipe.soprano, 2),
      ]);
      expect(_code(SongPackage.accept(3, m)), 'package.corrupt');
    });

    test('version 0 is corrupt', () {
      expect(_code(SongPackage.accept(0, _twoTracks)), 'package.corrupt');
    });

    test('33 tracks is corrupt', () {
      final many = _manifest([
        for (var i = 0; i < 33; i++)
          _track('t$i', i.toRadixString(16).padLeft(64, '0')),
      ]);
      expect(_code(SongPackage.accept(1, many)), 'package.corrupt');
    });

    test('32 tracks is accepted', () {
      final max = _manifest([
        for (var i = 0; i < 32; i++)
          _track('t$i', i.toRadixString(16).padLeft(64, '0')),
      ]);
      expect(_code(SongPackage.accept(1, max)), isNull);
    });

    test('zero tracks is corrupt', () {
      expect(
        _code(SongPackage.accept(1, _manifest(const []))),
        'package.corrupt',
      );
    });
  });

  group('fileName', () {
    test('a plain name gets the .cantae extension', () {
      expect(SongPackage.fileName('Ave Verum'), 'Ave Verum.cantae');
    });

    for (final char in ['/', '\\', ':', '*', '?', '"', '<', '>', '|']) {
      test('"$char" becomes "-"', () {
        expect(SongPackage.fileName('Ave${char}Verum'), 'Ave-Verum.cantae');
      });
    }

    test('control characters become "-"', () {
      expect(SongPackage.fileName('Ave\u0000Verum'), 'Ave-Verum.cantae');
      expect(SongPackage.fileName('Ave\tVerum'), 'Ave-Verum.cantae');
      expect(SongPackage.fileName('Ave\u001fVerum'), 'Ave-Verum.cantae');
    });

    test('surrounding spaces are trimmed', () {
      expect(SongPackage.fileName('  Ave Verum  '), 'Ave Verum.cantae');
    });

    test('an all-invalid name becomes musica.cantae', () {
      expect(SongPackage.fileName('/:*?'), 'musica.cantae');
    });
  });
}
