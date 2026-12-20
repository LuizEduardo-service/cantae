import 'dart:io';

import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/data/studio/studio_extractor.dart';
import 'package:cantae/data/studio/studio_source_importer.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/infrastructure/audio/ffmpeg_audio_toolkit.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/infrastructure/files/method_channel_free_space_reader.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../data/studio/fake_audio_toolkit.dart';

// Failure modes (STU-03, STU-35):
// - the importer or extractor is built with the real FFmpeg toolkit, the
//   real free-space channel or the real folders although the test overrode
//   them;
// - the extractor publishes through a different database than the song
//   repository the screens read;
// - the Studio draft is written to another database or folder;
// - resolving a provider in the app touches a plugin before it is used.
class _Picker implements TrackFilePicker {
  @override
  Future<Result<PickedTrackFile?, StorageFailure>> pick() async =>
      const Result.success(null);

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _FreeSpace implements FreeSpaceReader {
  @override
  Future<int?> freeBytes() async => null;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('an overridden container imports and extracts with the fakes', () async {
    final dir = Directory.systemTemp.createTempSync('cantae_studio_prov');
    addTearDown(() => dir.deleteSync(recursive: true));
    final studio = Directory(p.join(dir.path, 'studio'))..createSync();
    final tracks = Directory(p.join(dir.path, 'tracks'))..createSync();
    final temp = Directory(p.join(dir.path, 'tmp'))..createSync();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final toolkit = FakeAudioToolkit();
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      audioToolkitProvider.overrideWithValue(toolkit),
      freeSpaceReaderProvider.overrideWithValue(_FreeSpace()),
      studioRootProvider.overrideWithValue(() async => studio),
      studioTempProvider.overrideWithValue(() async => temp),
      trackFilePickerProvider.overrideWithValue(_Picker()),
      trackFileImporterProvider.overrideWithValue(
        TrackFileImporter(resolveRoot: () async => tracks),
      ),
    ]);
    addTearDown(container.dispose);
    final songs = container.read(songRepositoryProvider);
    await songs.save(const Song(id: 'ave', name: 'Ave', author: 'Mozart'));
    final picked = File(p.join(dir.path, 'ensaio.mp3'))
      ..writeAsBytesSync([...'ID3'.codeUnits, ...List.filled(100, 1)]);

    final imported = await container
        .read(studioSourceImporterProvider)
        .import('ave', PickedTrackFile(path: picked.path, name: 'ensaio.mp3'));
    expect(imported.isSuccess, isTrue);
    expect(File(p.join(studio.path, 'ave', 'source.mp3')).existsSync(), isTrue);

    final drafts = container.read(studioDraftRepositoryProvider);
    await drafts.saveSegments('ave', const [
      StudioSegment(
        id: 's1',
        startMs: 0,
        endMs: 300000,
        target: SegmentTarget.naipe(Naipe.soprano),
        order: 0,
      ),
    ]);
    final draft = (await drafts.load('ave'))
        .when(success: (d) => d!, failure: (f) => fail(f.code));
    final song = (await songs.getById('ave'))
        .when(success: (s) => s, failure: (f) => fail(f.code));

    final events =
        await container.read(studioExtractorProvider).run(song, draft).toList();

    expect((events.last as ExtractionFinished).created.single.id, 's1');
    expect(toolkit.extracted.single.endMs, 300000);
    final after = (await songs.getById('ave'))
        .when(success: (s) => s, failure: (f) => fail(f.code));
    expect(p.dirname(after.tracks.single.filePath), tracks.path);
    expect(Directory(p.join(temp.path, 'studio')).listSync(), isEmpty);
  });

  test('the default container resolves every provider without a plugin call',
      () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(audioToolkitProvider), isA<FfmpegAudioToolkit>());
    expect(container.read(freeSpaceReaderProvider),
        isA<MethodChannelFreeSpaceReader>());
    expect(container.read(studioDraftRepositoryProvider),
        isA<DriftStudioDraftRepository>());
    expect(container.read(studioSourceImporterProvider),
        isA<StudioSourceImporter>());
    expect(container.read(studioExtractorProvider), isA<StudioExtractor>());
  });
}
