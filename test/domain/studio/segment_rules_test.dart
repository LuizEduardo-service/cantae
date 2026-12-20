// Failure modes (written before the code, CLAUDE.md rule 3):
// check / canExtract (STU-15, STU-16, STU-18, STU-19, STU-62)
// 1. A segment of 499 ms not flagged `tooShort`, or one of exactly 500 ms
//    flagged: the minimum is 500 ms inclusive.
// 2. Two segments for the same target (same naipe, same custom id, or both
//    Playback) not both flagged `duplicateTarget`: one track would silently
//    overwrite the other.
// 3. A segment without target not flagged `noTarget`.
// 4. Overlap of different targets blocking the extraction: it is informative
//    only. Touching segments (end = next start, end exclusive) reported as
//    overlapping.
// 5. A segment ending exactly at the source end flagged `outOfBounds`
//    (STU-62), or one ending after it / starting before 0 not flagged.
// 6. canExtract true while a blocking issue exists, or when every segment was
//    already extracted (nothing to do).
// moveStart / moveEnd (STU-17)
// 7. A negative start or an end past the source accepted instead of
//    `time.out_of_range`.
// 8. An end not greater than the start accepted instead of `time.order`.
// 9. A valid move changing the other bound.
// newAt / canAdd (STU-10, STU-22)
// 10. A new segment near the end running past the source end; a new segment
//     that is not 10 s long, does not start at the playhead, or has a target.
// 11. A 17th segment allowed.

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/studio/segment_rules.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const _sourceMs = 300000;

StudioSegment _seg(
  String id,
  int startMs,
  int endMs, {
  SegmentTarget? target = const SegmentTarget.naipe(Naipe.soprano),
  SegmentStatus status = SegmentStatus.draft,
}) =>
    StudioSegment(
      id: id,
      startMs: startMs,
      endMs: endMs,
      target: target,
      status: status,
      order: 0,
    );

List<SegmentIssue> _issues(List<StudioSegment> segments, String id) =>
    SegmentRules.check(segments, _sourceMs)[id]!;

