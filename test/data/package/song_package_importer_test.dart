// Failure modes (written before the code, CLAUDE.md rule 3):
// open (PKG-12, PKG-13, PKG-16, PKG-17, PKG-29)
// 1. A stale staging folder from an earlier import mixes old files with the
//    new pack: staging must be emptied before the pack is opened.
// 2. A new song is written to the library while still only staged
//    (PKG-16): open must not save anything.
// 3. A pack identical to the library's song keeps its staging around, or
//    is reported as a conflict (PKG-29).
// 4. A pack with an extra track is taken for identical (PKG-20).
// 5. A corrupt pack is reported as anything but `package.corrupt`, or
//    leaves its staging behind (PKG-12, PKG-17).
// cancel (PKG-28)
// 6. Cancel leaves the staging behind, or changes the library.

import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/data/package/song_package_importer.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/files/zip_song_package_archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

List<int> _mp3(int seed) => [
      ...ascii.encode('ID3'),
      for (var i = 3; i < 2000 + seed; i++) (i * 31 + seed) & 0xFF,
    ];

String _sha(List<int> bytes) => crypto.sha256.convert(bytes).toString();

T _valueOf<T>(Result<T, Failure> r) =>
    r.when(success: (v) => v, failure: (f) => fail(f.code));

String? _codeOf<T>(Result<T, PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

const _naipes = [Naipe.soprano, Naipe.contralto, Naipe.tenor, Naipe.bass];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory root;
  late Directory deviceA;
  late Directory tempB;
  late Directory library;
  late AppDatabase db;
  late DriftSongRepository songs;
  late SongPackageImporter importer;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cantae_pkg_import');
    deviceA = Directory(p.join(root.path, 'a'))..createSync();
    tempB = Directory(p.join(root.path, 'b-tmp'))..createSync();
    library = Directory(p.join(root.path, 'b-docs', 'library', 'tracks'))
      ..createSync(recursive: true);
    db = AppDatabase(NativeDatabase.memory());
    songs = DriftSongRepository(db);
    importer = SongPackageImporter(
      archive: const ZipSongPackageArchive(),
      songs: songs,
      resolveTemp: () async => tempB,
    );
    addTearDown(() async {
      await db.close();
      root.deleteSync(recursive: true);
    });
  });

  Directory staging() => Directory(p.join(tempB.path, 'cantae-import'));

  /// Device A's "Ave Verum" with [count] tracks, files on A's disk.
  Song aveVerum({int count = 4}) => Song(
        id: 'song-ave-verum',
        name: 'Ave Verum',
        author: 'W. A. Mozart',
        version: 'SATB',
        tracks: [
          for (var i = 0; i < count; i++)
            SongTrack(
              id: 'track-$i',
              filePath: (File(p.join(deviceA.path, 'a-$i.mp3'))
                    ..writeAsBytesSync(_mp3(i)))
                  .path,
              naipe: i < 4 ? _naipes[i] : Naipe.soprano,
            ),
        ],
        lyrics: const [LyricLine(text: 'Ave, ave verum corpus', onsetMs: 1200)],
      );

  /// The song as device B keeps it: the same content in B's library.
  Song onDeviceB(Song song) => Song(
        id: song.id,
        name: song.name,
        author: song.author,
        version: song.version,
        lyrics: song.lyrics,
        tracks: [
          for (final t in song.tracks)
            SongTrack(
              id: t.id,
              filePath: p.join(library.path,
                  '${_sha(File(t.filePath).readAsBytesSync())}.mp3'),
              naipe: t.naipe,
            ),
        ],
      );

  /// A `.cantae` of [song] exported on device A, copied to [name].
  Future<String> packOf(Song song, String name) async {
    final exporter = SongPackageExporter(
      archive: const ZipSongPackageArchive(),
      resolveTemp: () async => deviceA,
    );
    final out = _valueOf(await exporter.export(song));
    return File(out).copySync(p.join(root.path, name)).path;
  }

  test('an empty library: isNew, staging kept, no song row', () async {
    final pack = await packOf(aveVerum(), 'ave.cantae');
    final stale = File(p.join(staging().path, 'stale.mp3'))
      ..createSync(recursive: true);

    final staged = _valueOf(await importer.open(pack));

    expect(staged.arrival, PackageArrival.isNew);
    expect(staged.existing, isNull);
    expect(staged.manifest.name, 'Ave Verum');
    expect(staged.manifest.tracks.length, 4);
    expect(stale.existsSync(), isFalse);
    expect(staged.staged.length, 4);
    for (var i = 0; i < 4; i++) {
      final path = staged.staged['tracks/${_sha(_mp3(i))}.mp3']!;
      expect(p.isWithin(staging().path, path), isTrue);
      expect(File(path).readAsBytesSync(), _mp3(i));
    }
    expect(_valueOf(await songs.getAll()), isEmpty);
  });

  test('the same song: identical, staging gone', () async {
    final song = aveVerum();
    final pack = await packOf(song, 'ave.cantae');
    _valueOf(await songs.save(onDeviceB(song)));

    final staged = _valueOf(await importer.open(pack));

    expect(staged.arrival, PackageArrival.identical);
    expect(staged.existing!.id, 'song-ave-verum');
    expect(staging().existsSync(), isFalse);
  });

  test('an extra track: conflict, existing song returned', () async {
    _valueOf(await songs.save(onDeviceB(aveVerum())));
    final pack = await packOf(aveVerum(count: 5), 'ave-5.cantae');

    final staged = _valueOf(await importer.open(pack));

    expect(staged.arrival, PackageArrival.conflict);
    expect(staged.existing!.tracks.length, 4);
    expect(staged.manifest.tracks.length, 5);
    expect(staging().existsSync(), isTrue);
  });

  test('a corrupt pack: corrupt, staging gone, library unchanged', () async {
    final pack = File(p.join(root.path, 'ruim.cantae'))
      ..writeAsBytesSync(utf8.encode('isto não é um zip'));

    final result = await importer.open(pack.path);

    expect(_codeOf(result), 'package.corrupt');
    expect(staging().existsSync(), isFalse);
    expect(_valueOf(await songs.getAll()), isEmpty);
  });

  test('cancel: staging gone, library unchanged', () async {
    final mine = onDeviceB(aveVerum());
    _valueOf(await songs.save(mine));
    final pack = await packOf(aveVerum(count: 5), 'ave-5.cantae');
    final staged = _valueOf(await importer.open(pack));

    await importer.cancel(staged);

    expect(staging().existsSync(), isFalse);
    final all = _valueOf(await songs.getAll());
    expect(all.map((s) => s.id), ['song-ave-verum']);
    expect(all.single.tracks.length, 4);
  });
}
