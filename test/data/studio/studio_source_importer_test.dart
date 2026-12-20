import 'dart:io';

import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/data/studio/studio_source_importer.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_audio_toolkit.dart';

// Failure modes (STU-03, STU-05, STU-06, STU-07, STU-08, STU-55, STU-63):
// - a file that is not MP3/AAC/M4A/WAV by content (a PNG named .mp3) is
//   accepted, or leaves a copy in the Studio folder;
// - a file the toolkit cannot decode is accepted, or leaves a copy behind;
// - a file over 400 MB is copied before it is refused;
// - a source over 60 minutes is accepted, or leaves its copy behind;
// - a waveform failure refuses an audio that decodes (it must only set
//   hasWaveform = false);
// - the waveform is not stored beside the source, so reopening recomputes;
// - the source row has a wrong name, format, duration, size or hash;
// - importing again keeps the old source file, waveform or segments;
// - the picker's temporary copies stay in the cache after the import;
// - the source lands outside the song's Studio folder.
class _Picker implements TrackFilePicker {
  _Picker(this.cache);

  final Directory cache;

  @override
  Future<Result<PickedTrackFile?, StorageFailure>> pick() =>
      throw UnimplementedError();

  /// Like Android: the chooser's copies live in the cache and go away.
  @override
  Future<void> releaseTemporaryFiles() async {
    for (final f in cache.listSync()) {
      f.deleteSync(recursive: true);
    }
  }
}

List<int> _mp3() => [...'ID3'.codeUnits, 3, 0, ...List<int>.filled(4000, 7)];
List<int> _wav() => [
      ...'RIFF'.codeUnits,
      0,
      0,
      0,
      0,
      ...'WAVE'.codeUnits,
      ...List<int>.filled(2000, 9),
    ];
