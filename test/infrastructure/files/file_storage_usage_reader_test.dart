import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/profile/storage_usage.dart';
import 'package:cantae/infrastructure/files/file_storage_usage_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (PRF-46, PRF-48, PRF-49):
// - a category counts another category's files, or misses nested files;
// - the database figure leaves out the -wal/-shm files;
// - a folder that does not exist yet (no tracks, no photo) fails the read;
// - the total differs from the sum of the categories;
// - an unreadable root escapes as an exception instead of
//   storage.usage-failed.
// - the folders are walked on the calling (UI) isolate instead of through
//   the off-isolate runner, which defaults to Isolate.run (PRF-49).
void main() {
  late Directory docs;
  late Directory temp;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('cantae_usage_docs');
    temp = Directory.systemTemp.createTempSync('cantae_usage_temp');
    addTearDown(() {
      docs.deleteSync(recursive: true);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
  });

  void write(String path, int bytes) {
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(List<int>.filled(bytes, 7));
  }

  StorageUsage usage(Result<StorageUsage, StorageFailure> r) =>
      r.when(success: (v) => v, failure: (f) => fail(f.code));

  FileStorageUsageReader reader() => FileStorageUsageReader(
        documents: () async => docs,
        temporary: () async => temp,
      );

  test('each category and the total', () async {
    write(p.join(docs.path, 'library', 'tracks', 'a.mp3'), 1000);
    write(p.join(docs.path, 'library', 'tracks', 'b.wav'), 2500);
    write(p.join(docs.path, 'cantae.sqlite'), 300);
    write(p.join(docs.path, 'cantae.sqlite-wal'), 40);
    write(p.join(docs.path, 'cantae.sqlite-shm'), 5);
    write(p.join(docs.path, 'profile', 'photo-1.png'), 700);
    write(p.join(temp.path, 'metronome_ave.wav'), 60);
    write(p.join(temp.path, 'file_picker', 'tenor.mp3'), 9);
    // Not one of the four categories: ignored.
    write(p.join(docs.path, 'other.txt'), 100000);

    final u = usage(await reader().read());

    expect(u.tracksBytes, 3500);
    expect(u.databaseBytes, 345);
    expect(u.photoBytes, 700);
    expect(u.tempBytes, 69);
    expect(u.total, 3500 + 345 + 700 + 69);
  });

  test('missing folders and files count as zero', () async {
    temp.deleteSync(recursive: true);

    final u = usage(await reader().read());

    expect(u.tracksBytes, 0);
    expect(u.databaseBytes, 0);
    expect(u.photoBytes, 0);
    expect(u.tempBytes, 0);
    expect(u.total, 0);
  });

  test('an unreadable root fails with storage.usage-failed', () async {
    final failing = FileStorageUsageReader(
      documents: () async => throw const FileSystemException('denied'),
      temporary: () async => temp,
    );

    final code = (await failing.read())
        .when(success: (_) => null, failure: (f) => f.code);

    expect(code, 'storage.usage-failed');
  });

  test(
      'the walk goes through the off-isolate runner, once per read '
      '(PRF-49)', () async {
    write(p.join(docs.path, 'library', 'tracks', 'a.mp3'), 1000);
    var runs = 0;
    final r = FileStorageUsageReader(
      documents: () async => docs,
      temporary: () async => temp,
      // Answers without walking: the figures can only come from here.
      run: (work) async {
        runs++;
        return [11, 22, 33, 44];
      },
    );

    final u = usage(await r.read());
    expect(runs, 1);
    expect(
      [u.tracksBytes, u.databaseBytes, u.photoBytes, u.tempBytes],
      [11, 22, 33, 44],
    );

    await r.read();
    expect(runs, 2);
  });

  test(
      'by default the walk runs off the calling isolate: no file lookup '
      'reaches the calling isolate IOOverrides (PRF-49)', () async {
    write(p.join(docs.path, 'library', 'tracks', 'a.mp3'), 1000);
    write(p.join(docs.path, 'cantae.sqlite'), 300);
    write(p.join(docs.path, 'profile', 'photo-1.png'), 700);
    write(p.join(temp.path, 'cut.part'), 60);
    final counter = _CountingIOOverrides(docs.path);

    // No `run`: the production default. A spawned isolate does not
    // inherit this zone's overrides; the calling isolate does.
    final u = usage(await IOOverrides.runWithIOOverrides(
      () => FileStorageUsageReader(
        documents: () async => docs,
        temporary: () async => temp,
      ).read(),
      counter,
    ));

    expect(
      [u.tracksBytes, u.databaseBytes, u.photoBytes, u.tempBytes],
      [1000, 300, 700, 60],
    );
    expect(counter.lookups, isEmpty);
  });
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
