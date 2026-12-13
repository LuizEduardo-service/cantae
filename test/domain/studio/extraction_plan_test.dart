// Failure modes (written before the code, CLAUDE.md rule 3):
// ExtractionPlan.build (STU-29, STU-61)
// 1. A target listed as replaced when the song has no track for it: a false
//    "Substituir faixas?" sheet.
// 2. A target with an existing track (standard naipe, custom naipe, Playback)
//    missing from `replaced`, or listed twice.
// 3. The plan reading an old copy of the song instead of the one passed in:
//    a track sent after the draft was made would be silently overwritten
//    (STU-61).
// 4. An already extracted segment extracted again, or counted in `replaced`.
// 5. Segments out of their order.
// 6. The estimate not following duration × 192 kbps / 8 × 1.1: the free space
//    check (STU-38) would let a run start that cannot finish.

import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/studio/extraction_plan.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const _soprano = SegmentTarget.naipe(Naipe.soprano);
const _bass = SegmentTarget.naipe(Naipe.bass);
const _solista = SegmentTarget.custom('solista-1');

const _sopranoTrack =
    SongTrack(id: 's', filePath: '/lib/s.m4a', naipe: Naipe.soprano);
const _bassTrack =
    SongTrack(id: 'b', filePath: '/lib/b.m4a', naipe: Naipe.bass);
const _solistaTrack = SongTrack(
  id: 'c',
  filePath: '/lib/c.m4a',
  naipe: Naipe.custom,
  customNaipe: CustomNaipe(id: 'solista-1', name: 'Solista'),
);

Song _song([List<SongTrack> tracks = const []]) => Song(
      id: 'ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      tracks: tracks,
    );

StudioSegment _seg(
  String id,
  SegmentTarget target, {
  int order = 0,
  int startMs = 0,
  int endMs = 10000,
  SegmentStatus status = SegmentStatus.draft,
}) =>
    StudioSegment(
      id: id,
      startMs: startMs,
      endMs: endMs,
      target: target,
      status: status,
      order: order,
    );

void main() {
  test('no existing track replaces nothing', () {
    final plan = ExtractionPlan.build(_song(), [
      _seg('a', _soprano),
      _seg('b', _bass, order: 1),
    ]);
    expect(plan.replaced, isEmpty);
  });

  test('Soprano and a custom naipe already present are each listed once', () {
    final plan = ExtractionPlan.build(
      _song([_sopranoTrack, _solistaTrack]),
      [
        _seg('a', _soprano),
        _seg('b', _bass, order: 1),
        _seg('c', _solista, order: 2),
      ],
    );
    expect(plan.replaced, [_soprano, _solista]);
  });

  test('the Playback track counts as existing', () {
    const song = Song(
      id: 'ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      playbackTrack: SongTrack(
        id: 'p',
        filePath: '/lib/p.m4a',
        naipe: Naipe.soprano,
        isPlayback: true,
      ),
    );
    final plan = ExtractionPlan.build(song, [
      _seg('a', const SegmentTarget.playback()),
    ]);
    expect(plan.replaced, [const SegmentTarget.playback()]);
  });

  test('a track added after the draft was made counts (STU-61)', () {
    final segments = [_seg('a', _soprano), _seg('b', _bass, order: 1)];
    expect(ExtractionPlan.build(_song(), segments).replaced, isEmpty);
    expect(
      ExtractionPlan.build(_song([_bassTrack]), segments).replaced,
      [_bass],
    );
  });

  test('extracted segments are skipped, the rest kept in order', () {
    final plan = ExtractionPlan.build(_song([_sopranoTrack]), [
      _seg('c', _solista, order: 2),
      _seg('a', _soprano, status: SegmentStatus.extracted),
      _seg('b', _bass, order: 1, status: SegmentStatus.failed),
    ]);
    expect(plan.segments.map((s) => s.id), ['b', 'c']);
    expect(plan.replaced, isEmpty);
  });

  test('a 5-minute segment is estimated at 7 920 000 bytes', () {
    final plan = ExtractionPlan.build(_song(), [
      _seg('a', _soprano, startMs: 60000, endMs: 360000),
    ]);
    expect(plan.estimatedBytes, 7920000);
  });
}
