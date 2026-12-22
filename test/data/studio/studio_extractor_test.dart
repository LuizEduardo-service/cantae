import 'dart:io';

import 'package:cantae/data/library/library_file_releaser.dart';
import 'package:cantae/data/library/song_tracks_saver.dart';
import 'package:cantae/data/library/track_file_importer.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/data/studio/studio_extractor.dart';
import 'package:cantae/data/studio/studio_source_importer.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_audio_toolkit.dart';

// Failure modes (STU-31..40, STU-61, STU-62):
// - a track is published before every segment ran, or one by one instead
//   of in one save;
// - a generated file is named after the source, not its hash, or keeps a
//   delay other than 0;
// - a replaced naipe keeps its old file on disk, or a kept naipe loses its
//   file or delay;
// - one segment off by more than 50 ms, or a toolkit error, stops the
//   others or gets published;
// - the extraction starts without the space it needs, or an unknown free
//   space blocks it;
// - cancel leaves the song changed, a file in the library, the run folder
//   (with FFmpeg's partial output) or segments marked as extracted;
// - a failed save leaves new files in the library or marks segments as
//   extracted;
// - progress events arrive out of order or without the segment.
class _FreeSpace implements FreeSpaceReader {
  int? bytes;

  @override
  Future<int?> freeBytes() async => bytes;
}

class _FailingSongRepository implements SongRepository {
  _FailingSongRepository(this._inner);
  final SongRepository _inner;

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) async =>
      Result.failure(StorageFailure(code: 'song_save_failed'));

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() => _inner.getAll();

  @override
  dynamic noSuchMethod(Invocation invocation) => _inner;
}

const _solista = CustomNaipe(id: 'n-solista', name: 'Solista');

const _source = StudioSource(
  songId: 'ave',
  fileName: 'ensaio-geral.mp3',
  format: AudioFormat.mp3,
  durationMs: 1200000,
  sizeBytes: 28800000,
  sha256: 'f00d',
  hasWaveform: true,
);

