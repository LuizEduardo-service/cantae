// Failure modes (written before the code, CLAUDE.md rule 3):
// write (PKG-05, PKG-07)
// 1. `manifest.json` is not the first entry, or tracks are deflated: the
//    pack must hold manifest.json first and every entry stored (STORE).
// 2. A track file is missing: must be `package.build-failed`, leaving no
//    partial `.cantae` behind.
// open (PKG-12, PKG-13, PKG-17, PKG-18)
// 3. The file is not a ZIP: `package.corrupt`.
// 4. The ZIP has no manifest.json: `corrupt`.
// 5. manifest.json declares more than 1 MiB: `corrupt`, before it is read.
// 6. The ZIP holds a file the manifest does not list: `corrupt`.
// 7. An entry named "../evil" must be refused and never written outside
//    the staging folder.
// 8. A listed track is missing from the ZIP: `corrupt`.
// 9. One flipped byte in a track (same size): the hash does not match,
//    `corrupt`.
// 10. A track whose real data is longer than the size the ZIP and the
//     manifest declare: extraction must stop at that size, `corrupt`.
// 11. A WAV file named `.mp3`: the content decides, `corrupt`.
// 12. 33 tracks: over the room limit, `corrupt`.
// 13. formatVersion 4 (one above the current): `package.newer-version`.
// 14. Any failure leaves the staging folder behind: it must be deleted.
// 15. The ZIP work runs on the calling (UI) isolate: it must run in
//     Isolate.run, so no file lookup reaches the calling isolate.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cantae/data/package/package_manifest_json.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/infrastructure/files/zip_song_package_archive.dart';
import 'package:collection/collection.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Uint8List _mp3(int size, int seed) => Uint8List.fromList([
      ...ascii.encode('ID3'),
      for (var i = 3; i < size; i++) (i * 31 + seed) & 0xFF,
    ]);

Uint8List _wav(int size) => Uint8List.fromList([
      ...ascii.encode('RIFF'),
      0,
      0,
      0,
      0,
      ...ascii.encode('WAVE'),
      for (var i = 12; i < size; i++) i & 0xFF,
    ]);

String _sha(List<int> bytes) => crypto.sha256.convert(bytes).toString();

