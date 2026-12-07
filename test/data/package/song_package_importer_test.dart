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
// commit (PKG-14, PKG-19, PKG-25..27, PKG-36, PKG-40)
// 7. A new song is saved as received (read-only), or its tracks stay in
//    the staging instead of `library/tracks` (PKG-14, PKG-15).
// 8. A track already in the library is copied again (PKG-19).
// 9. "Manter as duas" reuses the original's ids, so the copy overwrites
//    the original's tracks, or the copy is not named "(cópia)" (PKG-25).
// 10. "Substituir" deletes the song row, so its rehearsal history goes, or
//     writes a null last rehearsal; the old file nobody uses stays (PKG-27).
// 11. "Ignorar" changes the library or leaves the staging (PKG-26).
// 12. A failed save leaves the files this import created, or deletes a
//     reused file another song needs; the failure is not `save-failed`
//     (PKG-40).
// 13. A custom naipe that the device already has ("barítono") is stored
//     again under another id (PKG-36).

import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/library/library_file_releaser.dart';
import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/data/package/song_package_importer.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_rehearsal_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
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

/// The library, except that every save fails.
class _SaveFails implements SongRepository {
  _SaveFails(this._inner);

  final SongRepository _inner;

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) async =>
      Result.failure(StorageFailure(code: 'song_save_failed'));

  @override
  Future<Result<Song, Failure>> getById(String id) => _inner.getById(id);

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() => _inner.getAll();

  @override
  Future<Result<Unit, Failure>> delete(String id) => _inner.delete(id);

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() => _inner.deleteAll();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      _inner.markRehearsed(id, at);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory root;
  late Directory deviceA;
  late Directory tempB;
  late Directory library;
  late AppDatabase db;
  late DriftSongRepository songs;
  late SongPackageImporter importer;

  SongPackageImporter importerWith(SongRepository repository) {
    var ids = 0;
    return SongPackageImporter(
      archive: const ZipSongPackageArchive(),
      songs: repository,
      customNaipes: DriftCustomNaipeRepository(db),
      trackFiles: TrackFileImporter(resolveRoot: () async => library),
      releaser: LibraryFileReleaser(
        repository: repository,
        resolveRoot: () async => library,
      ),
      newId: () => 'new-id-${ids++}',
      resolveTemp: () async => tempB,
    );
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('cantae_pkg_import');
    deviceA = Directory(p.join(root.path, 'a'))..createSync();
    tempB = Directory(p.join(root.path, 'b-tmp'))..createSync();
    library = Directory(p.join(root.path, 'b-docs', 'library', 'tracks'))
      ..createSync(recursive: true);
    db = AppDatabase(NativeDatabase.memory());
    songs = DriftSongRepository(db);
    importer = importerWith(songs);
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

  group('commit', () {
    Set<String> libraryFiles() =>
        library.listSync().map((e) => p.basename(e.path)).toSet();

    /// Puts A's file [seed] in B's library, as if B already had it.
    String inLibrary(int seed) =>
        (File(p.join(library.path, '${_sha(_mp3(seed))}.mp3'))
              ..writeAsBytesSync(_mp3(seed)))
            .path;

    Future<StagedImport> opened(Song song) async =>
        _valueOf(await importer.open(await packOf(song, 'pack.cantae')));

    test('a new song is saved as created with 4 tracks in library/tracks',
        () async {
      final staged = await opened(aveVerum());

      final id = _valueOf(await importer.commit(staged, null));

      expect(id, 'song-ave-verum');
      final saved = _valueOf(await songs.getById(id));
      expect(saved.origin, SongOrigin.created);
      expect(saved.name, 'Ave Verum');
      expect(saved.lyrics.single.text, 'Ave, ave verum corpus');
      expect(saved.tracks.map((t) => t.id),
          ['track-0', 'track-1', 'track-2', 'track-3']);
      for (var i = 0; i < 4; i++) {
        final path = saved.tracks[i].filePath;
        expect(path, p.join(library.path, '${_sha(_mp3(i))}.mp3'));
        expect(File(path).readAsBytesSync(), _mp3(i));
      }
      expect(libraryFiles().length, 4);
      expect(staging().existsSync(), isFalse);
    });

    test('a track already in the library is reused, not copied again',
        () async {
      final kept = inLibrary(0);
      final before = File(kept).statSync().modified;
      final staged = await opened(aveVerum());

      final id = _valueOf(await importer.commit(staged, null));

      final saved = _valueOf(await songs.getById(id));
      expect(saved.tracks.first.filePath, kept);
      expect(libraryFiles().length, 4);
      expect(libraryFiles().where((n) => n.endsWith('.part')), isEmpty);
      expect(File(kept).statSync().modified, before);
    });

    test('keep both: two songs with their tracks, the copy named (cópia)',
        () async {
      _valueOf(await songs.save(onDeviceB(aveVerum())));
      final staged = await opened(aveVerum(count: 5));
      expect(staged.arrival, PackageArrival.conflict);

      final id =
          _valueOf(await importer.commit(staged, PackageChoice.keepBoth));

      expect(id, isNot('song-ave-verum'));
      final all = _valueOf(await songs.getAll());
      expect(all.length, 2);
      final original = all.singleWhere((s) => s.id == 'song-ave-verum');
      final copy = all.singleWhere((s) => s.id == id);
      expect(original.name, 'Ave Verum');
      expect(original.tracks.length, 4);
      expect(copy.name, 'Ave Verum (cópia)');
      expect(copy.tracks.length, 5);
      expect(copy.origin, SongOrigin.created);
      expect(
        copy.tracks.map((t) => t.id).toSet().intersection(
              original.tracks.map((t) => t.id).toSet(),
            ),
        isEmpty,
      );
    });

    test(
        'replace: same id, new tracks, history and last rehearsal kept, '
        'the old unused file deleted', () async {
      for (var i = 0; i < 4; i++) {
        inLibrary(i);
      }
      final oldFile = inLibrary(9);
      final mine = onDeviceB(aveVerum());
      _valueOf(await songs.save(Song(
        id: mine.id,
        name: mine.name,
        author: mine.author,
        version: '2025',
        lyrics: mine.lyrics,
        tracks: [
          ...mine.tracks,
          SongTrack(id: 'old-solo', filePath: oldFile, naipe: Naipe.tenor),
        ],
      )));
      final rehearsed = DateTime.utc(2026, 11, 30, 20);
      _valueOf(await songs.markRehearsed(mine.id, rehearsed));
      final logs = DriftRehearsalRepository(db);
      _valueOf(await logs.add(RehearsalLog(
        id: 'log-1',
        songId: mine.id,
        startedAt: rehearsed,
        endedAt: rehearsed.add(const Duration(minutes: 12)),
        durationMs: 720000,
        mode: RehearsalMode.solo,
        maxParticipants: 1,
        loopCount: 3,
      )));
      final staged = await opened(aveVerum(count: 5));

      final id = _valueOf(await importer.commit(staged, PackageChoice.replace));

      expect(id, 'song-ave-verum');
      final all = _valueOf(await songs.getAll());
      expect(all.length, 1);
      final saved = all.single;
      expect(saved.version, 'SATB');
      expect(saved.tracks.map((t) => t.id),
          ['track-0', 'track-1', 'track-2', 'track-3', 'track-4']);
      expect(saved.lastRehearsedAt!.toUtc(), rehearsed);
      expect(_valueOf(await logs.getBySong(id)).length, 1);
      expect(File(oldFile).existsSync(), isFalse);
      expect(
          libraryFiles(), {for (var i = 0; i < 5; i++) '${_sha(_mp3(i))}.mp3'});
    });

    test('ignore: library unchanged, staging gone', () async {
      _valueOf(await songs.save(onDeviceB(aveVerum())));
      final staged = await opened(aveVerum(count: 5));

      final id = _valueOf(await importer.commit(staged, PackageChoice.ignore));

      expect(id, 'song-ave-verum');
      final all = _valueOf(await songs.getAll());
      expect(all.single.tracks.length, 4);
      expect(libraryFiles(), isEmpty);
      expect(staging().existsSync(), isFalse);
    });

    test(
        'a failing save: created files deleted, the reused file kept, '
        'save-failed', () async {
      final reused = inLibrary(1);
      final staged = await opened(aveVerum());

      final result = await importerWith(_SaveFails(songs)).commit(staged, null);

      expect(_codeOf(result), 'package.save-failed');
      expect(libraryFiles(), {p.basename(reused)});
      expect(_valueOf(await songs.getAll()), isEmpty);
      expect(staging().existsSync(), isFalse);
    });

    test('a custom naipe maps to the device naipe with the same name',
        () async {
      const device = CustomNaipe(id: 'dev-bari', name: 'barítono');
      _valueOf(await songs.save(Song(
        id: 'song-other',
        name: 'Jesus, alegria dos homens',
        author: 'J. S. Bach',
        tracks: [
          SongTrack(
            id: 'other-bari',
            filePath: inLibrary(7),
            naipe: Naipe.custom,
            customNaipe: device,
          ),
        ],
      )));
      final a = aveVerum();
      final song = Song(
        id: a.id,
        name: a.name,
        author: a.author,
        tracks: [
          SongTrack(
            id: 'track-bari',
            filePath: a.tracks.first.filePath,
            naipe: Naipe.custom,
            customNaipe: const CustomNaipe(id: 'a-bari', name: 'Barítono'),
          ),
        ],
      );
      final staged = await opened(song);

      final id = _valueOf(await importer.commit(staged, null));

      final saved = _valueOf(await songs.getById(id));
      expect(saved.tracks.single.customNaipe!.id, 'dev-bari');
      final naipes = _valueOf(await DriftCustomNaipeRepository(db).getAll());
      expect(naipes.map((n) => n.id), ['dev-bari']);
    });
  });
}
