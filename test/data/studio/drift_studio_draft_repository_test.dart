import 'dart:io';

import 'package:cantae/data/studio/drift_studio_draft_repository.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (STU-47, STU-48, STU-50, STU-54):
// - a source field, a segment target (naipe, custom, Playback, none) or a
//   status is lost or altered on the way to the database and back;
// - segments come back out of order;
// - saving the segments twice appends instead of replacing;
// - discard leaves rows or the draft folder behind, touches the song, or
//   fails when there is no draft;
// - exists or load report a draft that is not there.
const _source = StudioSource(
  songId: 'ave',
  fileName: 'ensaio-geral.mp3',
  format: AudioFormat.mp3,
  durationMs: 1200000,
  sizeBytes: 28800000,
  sha256: 'f00d',
  hasWaveform: true,
);

const _segments = [
  StudioSegment(
    id: 'z-soprano',
    startMs: 0,
    endMs: 300000,
    target: SegmentTarget.naipe(Naipe.soprano),
    status: SegmentStatus.extracted,
    order: 0,
  ),
  StudioSegment(
    id: 'a-solista',
    startMs: 300000,
    endMs: 600500,
    target: SegmentTarget.custom('n-solista'),
    status: SegmentStatus.failed,
    order: 1,
  ),
  StudioSegment(
    id: 'm-playback',
    startMs: 600500,
    endMs: 900250,
    target: SegmentTarget.playback(),
    order: 2,
  ),
  StudioSegment(id: 'b-none', startMs: 900250, endMs: 1200000, order: 3),
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late Directory studioRoot;
  late DriftStudioDraftRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    studioRoot = Directory.systemTemp.createTempSync('cantae_studio_repo');
    repo = DriftStudioDraftRepository(db, resolveStudioRoot: () async {
      return studioRoot;
    });
    await db.into(db.songsTable).insert(SongsTableCompanion.insert(
          id: 'ave',
          name: 'Ave Verum Corpus',
          author: 'Mozart',
          version: '',
        ));
  });

  tearDown(() async {
    await db.close();
    if (studioRoot.existsSync()) studioRoot.deleteSync(recursive: true);
  });

  T ok<T>(Result<T, dynamic> r) =>
      r.when(success: (v) => v, failure: (f) => fail('$f'));

  test('load with no draft returns null', () async {
    expect(ok(await repo.load('ave')), isNull);
  });

  test('the source and every target kind and status round-trip in order',
      () async {
    ok(await repo.saveSource(_source));
    ok(await repo.saveSegments('ave', _segments));

    final draft = ok(await repo.load('ave'))!;
    expect(draft.source.songId, 'ave');
    expect(draft.source.fileName, 'ensaio-geral.mp3');
    expect(draft.source.format, AudioFormat.mp3);
    expect(draft.source.durationMs, 1200000);
    expect(draft.source.sizeBytes, 28800000);
    expect(draft.source.sha256, 'f00d');
    expect(draft.source.hasWaveform, isTrue);

    expect(draft.segments.map((s) => s.id),
        ['z-soprano', 'a-solista', 'm-playback', 'b-none']);
    expect(draft.segments.map((s) => s.order), [0, 1, 2, 3]);
    expect(draft.segments.map((s) => s.startMs), [0, 300000, 600500, 900250]);
    expect(
        draft.segments.map((s) => s.endMs), [300000, 600500, 900250, 1200000]);
    expect(draft.segments.map((s) => s.target), [
      const SegmentTarget.naipe(Naipe.soprano),
      const SegmentTarget.custom('n-solista'),
      const SegmentTarget.playback(),
      null,
    ]);
    expect(draft.segments.map((s) => s.status), [
      SegmentStatus.extracted,
      SegmentStatus.failed,
      SegmentStatus.draft,
      SegmentStatus.draft,
    ]);
  });

  test('a division target round-trips (DIV-18)', () async {
    ok(await repo.saveSource(_source));
    ok(await repo.saveSegments('ave', const [
      StudioSegment(
          id: 's2',
          startMs: 0,
          endMs: 300000,
          target: SegmentTarget.naipe(Naipe.soprano, division: 2),
          order: 0),
    ]));

    final draft = ok(await repo.load('ave'))!;
    expect(draft.segments.single.target,
        const SegmentTarget.naipe(Naipe.soprano, division: 2));
  });

  test('saving the segments twice keeps only the second list', () async {
    ok(await repo.saveSource(_source));
    ok(await repo.saveSegments('ave', _segments));
    ok(await repo.saveSegments('ave', [
      const StudioSegment(id: 'novo', startMs: 1000, endMs: 2000, order: 0),
    ]));

    final segments = ok(await repo.load('ave'))!.segments;
    expect(segments.map((s) => s.id), ['novo']);
    expect(segments.single.startMs, 1000);
    expect(segments.single.endMs, 2000);
  });

  test('discard removes the rows and the folder, and keeps the song', () async {
    ok(await repo.saveSource(_source));
    ok(await repo.saveSegments('ave', _segments));
    final folder = Directory(p.join(studioRoot.path, 'ave'))..createSync();
    File(p.join(folder.path, 'source.mp3')).writeAsBytesSync([1, 2, 3]);
    File(p.join(folder.path, 'waveform.bin')).writeAsBytesSync([4]);

    ok(await repo.discard('ave'));

    expect(ok(await repo.load('ave')), isNull);
    expect(await db.select(db.studioSegmentsTable).get(), isEmpty);
    expect(folder.existsSync(), isFalse);
    expect((await db.select(db.songsTable).getSingle()).id, 'ave');
  });

  test('discard with no draft succeeds', () async {
    expect((await repo.discard('ave')).isSuccess, isTrue);
  });

  test('exists is true only while the song has a draft', () async {
    expect(ok(await repo.exists('ave')), isFalse);
    ok(await repo.saveSource(_source));
    expect(ok(await repo.exists('ave')), isTrue);
  });
}
