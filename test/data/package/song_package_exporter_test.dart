// Failure modes (written before the code, CLAUDE.md rule 3):
// PKG-03: a song with no tracks still builds a pack, or touches the disk.
// PKG-04: a track file that went missing throws, or leaves a partial
//         `.cantae` in the share folder; the archive's write error is lost.
// PKG-05: the ZIP holds more or fewer entries than the manifest and one
//         `tracks/<sha256>.<ext>` per hash, or a hash is wrong.
// PKG-06: the manifest carries the song's origin, its last rehearsal or a
//         file path.
// PKG-37: a second export leaves the first file in the share folder.
// PKG-01: an invalid file-name character reaches the pack's name.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/infrastructure/files/zip_song_package_archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

List<int> _mp3(int seed) => [
      ...ascii.encode('ID3'),
      for (var i = 3; i < 3000 + seed; i++) (i * 31 + seed) & 0xFF,
    ];

String _sha(List<int> bytes) => crypto.sha256.convert(bytes).toString();

void main() {
  late Directory root;
  late Directory temp;
  late SongPackageExporter exporter;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cantae_export');
    temp = Directory(p.join(root.path, 'tmp'))..createSync();
    exporter = SongPackageExporter(
      archive: const ZipSongPackageArchive(),
      resolveTemp: () async => temp,
    );
    addTearDown(() => root.deleteSync(recursive: true));
  });

  final naipes = [Naipe.soprano, Naipe.contralto, Naipe.tenor, Naipe.bass];

  /// "Ave Verum" with 4 tracks on disk, received and rehearsed, so the
  /// fields that must not travel are all set.
  Song aveVerum({String name = 'Ave Verum'}) {
    final tracks = <SongTrack>[];
    for (var i = 0; i < 4; i++) {
      final file = File(p.join(root.path, 'picked-$i.MP3'))
        ..writeAsBytesSync(_mp3(i));
      tracks.add(SongTrack(
        id: 'track-$i',
        filePath: file.path,
        naipe: naipes[i],
        startDelayMs: i * 10,
        fileName: '${naipes[i].name}.mp3',
      ));
    }
    return Song(
      id: 'song-ave-verum',
      name: name,
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: tracks,
      lyrics: const [LyricLine(text: 'Ave, ave verum corpus', onsetMs: 1200)],
      origin: SongOrigin.received,
      lastRehearsedAt: DateTime.utc(2026, 11, 30),
    );
  }

  String? codeOf<S>(Result<S, PackageFailure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  String pathOf(Result<String, PackageFailure> r) =>
      r.when(success: (v) => v, failure: (f) => fail(f.code));

  Directory shareDir() => Directory(p.join(temp.path, 'cantae-share'));

  test('the ZIP holds the manifest and one hash-named entry per track',
      () async {
    final song = aveVerum();
    final path = pathOf(await exporter.export(song));

    final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    final expected = {
      'manifest.json',
      for (var i = 0; i < 4; i++) 'tracks/${_sha(_mp3(i))}.mp3',
    };
    expect(zip.files.map((f) => f.name).toSet(), expected);
    expect(zip.files.length, 5);
    for (var i = 0; i < 4; i++) {
      final entry = zip.findFile('tracks/${_sha(_mp3(i))}.mp3')!;
      expect(_sha(entry.content), _sha(_mp3(i)));
    }
  });

  test('the manifest has no origin, last rehearsal or file path', () async {
    final path = pathOf(await exporter.export(aveVerum()));

    final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    final text = utf8.decode(zip.findFile('manifest.json')!.content);
    final json = jsonDecode(text) as Map<String, Object?>;
    final song = json['song']! as Map<String, Object?>;
    expect(json['formatVersion'], 2);
    expect(song['name'], 'Ave Verum');
    expect((song['tracks']! as List).length, 4);
    expect(text, isNot(contains('origin')));
    expect(text, isNot(contains('received')));
    expect(text, isNot(contains('lastRehearsed')));
    expect(text, isNot(contains('2026-11-30')));
    expect(text, isNot(contains('picked-')));
    expect(text, isNot(contains(root.path.replaceAll(r'\', r'\\'))));
  });

  test('a second export deletes the first file', () async {
    final first = pathOf(await exporter.export(aveVerum()));
    final second =
        pathOf(await exporter.export(aveVerum(name: 'Ave Verum Corpus')));

    expect(File(first).existsSync(), isFalse);
    expect(File(second).existsSync(), isTrue);
    expect(shareDir().listSync().map((e) => p.basename(e.path)),
        ['Ave Verum Corpus.cantae']);
  });

  test('a deleted track file fails build-failed and leaves no file', () async {
    final song = aveVerum();
    File(song.tracks[2].filePath).deleteSync();

    final result = await exporter.export(song);

    expect(codeOf(result), 'package.build-failed');
    expect(shareDir().existsSync() ? shareDir().listSync() : const [], isEmpty);
  });

  test('a song without tracks fails no-tracks and writes nothing', () async {
    final result = await exporter.export(
      const Song(id: 'song-empty', name: 'Ave Maria', author: 'Arcadelt'),
    );

    expect(codeOf(result), 'package.no-tracks');
    expect(shareDir().existsSync(), isFalse);
  });

  test('"Ave/Verum: 2" is shared as "Ave-Verum- 2.cantae"', () async {
    final path = pathOf(await exporter.export(aveVerum(name: 'Ave/Verum: 2')));

    expect(p.basename(path), 'Ave-Verum- 2.cantae');
    expect(p.dirname(path), shareDir().path);
  });
}
