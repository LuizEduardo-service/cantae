import 'dart:async';
import 'dart:io';

import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/data/studio/studio_source_importer.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/studio/segment_rules.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/segment_preview_player.dart';
import 'package:cantae/presentation/providers/song_detail_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_notifier.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:path/path.dart' as p;

import '../../data/studio/fake_audio_toolkit.dart';
import '../../infrastructure/audio/fakes/fake_just_audio_platform.dart';

// Failure modes (STU-02, 04, 09..12, 17, 20, 22, 30, 36, 43..48, 50, 53):
// - a song without draft does not land on Empty, or a draft whose source
//   file is gone lands on Editing instead of SourceMissing;
// - picking a file skips "Lendo o áudio…" (Reading), or a refused file
//   stays in Reading / shows no toast, or keeps a draft;
// - cancelling the picker changes the state or raises a toast;
// - a reopened draft loses its segments or its stored waveform;
// - a typed time that is malformed, negative, past the source or not after
//   the start moves the handle instead of flagging the field;
// - every drag step writes to the database instead of one save per pause,
//   or the last position is never saved;
// - "Adicionar trecho" ignores the playhead or the 16-segment cap; removing
//   or retargeting a segment is not saved;
// - "Extrair faixas" runs twice on a double tap, or runs with blocking
//   issues; "Sem espaço" leaves the Studio stuck in Extracting;
// - cancelling leaves the Studio in Extracting or loses segments;
// - after publishing, the library and the Detalhe still show the old song;
// - "Guardar para recortar depois" loses the draft, "Apagar arquivo-fonte"
//   keeps it or removes published tracks; "Tentar de novo" loses segments;
// - "Descartar rascunho" keeps files or rows;
// - leaving the Studio keeps the preview playing.
class _Picker implements TrackFilePicker {
  final results = <Result<PickedTrackFile?, StorageFailure>>[];

  @override
  Future<Result<PickedTrackFile?, StorageFailure>> pick() async =>
      results.removeAt(0);

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _FreeSpace implements FreeSpaceReader {
  int? bytes;

  @override
  Future<int?> freeBytes() async => bytes;
}

/// Counts segment saves; everything else goes to the real repository.
class _CountingDrafts implements StudioDraftRepository {
  _CountingDrafts(this.inner);

  final StudioDraftRepository inner;
  final saves = <List<StudioSegment>>[];

  @override
  Future<Result<Unit, StorageFailure>> saveSegments(
    String songId,
    List<StudioSegment> segments,
  ) {
    saves.add(segments);
    return inner.saveSegments(songId, segments);
  }

  @override
  Future<Result<StudioDraft?, StorageFailure>> load(String songId) =>
      inner.load(songId);

  @override
  Future<Result<Unit, StorageFailure>> saveSource(StudioSource source) =>
      inner.saveSource(source);

  @override
  Future<Result<Unit, StorageFailure>> discard(String songId) =>
      inner.discard(songId);