List<int> _png() =>
    [0x89, ...'PNG'.codeUnits, 13, 10, 26, 10, ...List.filled(500, 1)];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late Directory cache;
  late Directory studioRoot;
  late AppDatabase db;
  late DriftStudioDraftRepository drafts;
  late FakeAudioToolkit toolkit;
  late StudioSourceImporter importer;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cantae_studio_import');
    cache = Directory(p.join(dir.path, 'cache'))..createSync();
    studioRoot = Directory(p.join(dir.path, 'library', 'studio'))
      ..createSync(recursive: true);
    db = AppDatabase(NativeDatabase.memory());
    drafts = DriftStudioDraftRepository(db,
        resolveStudioRoot: () async => studioRoot);
    toolkit = FakeAudioToolkit();
    importer = StudioSourceImporter(
      toolkit: toolkit,
      drafts: drafts,
      picker: _Picker(cache),
      resolveStudioRoot: () async => studioRoot,
    );
    await db.into(db.songsTable).insert(SongsTableCompanion.insert(
          id: 'ave',
          name: 'Ave Verum Corpus',
          author: 'Mozart',
          version: '',
        ));
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  PickedTrackFile picked(String name, List<int> bytes) {
    final f = File(p.join(cache.path, name))..writeAsBytesSync(bytes);
    return PickedTrackFile(path: f.path, name: name);
  }

  List<String> studioFiles() => studioRoot
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) =>
          p.relative(f.path, from: studioRoot.path).replaceAll('\\', '/'))
      .toList()
    ..sort();

  String code(Result<StudioSource, Failure> r) =>
      r.when(success: (_) => fail('accepted'), failure: (f) => f.code);

  Future<StudioDraft?> draft() async =>
      (await drafts.load('ave')).when(success: (d) => d, failure: (f) => null);

  test('an MP3 is copied with its duration, hash and waveform', () async {
    final bytes = _mp3();
    final result = await importer.import('ave', picked('ensaio.mp3', bytes));

    final source = result.when(success: (s) => s, failure: (f) => fail(f.code));
    expect(source.songId, 'ave');
    expect(source.fileName, 'ensaio.mp3');
    expect(source.format, AudioFormat.mp3);
    expect(source.durationMs, 1200000);
    expect(source.sizeBytes, bytes.length);
    expect(source.sha256, sha256.convert(bytes).toString());
    expect(source.hasWaveform, isTrue);

    expect(studioFiles(), ['ave/source.mp3', 'ave/waveform.bin']);
    expect(File(p.join(studioRoot.path, 'ave', 'source.mp3')).readAsBytesSync(),
        bytes);
    expect(
        File(p.join(studioRoot.path, 'ave', 'waveform.bin')).readAsBytesSync(),
        [0, 128, 255]);
    expect(
      StudioSourceImporter.sourcePath(studioRoot, 'ave', AudioFormat.mp3),
      p.join(studioRoot.path, 'ave', 'source.mp3'),
    );
    expect(StudioSourceImporter.waveformPath(studioRoot, 'ave'),
        p.join(studioRoot.path, 'ave', 'waveform.bin'));

    final saved = (await draft())!;
    expect(saved.source.durationMs, 1200000);
    expect(saved.source.hasWaveform, isTrue);
    expect(saved.segments, isEmpty);
    expect(cache.listSync(), isEmpty, reason: 'picker copies released');
  });

  test('PNG bytes named .mp3 → studio.unreadable, nothing kept', () async {
    final result = await importer.import('ave', picked('foto.mp3', _png()));

    expect(code(result), 'studio.unreadable');
    expect(studioFiles(), isEmpty);
    expect(await draft(), isNull);
    expect(cache.listSync(), isEmpty);
  });

  test('a file that does not decode → studio.unreadable, nothing kept',
      () async {
    toolkit.durationMs = null;
    final result = await importer.import('ave', picked('ensaio.mp3', _mp3()));

    expect(code(result), 'studio.unreadable');
    expect(studioFiles(), isEmpty);
    expect(await draft(), isNull);
  });

  test('400 MB + 1 → studio.too_large without copying', () async {
    final big = File(p.join(cache.path, 'grande.wav'));
    final raf = big.openSync(mode: FileMode.write)
      ..truncateSync(StudioLimits.maxSourceBytes + 1);
    raf.closeSync();

    final result = await importer.import(
        'ave', PickedTrackFile(path: big.path, name: 'grande.wav'));

    expect(code(result), 'studio.too_large');
    expect(studioFiles(), isEmpty);
    expect(toolkit.probed, isEmpty, reason: 'refused before decoding');
    expect(await draft(), isNull);
  });

  test('the limits are the spec values: 400 MB and 60 min', () {
    expect(StudioLimits.maxSourceBytes, 400 * 1024 * 1024);
    expect(StudioLimits.maxSourceMs, 3600000);
  });

  test('exactly 400 MB is accepted', () async {
    const size = 400 * 1024 * 1024;
    final big = File(p.join(cache.path, 'grande.wav'))
      ..writeAsBytesSync(_wav());
    final raf = big.openSync(mode: FileMode.append)..truncateSync(size);
    raf.closeSync();
    // Hashing 400 MB outruns the timeout when the full suite shares the disk.
    final fastImporter = StudioSourceImporter(
      toolkit: toolkit,
      drafts: drafts,
      picker: _Picker(cache),
      resolveStudioRoot: () async => studioRoot,
      hashFile: (_) async => 'hash',
    );

    final result = await fastImporter.import(
        'ave', PickedTrackFile(path: big.path, name: 'grande.wav'));

    final source = result.when(success: (s) => s, failure: (f) => fail(f.code));
    expect(source.sizeBytes, size);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('60 min + 1 ms → studio.too_large, nothing kept', () async {
    toolkit.durationMs = StudioLimits.maxSourceMs + 1;
    final result = await importer.import('ave', picked('ensaio.mp3', _mp3()));

    expect(code(result), 'studio.too_large');
    expect(studioFiles(), isEmpty);
    expect(await draft(), isNull);
  });

  test('exactly 60 min is accepted', () async {
    toolkit.durationMs = StudioLimits.maxSourceMs;
    final result = await importer.import('ave', picked('ensaio.mp3', _mp3()));

    expect(result.isSuccess, isTrue);
  });

  test('a waveform failure still accepts the source, hasWaveform = false',
      () async {
    toolkit.peaks = null;
    final result = await importer.import('ave', picked('ensaio.mp3', _mp3()));

    final source = result.when(success: (s) => s, failure: (f) => fail(f.code));
    expect(source.hasWaveform, isFalse);
    expect(studioFiles(), ['ave/source.mp3']);
    expect((await draft())!.source.hasWaveform, isFalse);
  });

  test('importing again replaces the old source and its segments', () async {
    await importer.import('ave', picked('ensaio.mp3', _mp3()));
    await drafts.saveSegments('ave', const [
      StudioSegment(
        id: 's1',
        startMs: 0,
        endMs: 300000,
        target: SegmentTarget.naipe(Naipe.soprano),
        order: 0,
      ),
    ]);
    toolkit
      ..durationMs = 600000
      ..peaks = Uint8List.fromList([9, 9]);

    final result = await importer.import('ave', picked('outro.wav', _wav()));

    expect(result.isSuccess, isTrue);
    expect(studioFiles(), ['ave/source.wav', 'ave/waveform.bin']);
    expect(
        File(p.join(studioRoot.path, 'ave', 'waveform.bin')).readAsBytesSync(),
        [9, 9]);
    final saved = (await draft())!;
    expect(saved.source.fileName, 'outro.wav');
    expect(saved.source.format, AudioFormat.wav);
    expect(saved.source.durationMs, 600000);
    expect(saved.segments, isEmpty);
  });

  test('a refused re-import keeps the previous draft', () async {
    await importer.import('ave', picked('ensaio.mp3', _mp3()));

    final result = await importer.import('ave', picked('foto.mp3', _png()));

    expect(code(result), 'studio.unreadable');
    expect(studioFiles(), ['ave/source.mp3', 'ave/waveform.bin']);
    expect((await draft())!.source.fileName, 'ensaio.mp3');
  });
}