String? _code(Result<StudioSegment, ValidationFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

StudioSegment? _value(Result<StudioSegment, ValidationFailure> r) =>
    r.when(success: (s) => s, failure: (_) => null);

void main() {
  group('check', () {
    test('499 ms is tooShort and blocks extraction', () {
      final segments = [_seg('a', 1000, 1499)];
      expect(_issues(segments, 'a'), [SegmentIssue.tooShort]);
      expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
    });

    test('500 ms is accepted', () {
      final segments = [_seg('a', 1000, 1500)];
      expect(_issues(segments, 'a'), isEmpty);
      expect(SegmentRules.canExtract(segments, _sourceMs), isTrue);
    });

    for (final (label, target) in [
      ('the same naipe', const SegmentTarget.naipe(Naipe.tenor)),
      ('the same custom id', const SegmentTarget.custom('solista-1')),
      ('Playback', const SegmentTarget.playback()),
    ]) {
      test('two segments for $label are both duplicateTarget', () {
        final segments = [
          _seg('a', 0, 10000, target: target),
          _seg('b', 20000, 30000, target: target),
        ];
        expect(_issues(segments, 'a'), [SegmentIssue.duplicateTarget]);
        expect(_issues(segments, 'b'), [SegmentIssue.duplicateTarget]);
        expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
      });
    }

    test('a segment without target is noTarget and blocks extraction', () {
      final segments = [_seg('a', 0, 10000, target: null)];
      expect(_issues(segments, 'a'), [SegmentIssue.noTarget]);
      expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
    });

    test('overlap of different targets is flagged on both, not blocking', () {
      final segments = [
        _seg('a', 0, 10000),
        _seg('b', 9000, 20000, target: const SegmentTarget.naipe(Naipe.bass)),
      ];
      expect(_issues(segments, 'a'), [SegmentIssue.overlap]);
      expect(_issues(segments, 'b'), [SegmentIssue.overlap]);
      expect(SegmentRules.canExtract(segments, _sourceMs), isTrue);
    });

    test('touching segments (end = next start) do not overlap', () {
      final segments = [
        _seg('a', 0, 10000),
        _seg('b', 10000, 20000, target: const SegmentTarget.naipe(Naipe.bass)),
      ];
      expect(_issues(segments, 'a'), isEmpty);
      expect(_issues(segments, 'b'), isEmpty);
    });

    test('ending exactly at the source end is accepted (STU-62)', () {
      final segments = [_seg('a', 290000, _sourceMs)];
      expect(_issues(segments, 'a'), isEmpty);
      expect(SegmentRules.canExtract(segments, _sourceMs), isTrue);
    });

    test('ending after the source end is outOfBounds', () {
      final segments = [_seg('a', 290000, _sourceMs + 1)];
      expect(_issues(segments, 'a'), [SegmentIssue.outOfBounds]);
      expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
    });

    test('starting before 0 is outOfBounds', () {
      final segments = [_seg('a', -1, 10000)];
      expect(_issues(segments, 'a'), [SegmentIssue.outOfBounds]);
      expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
    });

    test('canExtract is false when every segment is already extracted', () {
      final segments = [
        _seg('a', 0, 10000, status: SegmentStatus.extracted),
        _seg(
          'b',
          10000,
          20000,
          target: const SegmentTarget.naipe(Naipe.bass),
          status: SegmentStatus.extracted,
        ),
      ];
      expect(SegmentRules.canExtract(segments, _sourceMs), isFalse);
    });

    test('canExtract is true when one valid segment is not extracted', () {
      final segments = [
        _seg('a', 0, 10000, status: SegmentStatus.extracted),
        _seg(
          'b',
          10000,
          20000,
          target: const SegmentTarget.naipe(Naipe.bass),
          status: SegmentStatus.failed,
        ),
      ];
      expect(SegmentRules.canExtract(segments, _sourceMs), isTrue);
    });
  });

  group('moveStart / moveEnd', () {
    final segment = _seg('a', 10000, 20000);

    test('a valid start moves the start only', () {
      final moved = _value(SegmentRules.moveStart(segment, 15000, _sourceMs))!;
      expect(moved.startMs, 15000);
      expect(moved.endMs, 20000);
      expect(moved.id, 'a');
      expect(moved.target, const SegmentTarget.naipe(Naipe.soprano));
    });

    test('a valid end moves the end only', () {
      final moved = _value(SegmentRules.moveEnd(segment, 25000, _sourceMs))!;
      expect(moved.startMs, 10000);
      expect(moved.endMs, 25000);
    });

    test('an end at the source end is accepted (STU-62)', () {
      final moved =
          _value(SegmentRules.moveEnd(segment, _sourceMs, _sourceMs))!;
      expect(moved.endMs, _sourceMs);
    });

    test('an end past the source end is time.out_of_range', () {
      expect(
        _code(SegmentRules.moveEnd(segment, _sourceMs + 1, _sourceMs)),
        'time.out_of_range',
      );
    });

    test('a negative start is time.out_of_range', () {
      expect(
        _code(SegmentRules.moveStart(segment, -1, _sourceMs)),
        'time.out_of_range',
      );
    });

    test('an end equal to or before the start is time.order', () {
      expect(
        _code(SegmentRules.moveEnd(segment, 10000, _sourceMs)),
        'time.order',
      );
      expect(
        _code(SegmentRules.moveEnd(segment, 9000, _sourceMs)),
        'time.order',
      );
    });

    test('a start equal to or after the end is time.order', () {
      expect(
        _code(SegmentRules.moveStart(segment, 20000, _sourceMs)),
        'time.order',
      );
      expect(
        _code(SegmentRules.moveStart(segment, 21000, _sourceMs)),
        'time.order',
      );
    });
  });

  group('newAt', () {
    test('starts at the playhead, lasts 10 s and has no target', () {
      final segment = SegmentRules.newAt(42000, _sourceMs, 'n');
      expect(segment.id, 'n');
      expect(segment.startMs, 42000);
      expect(segment.endMs, 52000);
      expect(segment.target, isNull);
      expect(segment.status, SegmentStatus.draft);
    });

    test('near the end clamps to the source end', () {
      final segment = SegmentRules.newAt(295000, _sourceMs, 'n');
      expect(segment.startMs, 295000);
      expect(segment.endMs, _sourceMs);
    });
  });

  group('canAdd', () {
    List<StudioSegment> many(int n) =>
        [for (var i = 0; i < n; i++) _seg('s$i', i * 1000, i * 1000 + 1000)];

    test('15 segments allow one more', () {
      expect(SegmentRules.canAdd(many(15)), isTrue);
    });

    test('16 segments block adding', () {
      expect(SegmentRules.canAdd(many(16)), isFalse);
    });
  });
}