  @override
  Future<Result<bool, StorageFailure>> exists(String songId) =>
      inner.exists(songId);
}

List<int> _mp3() => [...'ID3'.codeUnits, 3, 0, ...List<int>.filled(4000, 7)];
List<int> _png() => [0x89, ...'PNG'.codeUnits, ...List<int>.filled(500, 1)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late Directory studio;
  late Directory tracks;
  late AppDatabase db;
  late FakeAudioToolkit toolkit;
  late _Picker picker;
  late _FreeSpace freeSpace;
  late FakeJustAudioPlatform audio;
  late ProviderContainer container;
  late _CountingDrafts drafts;
  var ids = 0;

  ProviderContainer newContainer() {
    final c = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      audioToolkitProvider.overrideWithValue(toolkit),
      freeSpaceReaderProvider.overrideWithValue(freeSpace),
      studioRootProvider.overrideWithValue(() async => studio),
      studioTempProvider
          .overrideWithValue(() async => Directory(p.join(dir.path, 'tmp'))),
      trackFilePickerProvider.overrideWithValue(picker),
      trackFileImporterProvider.overrideWithValue(
        TrackFileImporter(resolveRoot: () async => tracks),
      ),
      studioDraftRepositoryProvider.overrideWith((ref) => drafts =
          _CountingDrafts(DriftStudioDraftRepository(db,
              resolveStudioRoot: () async => studio))),
      newIdProvider.overrideWithValue(() => 'seg-${ids++}'),
      segmentPreviewFactoryProvider.overrideWithValue(() =>
          SegmentPreviewPlayer(
              AudioPlayer(handleAudioSessionActivation: false))),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cantae_studio_notifier');
    studio = Directory(p.join(dir.path, 'studio'))..createSync();
    tracks = Directory(p.join(dir.path, 'tracks'))..createSync();
    db = AppDatabase(NativeDatabase.memory());
    toolkit = FakeAudioToolkit();
    picker = _Picker();
    freeSpace = _FreeSpace();
    audio = FakeJustAudioPlatform();
    JustAudioPlatform.instance = audio;
    ids = 0;
    await db.into(db.songsTable).insert(SongsTableCompanion.insert(
        id: 'ave', name: 'Ave Verum Corpus', author: 'Mozart', version: ''));
    container = newContainer();
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  /// Keeps the autoDispose provider alive and records every state.
  List<StudioState> watch(ProviderContainer c) {
    final seen = <StudioState>[];
    c.listen<StudioState>(studioProvider('ave'), (_, s) => seen.add(s),
        fireImmediately: true);
    return seen;
  }

  StudioNotifier notifier([ProviderContainer? c]) =>
      (c ?? container).read(studioProvider('ave').notifier);
  StudioState state([ProviderContainer? c]) =>
      (c ?? container).read(studioProvider('ave'));

  Future<void> until(bool Function(StudioState s) done,
      [ProviderContainer? c]) async {
    for (var i = 0; i < 500 && !done(state(c)); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(state(c)), isTrue, reason: '${state(c)}');
  }

  PickedTrackFile file(String name, List<int> bytes) {
    final f = File(p.join(dir.path, name))..writeAsBytesSync(bytes);
    return PickedTrackFile(path: f.path, name: name);
  }

  /// Empty → Reading → Editing with the MP3 of 20 min.
  Future<StudioEditing> imported() async {
    watch(container);
    await until((s) => s is StudioEmpty);
    picker.results.add(Result.success(file('ensaio.mp3', _mp3())));
    await notifier().importSource();
    await until((s) => s is StudioEditing);
    return state() as StudioEditing;
  }

  Future<StudioEditing> withSegments(List<SegmentTarget?> targets) async {
    await imported();
    for (var i = 0; i < targets.length; i++) {
      notifier().setPlayhead(i * 300000);
      notifier().addSegment();
      if (targets[i] case final t?) notifier().setTarget('seg-$i', t);
    }
    await notifier().flush();
    return state() as StudioEditing;
  }

  Future<List<StudioSegment>> savedSegments() async =>
      (await drafts.load('ave')).when(
          success: (d) => d?.segments ?? const [],
          failure: (f) => fail(f.code));

  test('a song without draft opens Empty (STU-02)', () async {
    final seen = watch(container);
    await until((s) => s is StudioEmpty);

    expect(seen.first, isA<StudioLoading>());
    expect((state() as StudioEmpty).toast, isNull);
  });

  test('a picked file goes through Reading to Editing (STU-03, STU-04)',
      () async {
    final seen = watch(container);
    await until((s) => s is StudioEmpty);
    picker.results.add(Result.success(file('ensaio.mp3', _mp3())));

    await notifier().importSource();
    await until((s) => s is StudioEditing);

    expect(seen.map((s) => s.runtimeType),
        [StudioLoading, StudioEmpty, StudioReading, StudioEditing]);
    final editing = state() as StudioEditing;
    expect(editing.source.fileName, 'ensaio.mp3');
    expect(editing.source.durationMs, 1200000);
    expect(editing.peaks, [0, 128, 255]);
    expect(editing.segments, isEmpty);
    expect(
        await container.read(studioDraftExistsProvider('ave').future), isTrue);
  });

  test('an unreadable file goes back to Empty with its toast (STU-05)',
      () async {
    final seen = watch(container);
    await until((s) => s is StudioEmpty);
    picker.results.add(Result.success(file('foto.mp3', _png())));

    await notifier().importSource();
    await until((s) => s is StudioEmpty && s.toast != null);

    expect(seen.map((s) => s.runtimeType),
        [StudioLoading, StudioEmpty, StudioReading, StudioEmpty]);
    expect((state() as StudioEmpty).toast, StudioToast.unreadable);
    expect(
        await container.read(studioDraftExistsProvider('ave').future), isFalse);
  });

  test('a source over 60 min goes back to Empty with its toast (STU-06)',
      () async {
    watch(container);
    await until((s) => s is StudioEmpty);
    toolkit.durationMs = StudioLimits.maxSourceMs + 1;
    picker.results.add(Result.success(file('ensaio.mp3', _mp3())));

    await notifier().importSource();
    await until((s) => s is StudioEmpty && s.toast != null);

    expect((state() as StudioEmpty).toast, StudioToast.tooLarge);
  });

  test('cancelling the picker keeps the state with no toast (STU-09)',
      () async {
    final seen = watch(container);
    await until((s) => s is StudioEmpty);
    final before = state();
    picker.results.add(const Result.success(null));

    await notifier().importSource();

    expect(identical(state(), before), isTrue);
    expect(seen.map((s) => s.runtimeType), [StudioLoading, StudioEmpty]);
  });

  test(
      'a saved draft reopens in Editing with its segments and waveform '
      '(STU-48)', () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano), null]);
    toolkit.peaks = null; // Reopening must not compute it again (STU-08).