ManifestTrack _track(String id, Uint8List bytes, String ext, {int? size}) =>
    ManifestTrack(
      trackId: id,
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256: _sha(bytes),
      sizeBytes: size ?? bytes.length,
      extension: ext,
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

String? _code<S>(Result<S, PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

void main() {
  late Directory root;
  late String staging;
  const archive = ZipSongPackageArchive();

  final soprano = _mp3(4000, 1);
  final contralto = _mp3(3000, 2);

  setUp(() {
    root = Directory.systemTemp.createTempSync('cantae_zip');
    staging = p.join(root.path, 'cantae-import');
    // The importer creates staging before it opens a pack.
    Directory(staging).createSync();
    addTearDown(() => root.deleteSync(recursive: true));
  });

  String file(String name, List<int> bytes) {
    final f = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    return f.path;
  }

  /// A ZIP built by hand, entries stored, in the given order.
  String zip(String name, Map<String, List<int>> entries) {
    final a = Archive();
    for (final e in entries.entries) {
      a.add(ArchiveFile.noCompress(e.key, e.value.length, e.value));
    }
    return file(name, ZipEncoder().encodeBytes(a));
  }

  Map<String, List<int>> validEntries(
          RoomSongManifest m, Map<ManifestTrack, List<int>> bytes) =>
      {
        SongPackage.manifestEntry: PackageManifestJson.encode(m),
        for (final t in m.tracks) SongPackage.trackEntry(t): bytes[t]!,
      };

  Future<String?> openCode(String pack) async =>
      _code(await archive.open(pack, staging));

  void expectNoStaging() =>
      expect(Directory(staging).existsSync(), isFalse, reason: 'staging');

  group('write then open', () {
    test('a valid pack round-trips with manifest first, all stored', () async {
      final s = _track('t-s', soprano, 'mp3');
      final c = _track('t-c', contralto, 'mp3');
      final m = _manifest([s, c]);
      final out = p.join(root.path, 'Ave Verum Corpus.cantae');

      final written = await archive.write(out, PackageManifestJson.encode(m), {
        SongPackage.trackEntry(s): file('s.mp3', soprano),
        SongPackage.trackEntry(c): file('c.mp3', contralto),
      });
      expect(_code(written), isNull);

      final decoder = ZipDecoder();
      final zipped = decoder.decodeBytes(File(out).readAsBytesSync());
      expect(
        decoder.directory.fileHeaders.map((h) => h.filename).toList(),
        [
          'manifest.json',
          'tracks/${s.sha256}.mp3',
          'tracks/${c.sha256}.mp3',
        ],
      );
      expect(
        zipped.files.map((f) => f.compression).toSet(),
        {CompressionType.none},
      );

      final opened = (await archive.open(out, staging))
          .when(success: (v) => v, failure: (f) => fail(f.code));
      expect(opened.manifest.songId, 'ave-verum');
      expect(opened.manifest.name, 'Ave Verum Corpus');
      expect(
        opened.manifest.tracks.map((t) => (t.trackId, t.sha256)).toList(),
        [('t-s', s.sha256), ('t-c', c.sha256)],
      );
      final stagedS = opened.stagedPathByEntry[SongPackage.trackEntry(s)]!;
      final stagedC = opened.stagedPathByEntry[SongPackage.trackEntry(c)]!;
      expect(opened.stagedPathByEntry, hasLength(2));
      expect(p.equals(stagedS, p.join(staging, '${s.sha256}.mp3')), isTrue);
      expect(File(stagedS).readAsBytesSync(), soprano);
      expect(File(stagedC).readAsBytesSync(), contralto);
    });

    test('a missing track file fails to build and leaves no partial pack',
        () async {
      final s = _track('t-s', soprano, 'mp3');
      final out = p.join(root.path, 'Ave.cantae');
      final r = await archive.write(
        out,
        PackageManifestJson.encode(_manifest([s])),
        {SongPackage.trackEntry(s): p.join(root.path, 'sumiu.mp3')},
      );
      expect(_code(r), 'package.build-failed');
      expect(File(out).existsSync(), isFalse);
    });
  });

  group('open refuses', () {
    test('a file that is not a ZIP', () async {
      final pack = file('x.cantae', utf8.encode('Ave verum corpus, natum'));
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('a ZIP without manifest.json', () async {
      final s = _track('t-s', soprano, 'mp3');
      final pack = zip('x.cantae', {SongPackage.trackEntry(s): soprano});
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('a manifest over 1 MiB', () async {
      final s = _track('t-s', soprano, 'mp3');
      final json = jsonDecode(utf8.decode(
        PackageManifestJson.encode(_manifest([s])),
      )) as Map<String, Object?>;
      // Unknown keys are ignored, so only the size can refuse it.
      json['padding'] = 'a' * SongPackage.maxManifestBytes;
      final pack = zip('x.cantae', {
        SongPackage.manifestEntry: utf8.encode(jsonEncode(json)),
        SongPackage.trackEntry(s): soprano,
      });
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('an extra file', () async {
      final s = _track('t-s', soprano, 'mp3');
      final pack = zip('x.cantae', {
        ...validEntries(_manifest([s]), {s: soprano}),
        'notes.txt': utf8.encode('ensaio sábado'),
      });
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('an entry named ../evil, never written outside staging', () async {
      final s = _track('t-s', soprano, 'mp3');
      final pack = zip('x.cantae', {
        ...validEntries(_manifest([s]), {s: soprano}),
        '../evil': utf8.encode('evil'),
      });
      expect(await openCode(pack), 'package.corrupt');
      expect(File(p.join(root.path, 'evil')).existsSync(), isFalse);
      expectNoStaging();
    });

    test('a listed track missing from the ZIP', () async {
      final s = _track('t-s', soprano, 'mp3');
      final c = _track('t-c', contralto, 'mp3');
      final entries = validEntries(_manifest([s, c]), {
        s: soprano,
        c: contralto,
      })
        ..remove(SongPackage.trackEntry(c));
      expect(await openCode(zip('x.cantae', entries)), 'package.corrupt');
      expectNoStaging();
    });

    test('a flipped byte: the hash does not match', () async {
      final s = _track('t-s', soprano, 'mp3');
      final tampered = Uint8List.fromList(soprano)..[2000] ^= 0x01;
      final pack = zip('x.cantae', validEntries(_manifest([s]), {s: tampered}));
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('a track longer than its declared size', () async {
      // The ZIP and the manifest both say 3000 bytes; 4000 are stored.
      const declared = 3000;
      final s = _track('t-s', soprano, 'mp3', size: declared);
      final bytes = ZipEncoder().encodeBytes(Archive()
        ..add(ArchiveFile.noCompress(
          SongPackage.manifestEntry,
          PackageManifestJson.encode(_manifest([s])).length,
          PackageManifestJson.encode(_manifest([s])),
        ))
        ..add(ArchiveFile.noCompress(
          SongPackage.trackEntry(s),
          soprano.length,
          soprano,
        )));
      _patchUncompressedSize(bytes, SongPackage.trackEntry(s), declared);
      final pack = file('x.cantae', bytes);

      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('a WAV labelled mp3', () async {
      final wav = _wav(2000);
      final s = _track('t-s', wav, 'mp3');
      final pack = zip('x.cantae', validEntries(_manifest([s]), {s: wav}));
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('33 tracks', () async {
      final tracks = [
        for (var i = 0; i < 33; i++) _track('t-$i', _mp3(100, i), 'mp3'),
      ];
      final pack = zip('x.cantae', {
        SongPackage.manifestEntry: PackageManifestJson.encode(
          _manifest(tracks),
        ),
        for (var i = 0; i < 33; i++)
          SongPackage.trackEntry(tracks[i]): _mp3(100, i),
      });
      expect(await openCode(pack), 'package.corrupt');
      expectNoStaging();
    });

    test('format version 4 is newer-version', () async {
      final pack = zip('x.cantae', {
        SongPackage.manifestEntry: utf8.encode(jsonEncode({
          'formatVersion': 4,
          'pieces': <Object>[],
        })),
      });
      expect(await openCode(pack), 'package.newer-version');
      expectNoStaging();
    });
  });

  test(
      'write and open run off the calling isolate: no file lookup reaches '
      'the calling isolate IOOverrides (PKG-07, PKG-18)', () async {
    final s = _track('t-s', soprano, 'mp3');
    final source = file('s.mp3', soprano);
    final out = p.join(root.path, 'Ave.cantae');
    final counter = _CountingIOOverrides(root.path);

    final opened = await IOOverrides.runWithIOOverrides(() async {
      final w = await archive.write(
        out,
        PackageManifestJson.encode(_manifest([s])),
        {SongPackage.trackEntry(s): source},
      );
      expect(_code(w), isNull);
      return archive.open(out, staging);
    }, counter);

    expect(_code(opened), isNull);
    expect(File(p.join(staging, '${s.sha256}.mp3')).readAsBytesSync(), soprano);
    expect(counter.lookups, isEmpty);
  });
}

/// Sets the uncompressed size of [entry] in its local and central headers,
/// leaving the stored data as it is.
void _patchUncompressedSize(Uint8List zip, String entry, int size) {
  final name = utf8.encode(entry);
  final data = ByteData.sublistView(zip);
  var patched = 0;
  for (var i = 0; i + 46 < zip.length; i++) {
    final sig = data.getUint32(i, Endian.little);
    final (sizeAt, nameAt) = switch (sig) {
      0x04034b50 => (i + 22, i + 30),
      0x02014b50 => (i + 24, i + 46),
      _ => (-1, -1),
    };
    if (sizeAt < 0) continue;
    final nameLength =
        data.getUint16(sig == 0x04034b50 ? i + 26 : i + 28, Endian.little);
    if (nameLength != name.length) continue;
    final found = zip.sublist(nameAt, nameAt + nameLength);
    if (!const ListEquality().equals(found, name)) continue;
    data.setUint32(sizeAt, size, Endian.little);
    patched++;
  }
  expect(patched, 2, reason: 'local and central header patched');
}

/// Records every [File] or [Directory] made for a path under [root].
final class _CountingIOOverrides extends IOOverrides {
  _CountingIOOverrides(this.root);

  final String root;
  final lookups = <String>[];

  @override
  File createFile(String path) {
    if (p.isWithin(root, path)) lookups.add(path);
    return super.createFile(path);
  }

  @override
  Directory createDirectory(String path) {
    if (p.isWithin(root, path)) lookups.add(path);
    return super.createDirectory(path);
  }
}
