import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/main.dart';
import 'package:cantae/presentation/providers/audio_playback_engine_provider.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../data/studio/fake_audio_toolkit.dart';
import 'package_phones.dart';
import 'recording_audio_engine.dart';

/// The system chooser for the Studio source: hands out the queued files.
class QueuedSourcePicker implements TrackFilePicker {
  final queue = <File>[];

  @override
  Future<Result<PickedTrackFile?, StorageFailure>> pick() async {
    final file = queue.removeAt(0);
    return Result.success(
      PickedTrackFile(path: file.path, name: p.basename(file.path)),
    );
  }

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _PlentyOfSpace implements FreeSpaceReader {
  @override
  Future<int?> freeBytes() async => 64 * 1024 * 1024 * 1024;
}

/// A [PackagePhone] with the Studio: its draft folder `library/studio/`,
/// the fake toolkit writing real files, a queued source chooser and an
/// audio engine that plays nothing (Alinhamento). The app can be closed
/// and booted again on the same database and folders.
class StudioPhone {
  StudioPhone(String name, Directory root)
      : phone = PackagePhone(name, root),
        studio = Directory(p.join(root.path, name, 'library', 'studio'));

  final PackagePhone phone;
  final Directory studio;
  final toolkit = FakeAudioToolkit();
  final picker = QueuedSourcePicker();
  final engine = RecordingAudioEngine()..durationOnLoad = 300000;
  late ProviderContainer container;

  Directory get library => phone.library;
  Directory get temp => phone.temp;

  List<Override> get overrides => [
        ...phone.overrides,
        trackFilePickerProvider.overrideWithValue(picker),
        audioToolkitProvider.overrideWithValue(toolkit),
        freeSpaceReaderProvider.overrideWithValue(_PlentyOfSpace()),
        studioRootProvider.overrideWithValue(() async {
          if (!studio.existsSync()) studio.createSync(recursive: true);
          return studio;
        }),
        studioTempProvider.overrideWithValue(() async => phone.temp),
        audioPlaybackEngineProvider.overrideWithValue(engine),
      ];

  /// Opens the real app on this phone, with [extra] overrides.
  Future<void> launch(
    WidgetTester tester, [
    List<Override> extra = const [],
  ]) async {
    container = ProviderContainer(overrides: [...overrides, ...extra]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const CantaeApp(),
    ));
  }

  /// Closes the app, keeping the database and the folders.
  Future<void> quit(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  }

  Future<void> close(WidgetTester tester) async {
    await quit(tester);
    await phone.db.close();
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

  Future<Song> song(WidgetTester tester, String id) async => (await tester
          .runAsync(() => container.read(songRepositoryProvider).getById(id)))!
      .when(success: (s) => s, failure: (f) => fail(f.code));

  List<String> libraryFiles() => phone.libraryFiles();

  /// Every file under [dir], relative and sorted.
  static List<String> files(Directory dir) => dir.existsSync()
      ? (dir
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => p.relative(f.path, from: dir.path).replaceAll('\\', '/'))
          .toList()
        ..sort())
      : const [];
}