    final reopened = newContainer();
    watch(reopened);
    await until((s) => s is StudioEditing, reopened);

    final editing = state(reopened) as StudioEditing;
    expect(editing.source.fileName, 'ensaio.mp3');
    expect(editing.peaks, [0, 128, 255]);
    expect(editing.segments.map((s) => s.id), ['seg-0', 'seg-1']);
    expect(editing.segments.first.target,
        const SegmentTarget.naipe(Naipe.soprano));
  });

  test('a draft whose source file is gone opens SourceMissing (STU-53)',
      () async {
    await imported();
    File(StudioSourceImporter.sourcePath(studio, 'ave', AudioFormat.mp3))
        .deleteSync();

    final reopened = newContainer();
    watch(reopened);
    await until((s) => s is StudioSourceMissing, reopened);
  });

  test('SourceMissing → "Descartar rascunho" → Empty, draft gone', () async {
    await imported();
    File(StudioSourceImporter.sourcePath(studio, 'ave', AudioFormat.mp3))
        .deleteSync();
    final reopened = newContainer();
    watch(reopened);
    await until((s) => s is StudioSourceMissing, reopened);

    await notifier(reopened).discard();

    expect(state(reopened), isA<StudioEmpty>());
    expect(
        await reopened.read(studioDraftExistsProvider('ave').future), isFalse);
    expect(Directory(p.join(studio.path, 'ave')).existsSync(), isFalse);
  });

  test('SourceMissing → "Importar outro áudio" → Reading → Editing', () async {
    await imported();
    File(StudioSourceImporter.sourcePath(studio, 'ave', AudioFormat.mp3))
        .deleteSync();
    final reopened = newContainer();
    final seen = watch(reopened);
    await until((s) => s is StudioSourceMissing, reopened);
    picker.results.add(Result.success(file('outro.mp3', _mp3())));

    await notifier(reopened).importSource();
    await until((s) => s is StudioEditing, reopened);

    expect(
        seen.map((s) => s.runtimeType).skip(2), [StudioReading, StudioEditing]);
    expect((state(reopened) as StudioEditing).source.fileName, 'outro.mp3');
  });

  test('"Adicionar trecho" starts at the playhead, 10 s long (STU-10)',
      () async {
    await imported();
    notifier().setPlayhead(1195000);

    notifier().addSegment();

    final s = (state() as StudioEditing).segments.single;
    expect(s.startMs, 1195000);
    expect(s.endMs, 1200000, reason: 'capped at the source end');
    expect(s.target, isNull);
  });

  test('"Adicionar trecho" does nothing at 16 segments (STU-22)', () async {
    await imported();
    for (var i = 0; i < 17; i++) {
      notifier().addSegment();
    }

    final editing = state() as StudioEditing;
    expect(editing.segments, hasLength(16));
    expect(editing.canAdd, isFalse);
  });

  test('a drag moves the limit and the field shows it (STU-11)', () async {
    await withSegments([null]);

    notifier().move('seg-0', SegmentEdge.start, 1500);
    notifier().move('seg-0', SegmentEdge.end, 9000);

    final s = (state() as StudioEditing).segments.single;
    expect((s.startMs, s.endMs), (1500, 9000));
  });

  test('drags within 300 ms save once, with the last position (STU-47)',
      () async {
    await withSegments([null]);
    drafts.saves.clear();

    for (var ms = 100; ms <= 1000; ms += 100) {
      notifier().move('seg-0', SegmentEdge.start, ms);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(drafts.saves, hasLength(1));
    expect(drafts.saves.single.single.startMs, 1000);
    expect((await savedSegments()).single.startMs, 1000);
  });

  test('a valid typed time moves the handle (STU-12)', () async {
    await withSegments([null]);

    notifier().type('seg-0', SegmentEdge.end, '00:05.5');

    final editing = state() as StudioEditing;
    expect(editing.segments.single.endMs, 5500);
    expect(editing.isInvalid('seg-0', SegmentEdge.end), isFalse);
  });

  test(
      'an invalid typed time keeps the old value and flags the field '
      '(STU-17)', () async {
    await withSegments([null]);
    for (final (edge, text) in [
      (SegmentEdge.start, '5:00'), // not mm:ss.s
      (SegmentEdge.end, '20:00.1'), // after the source end
      (SegmentEdge.end, '00:00.0'), // not after the start
    ]) {
      notifier().type('seg-0', edge, text);

      final editing = state() as StudioEditing;
      expect((
        editing.segments.single.startMs,
        editing.segments.single.endMs
      ), (
        0,
        10000
      ), reason: text);
      expect(editing.isInvalid('seg-0', edge), isTrue, reason: text);
    }

    notifier().type('seg-0', SegmentEdge.end, '00:08.0');
    expect((state() as StudioEditing).isInvalid('seg-0', SegmentEdge.end),
        isFalse);
  });

  // Regression #1: fixing one end did not retry the other end's refused time.
  test('fixing the end retries the refused start', () async {
    await withSegments([null]);

    notifier().type('seg-0', SegmentEdge.start, '00:12.0'); // after the end
    expect((state() as StudioEditing).isInvalid('seg-0', SegmentEdge.start),
        isTrue);

    notifier().type('seg-0', SegmentEdge.end, '00:15.0');

    final editing = state() as StudioEditing;
    expect((editing.segments.single.startMs, editing.segments.single.endMs),
        (12000, 15000));
    expect(editing.isInvalid('seg-0', SegmentEdge.start), isFalse);
  });

  test('removing a segment takes it out and saves (STU-20)', () async {
    await withSegments([null, null]);

    notifier().remove('seg-0');
    await notifier().flush();

    expect((state() as StudioEditing).segments.map((s) => s.id), ['seg-1']);
    expect((await savedSegments()).map((s) => s.id), ['seg-1']);
  });

  test('a target is saved with the segment', () async {
    await withSegments([const SegmentTarget.playback()]);

    expect(
        (await savedSegments()).single.target, const SegmentTarget.playback());
  });

  test('"Extrair faixas" with a blocking issue does nothing', () async {
    await withSegments([null]);

    await notifier().extract();

    expect(state(), isA<StudioEditing>());
    expect(toolkit.extracted, isEmpty);
  });

  test(
      'Editing → Extracting → Result; the Detalhe and the library see the '
      'new tracks', () async {
    await withSegments([
      const SegmentTarget.naipe(Naipe.soprano),
      const SegmentTarget.naipe(Naipe.contralto),
    ]);
    final before = await container.read(songByIdProvider('ave').future);
    expect(
        before.when(success: (s) => s.tracks, failure: (_) => null), isEmpty);
    expect(await container.read(songsProvider.future), hasLength(1));
    final seen = watch(container);

    final first = notifier().extract();
    await notifier().extract(); // a double tap starts nothing more
    await first;
    await until((s) => s is StudioResult);

    expect(seen.whereType<StudioExtracting>().map((s) => s.segmentId),
        containsAllInOrder(['seg-0', 'seg-1']));
    expect(toolkit.extracted, hasLength(2));
    final result = state() as StudioResult;
    expect(result.created.map((s) => s.id), ['seg-0', 'seg-1']);
    expect(result.failed, isEmpty);
    expect(result.sourceKept, isNull);

    final after = await container.read(songByIdProvider('ave').future);
    expect(after.when(success: (s) => s.tracks.length, failure: (_) => 0), 2);
    final songs = await container.read(songsProvider.future);
    expect(songs.single.tracks, hasLength(2));
  });

  test('no space → back to Editing with its toast (STU-38)', () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);
    freeSpace.bytes = 0;

    await notifier().extract();

    final editing = state() as StudioEditing;
    expect(editing.toast, StudioToast.noSpace);
    expect(editing.segments, hasLength(1));
  });

  test('cancel → Editing with the segments intact (STU-36)', () async {
    final editing = await withSegments([
      const SegmentTarget.naipe(Naipe.soprano),
      const SegmentTarget.naipe(Naipe.contralto),
    ]);
    toolkit.holdId = 'seg-1';
    container.listen<StudioState>(studioProvider('ave'), (_, s) {
      if (s case StudioExtracting(segmentId: 'seg-1', percent: 50)) {
        notifier().cancelExtraction();
      }
    });

    await notifier().extract();
    await until((s) => s is StudioEditing);

    final after = state() as StudioEditing;
    expect(after.segments.map((s) => (s.id, s.status)), [
      ('seg-0', SegmentStatus.draft),
      ('seg-1', SegmentStatus.draft),
    ]);
    expect(after.segments.map((s) => s.target),
        editing.segments.map((s) => s.target));
    expect(
        (await container.read(songByIdProvider('ave').future))
            .when(success: (s) => s.tracks, failure: (_) => null),
        isEmpty);
  });

  test('leaving the Studio mid-extraction cancels it (STU-65)', () async {
    await withSegments([
      const SegmentTarget.naipe(Naipe.soprano),
      const SegmentTarget.naipe(Naipe.contralto),
    ]);
    toolkit.holdId = 'seg-1';
    final runs = Directory(p.join(dir.path, 'tmp', 'studio'));

    unawaited(notifier().extract());
    // 50 % = the held cut has written its half; leaving earlier races it.
    await until((s) =>
        s is StudioExtracting && s.segmentId == 'seg-1' && s.percent == 50);
    container.dispose();
    for (var i = 0; i < 200 && runs.listSync().isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(toolkit.cancelled, ['seg-1']);
    expect(runs.listSync(), isEmpty, reason: 'run folder deleted');
    expect(tracks.listSync(recursive: true), isEmpty);
    expect(
        (await newContainer().read(songByIdProvider('ave').future))
            .when(success: (s) => s.tracks, failure: (_) => null),
        isEmpty);
  });

  test('the replace sheet reads the song as it is now (STU-29, STU-30)',
      () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);
    final sop = File(p.join(tracks.path, 'sop.mp3'))..writeAsBytesSync([1]);
    await container.read(songRepositoryProvider).save(Song(
          id: 'ave',
          name: 'Ave Verum Corpus',
          author: 'Mozart',
          tracks: [
            SongTrack(id: 't', filePath: sop.path, naipe: Naipe.soprano)
          ],
        ));

    final plan = await notifier().plan();

    expect(plan!.replaced, [const SegmentTarget.naipe(Naipe.soprano)]);
    expect(state(), isA<StudioEditing>(), reason: 'nothing extracted');
    expect(toolkit.extracted, isEmpty);
  });

  test('"Guardar para recortar depois" keeps the draft (STU-45)', () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);
    await notifier().extract();
    await until((s) => s is StudioResult);

    await notifier().keepSource();

    expect((state() as StudioResult).sourceKept, isTrue);
    expect(
        await container.read(studioDraftExistsProvider('ave').future), isTrue);
    expect((await savedSegments()).single.status, SegmentStatus.extracted);
  });

  test(
      '"Apagar arquivo-fonte" discards the draft and keeps the tracks '
      '(STU-44)', () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);
    await notifier().extract();
    await until((s) => s is StudioResult);

    await notifier().deleteSource();

    expect((state() as StudioResult).sourceKept, isFalse);
    expect(
        await container.read(studioDraftExistsProvider('ave').future), isFalse);
    expect(Directory(p.join(studio.path, 'ave')).existsSync(), isFalse);
    final song = (await container.read(songRepositoryProvider).getById('ave'))
        .when(success: (s) => s, failure: (f) => fail(f.code));
    expect(song.tracks.single.naipe, Naipe.soprano);
    expect(File(song.tracks.single.filePath).existsSync(), isTrue);
  });

  test('nothing created → "Tentar de novo" goes back to Editing (STU-46)',
      () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);
    toolkit.failIds.add('seg-0');
    await notifier().extract();
    await until((s) => s is StudioResult);
    expect((state() as StudioResult).created, isEmpty);

    notifier().retry();

    final editing = state() as StudioEditing;
    expect(editing.segments.single.id, 'seg-0');
    expect(editing.segments.single.status, SegmentStatus.failed);
    expect(editing.canExtract, isTrue);
  });

  test(
      '"Descartar rascunho" from Editing removes it and keeps the song '
      '(STU-50)', () async {
    await withSegments([const SegmentTarget.naipe(Naipe.soprano)]);

    await notifier().discard();

    expect(state(), isA<StudioEmpty>());
    expect(await savedSegments(), isEmpty);
    expect(Directory(p.join(studio.path, 'ave')).existsSync(), isFalse);
    expect(
        (await container.read(songRepositoryProvider).getById('ave')).isSuccess,
        isTrue);
  });

  test(
      'preview follows the segment and leaving the Studio stops it '
      '(STU-23, STU-27)', () async {
    await withSegments([null]);

    await notifier().preview('seg-0');
    await until((s) => s is StudioEditing && s.playingId == 'seg-0');

    container.dispose();
    await Future<void>.delayed(Duration.zero);

    expect(audio.created.single.disposed, isTrue);
  });

  test('the last drag is saved when the Studio closes (STU-47)', () async {
    await withSegments([null]);

    notifier().move('seg-0', SegmentEdge.start, 2500);
    container.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect((await savedSegments()).single.startMs, 2500);
  });

  test('peaks are null when the source has no waveform (STU-63)', () async {
    toolkit.peaks = null;
    final editing = await imported();

    expect(editing.peaks, isNull);
    expect(editing.source.hasWaveform, isFalse);
  });

  test('SegmentRules issues are exposed per segment', () async {
    final editing = await withSegments([null]);

    expect(editing.issues['seg-0'], [SegmentIssue.noTarget]);
    expect(editing.canExtract, isFalse);
  });
}