StudioSegment _seg(String id, int start, int end, SegmentTarget target,
        [int order = 0]) =>
    StudioSegment(
        id: id, startMs: start, endMs: end, target: target, order: order);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late Directory libraryRoot;
  late Directory studioRoot;
  late Directory temp;
  late AppDatabase db;
  late DriftSongRepository songs;
  late DriftStudioDraftRepository drafts;
  late FakeAudioToolkit toolkit;
  late _FreeSpace freeSpace;
  var ids = 0;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cantae_studio_extract');
    libraryRoot = Directory(p.join(dir.path, 'library', 'tracks'))
      ..createSync(recursive: true);
    studioRoot = Directory(p.join(dir.path, 'library', 'studio'))
      ..createSync(recursive: true);
    temp = Directory(p.join(dir.path, 'tmp'))..createSync();
    db = AppDatabase(NativeDatabase.memory());
    songs = DriftSongRepository(db);
    drafts = DriftStudioDraftRepository(db,
        resolveStudioRoot: () async => studioRoot);
    toolkit = FakeAudioToolkit();
    freeSpace = _FreeSpace();
    ids = 0;
    await songs.save(
        const Song(id: 'ave', name: 'Ave Verum Corpus', author: 'Mozart'));
    File(StudioSourceImporter.sourcePath(studioRoot, 'ave', AudioFormat.mp3))
      ..createSync(recursive: true)
      ..writeAsBytesSync([...'ID3'.codeUnits, 1, 2, 3]);
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  StudioExtractor extractor({SongRepository? saveTo}) => StudioExtractor(
        toolkit: toolkit,
        drafts: drafts,
        saver: SongTracksSaver(
          repository: saveTo ?? songs,
          importer: TrackFileImporter(resolveRoot: () async => libraryRoot),
          releaser: LibraryFileReleaser(
              repository: songs, resolveRoot: () async => libraryRoot),
          newId: () => 'track-${ids++}',
        ),
        freeSpace: freeSpace,
        customNaipes: DriftCustomNaipeRepository(db),
        resolveStudioRoot: () async => studioRoot,
        resolveTemp: () async => temp,
        newId: () => 'run-1',
      );

  Future<Song> song() async => (await songs.getById('ave'))
      .when(success: (s) => s, failure: (f) => fail(f.code));

  Future<Song> saveSong(List<SongTrack> tracks, {SongTrack? playback}) async {
    final s = Song(
      id: 'ave',
      name: 'Ave Verum Corpus',
      author: 'Mozart',
      tracks: tracks,
      playbackTrack: playback,
    );
    (await songs.save(s)).when(success: (_) {}, failure: (f) => fail(f.code));
    return song();
  }

  Future<StudioDraft> saveDraft(List<StudioSegment> segments) async {
    await drafts.saveSource(_source);
    await drafts.saveSegments('ave', segments);
    return (await drafts.load('ave'))
        .when(success: (d) => d!, failure: (f) => fail(f.code));
  }

  Future<List<StudioSegment>> savedSegments() async =>
      (await drafts.load('ave'))
          .when(success: (d) => d!.segments, failure: (f) => fail(f.code));

  String hashOf(String id) => sha256.convert(fakeM4a(id)).toString();

  List<String> libraryFiles() =>
      libraryRoot.listSync().map((e) => p.basename(e.path)).toList()..sort();

  bool runFolderGone() =>
      !Directory(p.join(temp.path, 'studio', 'run-1')).existsSync();

  test('4 segments become 4 tracks named by hash, delay 0, segments extracted',
      () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
      _seg('s-ten', 600000, 900000, const SegmentTarget.naipe(Naipe.tenor), 2),
      // Ends at the source's last millisecond (STU-62).
      _seg('s-pb', 900000, 1200000, const SegmentTarget.playback(), 3),
    ]);
    final before = await saveSong(const []);

    final events = await extractor().run(before, draft).toList();

    final finished = events.last as ExtractionFinished;
    expect(
        finished.created.map((s) => s.id), ['s-sop', 's-alt', 's-ten', 's-pb']);
    expect(finished.failed, isEmpty);

    final after = await song();
    expect(after.tracks.map((t) => t.naipe),
        [Naipe.soprano, Naipe.contralto, Naipe.tenor]);
    expect(after.tracks.map((t) => t.filePath), [
      p.join(libraryRoot.path, '${hashOf('s-sop')}.m4a'),
      p.join(libraryRoot.path, '${hashOf('s-alt')}.m4a'),
      p.join(libraryRoot.path, '${hashOf('s-ten')}.m4a'),
    ]);
    expect(after.tracks.map((t) => t.startDelayMs), [0, 0, 0]);
    expect(after.tracks.map((t) => t.fileName),
        ['Soprano.m4a', 'Contralto.m4a', 'Tenor.m4a']);
    expect(after.playbackTrack!.filePath,
        p.join(libraryRoot.path, '${hashOf('s-pb')}.m4a'));
    expect(after.playbackTrack!.startDelayMs, 0);
    expect(finished.song!.tracks.length, 3);

    expect(toolkit.extracted.map((e) => (e.startMs, e.endMs)), [
      (0, 300000),
      (300000, 600000),
      (600000, 900000),
      (900000, 1200000),
    ]);
    expect(toolkit.extracted.first.source,
        StudioSourceImporter.sourcePath(studioRoot, 'ave', AudioFormat.mp3));
    expect((await savedSegments()).map((s) => s.status),
        List.filled(4, SegmentStatus.extracted));
    expect(runFolderGone(), isTrue);
    expect(libraryFiles(), hasLength(4));
  });

  test(
      'a replaced naipe gets delay 0 and its old file is released; '
      'a kept naipe stays as it was', () async {
    final oldSoprano = File(p.join(libraryRoot.path, 'old-soprano.mp3'))
      ..writeAsBytesSync([1]);
    final oldSolista = File(p.join(libraryRoot.path, 'old-solista.mp3'))
      ..writeAsBytesSync([2]);
    final bass = File(p.join(libraryRoot.path, 'bass.mp3'))
      ..writeAsBytesSync([3]);
    final before = await saveSong([
      SongTrack(
          id: 't-sop',
          filePath: oldSoprano.path,
          naipe: Naipe.soprano,
          startDelayMs: 1200),
      SongTrack(
          id: 't-bass',
          filePath: bass.path,
          naipe: Naipe.bass,
          startDelayMs: 800),
      SongTrack(
          id: 't-sol',
          filePath: oldSolista.path,
          naipe: Naipe.custom,
          customNaipe: _solista,
          startDelayMs: 300),
    ]);
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-sol', 300000, 600000, const SegmentTarget.custom('n-solista'), 1),
    ]);

    await extractor().run(before, draft).toList();

    final after = await song();
    expect(after.tracks.map((t) => t.naipe),
        [Naipe.soprano, Naipe.bass, Naipe.custom]);
    expect(after.tracks[0].filePath,
        p.join(libraryRoot.path, '${hashOf('s-sop')}.m4a'));
    expect(after.tracks[0].startDelayMs, 0);
    expect(after.tracks[1].filePath, bass.path);
    expect(after.tracks[1].startDelayMs, 800);
    expect(after.tracks[2].customNaipe, _solista);
    expect(after.tracks[2].filePath,
        p.join(libraryRoot.path, '${hashOf('s-sol')}.m4a'));
    expect(after.tracks[2].startDelayMs, 0);
    expect(after.tracks[2].fileName, 'Solista.m4a');
    expect(oldSoprano.existsSync(), isFalse);
    expect(oldSolista.existsSync(), isFalse);
    expect(bass.existsSync(), isTrue);
  });

  // NAI-05: the new naipes get their own track and file name.
  // DIV-18: a division target makes a track with that division, named by it,
  // and replaces only that division.
  test('a segment to Soprano 2 adds a division 2 track and keeps Soprano 1',
      () async {
    final s1 = File(p.join(libraryRoot.path, 's1.mp3'))..writeAsBytesSync([1]);
    final before = await saveSong([
      SongTrack(
          id: 't-s1',
          filePath: s1.path,
          naipe: Naipe.soprano,
          startDelayMs: 300,
          division: 1),
    ]);
    final draft = await saveDraft([
      _seg('s-s2', 0, 300000,
          const SegmentTarget.naipe(Naipe.soprano, division: 2)),
    ]);

    await extractor().run(before, draft).toList();

    final after = await song();
    expect(after.tracks.map((t) => (t.naipe, t.division)),
        [(Naipe.soprano, 1), (Naipe.soprano, 2)]);
    expect(after.tracks[0].filePath, s1.path);
    expect(after.tracks[1].fileName, 'Soprano 2.m4a');
    expect(s1.existsSync(), isTrue);
  });

  test('Mezzo-soprano and Barítono segments become their naipes\' tracks',
      () async {
    final draft = await saveDraft([
      _seg('s-mz', 0, 300000, const SegmentTarget.naipe(Naipe.mezzoSoprano)),
      _seg(
          's-br', 300000, 600000, const SegmentTarget.naipe(Naipe.baritone), 1),
    ]);
    final before = await saveSong(const []);

    await extractor().run(before, draft).toList();

    final after = await song();
    expect(
        after.tracks.map((t) => t.naipe), [Naipe.mezzoSoprano, Naipe.baritone]);
    expect(after.tracks.map((t) => t.fileName),
        ['Mezzo-soprano.m4a', 'Barítono.m4a']);
  });

  test('a segment off by 51 ms fails; the others are published', () async {
    toolkit
      ..skewMs['s-alt'] = 51
      ..skewMs['s-ten'] = -50;
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
      _seg('s-ten', 600000, 900000, const SegmentTarget.naipe(Naipe.tenor), 2),
    ]);

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    final finished = events.last as ExtractionFinished;
    expect(finished.created.map((s) => s.id), ['s-sop', 's-ten']);
    expect(finished.failed.map((s) => s.id), ['s-alt']);
    expect((await song()).tracks.map((t) => t.naipe),
        [Naipe.soprano, Naipe.tenor]);
    expect((await savedSegments()).map((s) => s.status), [
      SegmentStatus.extracted,
      SegmentStatus.failed,
      SegmentStatus.extracted,
    ]);
    expect(
        libraryFiles(),
        [
          '${hashOf('s-sop')}.m4a',
          '${hashOf('s-ten')}.m4a',
        ]..sort());
    expect(runFolderGone(), isTrue);
  });

  // Regression: with no valid output the segments stayed `draft`, so the
  // draft lost which ones failed (STU-37, STU-46).
  test('every segment failing marks them failed and leaves the song', () async {
    toolkit.failIds.addAll(['s-sop', 's-alt']);
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
    ]);

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    final finished = events.last as ExtractionFinished;
    expect(finished.song, isNull);
    expect(finished.created, isEmpty);
    expect(finished.failed.map((s) => s.id), ['s-sop', 's-alt']);
    expect((await song()).tracks, isEmpty);
    expect((await savedSegments()).map((s) => s.status),
        [SegmentStatus.failed, SegmentStatus.failed]);
    expect(libraryFiles(), isEmpty);
  });

  test('a toolkit error fails that segment; the others are published',
      () async {
    toolkit.failIds.add('s-sop');
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
    ]);

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    final finished = events.last as ExtractionFinished;
    expect(finished.created.map((s) => s.id), ['s-alt']);
    expect(finished.failed.map((s) => s.id), ['s-sop']);
    expect((await song()).tracks.map((t) => t.naipe), [Naipe.contralto]);
    expect((await savedSegments()).map((s) => s.status),
        [SegmentStatus.failed, SegmentStatus.extracted]);
    expect(libraryFiles(), ['${hashOf('s-alt')}.m4a']);
    expect(runFolderGone(), isTrue);
  });

  test('free space below the estimate → studio.no_space, nothing started',
      () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
    ]);
    // 300 s at 192 kbps + 10 % = 7 920 000 bytes, plus the 50 MB margin.
    freeSpace.bytes = 7920000 + 50 * 1024 * 1024 - 1;

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    expect(events, hasLength(1));
    expect(
        (events.single as ExtractionRefused).failure.code, 'studio.no_space');
    expect(toolkit.extracted, isEmpty);
    expect((await song()).tracks, isEmpty);
    expect(Directory(p.join(temp.path, 'studio')).existsSync(), isFalse);
  });

  test('exactly enough free space runs', () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
    ]);
    freeSpace.bytes = 7920000 + 50 * 1024 * 1024;

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    expect(events.last, isA<ExtractionFinished>());
  });

  test('unknown free space does not block', () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
    ]);
    freeSpace.bytes = null;

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    expect((events.last as ExtractionFinished).created.single.id, 's-sop');
  });

  test(
      'cancel mid-run: song unchanged, no library file, run folder gone, '
      'segments still draft', () async {
    final bass = File(p.join(libraryRoot.path, 'bass.mp3'))
      ..writeAsBytesSync([3]);
    final before = await saveSong([
      SongTrack(
          id: 't-bass',
          filePath: bass.path,
          naipe: Naipe.bass,
          startDelayMs: 800),
    ]);
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
      _seg('s-ten', 600000, 900000, const SegmentTarget.naipe(Naipe.tenor), 2),
    ]);
    toolkit.holdId = 's-alt';
    final x = extractor();
    final events = <ExtractionEvent>[];

    await for (final e in x.run(before, draft)) {
      events.add(e);
      if (e case ExtractionProgress(segmentId: 's-alt', percent: 50)) {
        expect(
            File(p.join(temp.path, 'studio', 'run-1', 's-alt.m4a'))
                .existsSync(),
            isTrue,
            reason: 'partial output written');
        x.cancel();
      }
    }

    expect(events.last, isA<ExtractionCancelled>());
    expect(toolkit.extracted.map((e) => e.startMs), [0, 300000],
        reason: 'no segment starts after cancel');
    final after = await song();
    expect(after.tracks.map((t) => t.filePath), [bass.path]);
    expect(after.tracks.single.startDelayMs, 800);
    expect(libraryFiles(), ['bass.mp3']);
    expect(runFolderGone(), isTrue);
    expect((await savedSegments()).map((s) => s.status),
        List.filled(3, SegmentStatus.draft));
  });

  test('a failed save leaves no new file and the segments as draft', () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
    ]);
    final before = await saveSong(const []);

    final events = await extractor(saveTo: _FailingSongRepository(songs))
        .run(before, draft)
        .toList();

    final finished = events.last as ExtractionFinished;
    expect(finished.song, isNull);
    expect(finished.created, isEmpty);
    expect(finished.failed.map((s) => s.id), ['s-sop', 's-alt']);
    expect((await song()).tracks, isEmpty);
    expect(libraryFiles(), isEmpty);
    expect(runFolderGone(), isTrue);
    expect((await savedSegments()).map((s) => s.status),
        [SegmentStatus.draft, SegmentStatus.draft]);
  });

  test('progress events come in order, per segment, then the result', () async {
    final draft = await saveDraft([
      _seg('s-sop', 0, 300000, const SegmentTarget.naipe(Naipe.soprano)),
      _seg('s-alt', 300000, 600000, const SegmentTarget.naipe(Naipe.contralto),
          1),
    ]);

    final events =
        await extractor().run(await saveSong(const []), draft).toList();

    expect(
      events
          .whereType<ExtractionProgress>()
          .map((e) => (e.segmentId, e.percent)),
      [
        ('s-sop', 0),
        ('s-sop', 50),
        ('s-sop', 100),
        ('s-alt', 0),
        ('s-alt', 50),
        ('s-alt', 100),
      ],
    );
    expect(events.last, isA<ExtractionFinished>());
  });
}
