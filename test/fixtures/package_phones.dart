import 'dart:convert';
import 'dart:io';

import 'package:cantae/data/library/library_file_releaser.dart';
import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/data/package/song_package_importer.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/package_import_notifier.dart';
import 'package:cantae/presentation/providers/room_providers.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'room_fakes.dart';

/// A fake MP3: the "ID3" header the content check wants, then [seed] bytes.
List<int> fakeMp3(int seed, {int length = 4000}) =>
    [...ascii.encode('ID3'), 3, 0, ...List<int>.filled(length, seed)];

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// The share sheet: keeps a copy of each shared file, since the next
/// export empties the share folder (PKG-37).
class CapturingSharer implements FileSharer {
  CapturingSharer(this.outbox);

  final Directory outbox;
  final shared = <File>[];

  @override
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  }) async {
    final copy = File(p.join(outbox.path, p.basename(path)));
    await File(path).copy(copy.path);
    shared.add(copy);
    return const Result.success(ShareOutcome.shared);
  }
}

/// The system chooser: hands out the queued files, like a person picking.
class QueuedPackagePicker implements SongPackagePicker {
  final queue = <File>[];

  @override
  Future<Result<PickedPackage?, PackageFailure>> pick() async {
    final file = queue.removeAt(0);
    return Result.success(
      PickedPackage(path: file.path, name: p.basename(file.path)),
    );
  }

  @override
  Future<void> releaseTemporaryFiles() async {}
}

/// One phone: its own in-memory database, library folder and temp folder;
/// real exporter, importer, ZIP archive and file importer; the share sheet
/// and the chooser replaced.
class PackagePhone {
  PackagePhone(this.name, Directory root)
      : library = Directory(p.join(root.path, name, 'library', 'tracks'))
          ..createSync(recursive: true),
        temp = Directory(p.join(root.path, name, 'tmp'))
          ..createSync(recursive: true),
        sharer = CapturingSharer(
          Directory(p.join(root.path, name, 'outbox'))
            ..createSync(recursive: true),
        ),
        db = AppDatabase(NativeDatabase.memory());

  final String name;
  final Directory library;
  final Directory temp;
  final CapturingSharer sharer;
  final picker = QueuedPackagePicker();
  final AppDatabase db;
  late final ProviderContainer container;

  Directory get staging => Directory(p.join(temp.path, 'cantae-import'));

  List<Override> get overrides => [
        appDatabaseProvider.overrideWithValue(db),
        localProfileRepositoryProvider.overrideWithValue(
          InMemoryLocalProfiles('$name-phone', displayName: name),
        ),
        trackFileImporterProvider.overrideWithValue(
          TrackFileImporter(resolveRoot: () async => library),
        ),
        libraryFileReleaserProvider.overrideWith(
          (ref) => LibraryFileReleaser(
            repository: ref.watch(songRepositoryProvider),
            resolveRoot: () async => library,
          ),
        ),
        songPackageExporterProvider.overrideWith(
          (ref) => SongPackageExporter(
            archive: ref.watch(songPackageArchiveProvider),
            resolveTemp: () async => temp,
          ),
        ),
        songPackageImporterProvider.overrideWith(
          (ref) => SongPackageImporter(
            archive: ref.watch(songPackageArchiveProvider),
            songs: ref.watch(songRepositoryProvider),
            customNaipes: ref.watch(customNaipeRepositoryProvider),
            trackFiles: ref.watch(trackFileImporterProvider),
            releaser: ref.watch(libraryFileReleaserProvider),
            newId: ref.watch(newIdProvider),
            resolveTemp: () async => temp,
          ),
        ),
        fileSharerProvider.overrideWithValue(sharer),
        songPackagePickerProvider.overrideWithValue(picker),
      ];

  /// Opens the real app on this phone.
  Future<void> launch(WidgetTester tester) async {
    container = ProviderContainer(overrides: overrides);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
  }

  /// Unmounts the app, so autoDispose providers close before the database.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await db.close();
  }

  /// Writes [song]'s track files into the library and saves it.
  Future<void> seed(WidgetTester tester, Song song, Map<String, List<int>> b) =>
      tester.runAsync(() async {
        for (final t in song.tracks) {
          await File(t.filePath).writeAsBytes(b[t.id]!);
        }
        final saved = await container.read(songRepositoryProvider).save(song);
        expect(saved.isSuccess, isTrue);
        container.invalidate(songsProvider);
      }).then((_) {});

  Future<List<Song>> songs(WidgetTester tester) async => (await tester
          .runAsync(() => container.read(songRepositoryProvider).getAll()))!
      .when(success: (s) => s, failure: (f) => fail(f.code));

  List<String> libraryFiles() =>
      library.listSync().map((e) => p.basename(e.path)).toList()..sort();
}

/// "Ave Verum" with 4 tracks and lyrics, its files in [library].
({Song song, Map<String, List<int>> bytes}) aveVerum(
  Directory library, {
  int tracks = 4,
  DateTime? lastRehearsedAt,
}) {
  const naipes = [Naipe.soprano, Naipe.contralto, Naipe.tenor, Naipe.bass];
  final bytes = <String, List<int>>{};
  final list = <SongTrack>[];
  for (var i = 0; i < tracks; i++) {
    final data = fakeMp3(i + 1);
    final id = 'track-$i';
    bytes[id] = data;
    list.add(SongTrack(
      id: id,
      filePath: p.join(library.path, '${sha256Hex(data)}.mp3'),
      naipe: naipes[i % naipes.length],
      startDelayMs: i * 100,
    ));
  }
  return (
    song: Song(
      id: 'song-ave-verum',
      name: 'Ave Verum',
      author: 'W. A. Mozart',
      version: '1',
      tracks: list,
      lastRehearsedAt: lastRehearsedAt,
      lyrics: const [
        LyricLine(text: 'Ave, ave verum corpus', onsetMs: 1200),
        LyricLine(text: 'Natum de Maria Virgine', onsetMs: 5400),
      ],
    ),
    bytes: bytes,
  );
}

Future<void> tapPackageE2e(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pump();
  await tester.tap(finder.last);
  await tester.pump();
}

/// Lets real file IO and isolates finish, pumping frames until [finder]
/// shows something.
Future<void> settlePackageE2e(
  WidgetTester tester,
  Finder Function() finder,
) async {
  for (var i = 0; i < 300 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    // A frame's worth of time, so a back transition can finish.
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Lets the last toast go away, so no timer is left pending.
Future<void> toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 3));
