import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/studio/studio_draft.dart';

/// A problem shown on a segment. Every one blocks the extraction except
/// [overlap], which is informative (STU-19).
enum SegmentIssue { noTarget, tooShort, duplicateTarget, outOfBounds, overlap }

abstract final class SegmentRules {
  /// The issues of each segment, by segment id (empty when it has none).
  static Map<String, List<SegmentIssue>> check(
    List<StudioSegment> segments,
    int sourceMs,
  ) =>
      {for (final s in segments) s.id: _issuesOf(s, segments, sourceMs)};

  static List<SegmentIssue> _issuesOf(
    StudioSegment s,
    List<StudioSegment> all,
    int sourceMs,
  ) {
    final others = all.where((o) => o.id != s.id);
    return [
      if (s.target == null) SegmentIssue.noTarget,
      if (s.endMs - s.startMs < StudioLimits.minSegmentMs)
        SegmentIssue.tooShort,
      if (s.target != null && others.any((o) => o.target == s.target))
        SegmentIssue.duplicateTarget,
      if (s.startMs < 0 || s.endMs > sourceMs) SegmentIssue.outOfBounds,
      if (others.any((o) => o.target != s.target && _overlaps(s, o)))
        SegmentIssue.overlap,
    ];
  }

  // End is exclusive, so touching segments do not overlap.
  static bool _overlaps(StudioSegment a, StudioSegment b) =>
      a.startMs < b.endMs && b.startMs < a.endMs;

  /// No blocking issue and at least one segment still to extract.
  static bool canExtract(List<StudioSegment> segments, int sourceMs) =>
      segments.any((s) => s.status != SegmentStatus.extracted) &&
      check(segments, sourceMs).values.every(
            (issues) => issues.every((i) => i == SegmentIssue.overlap),
          );

  /// `time.out_of_range` outside `[0, sourceMs]`; `time.order` when the
  /// start would not be before the end (STU-17).
  static Result<StudioSegment, ValidationFailure> moveStart(
    StudioSegment segment,
    int ms,
    int sourceMs,
  ) =>
      _move(segment, ms, segment.endMs, sourceMs);

  static Result<StudioSegment, ValidationFailure> moveEnd(
    StudioSegment segment,
    int ms,
    int sourceMs,
  ) =>
      _move(segment, segment.startMs, ms, sourceMs);

  static Result<StudioSegment, ValidationFailure> _move(
    StudioSegment s,
    int startMs,
    int endMs,
    int sourceMs,
  ) {
    if (startMs < 0 || endMs > sourceMs) {
      return Result.failure(ValidationFailure(code: 'time.out_of_range'));
    }
    if (endMs <= startMs) {
      return Result.failure(ValidationFailure(code: 'time.order'));
    }
    return Result.success(
      StudioSegment(
        id: s.id,
        startMs: startMs,
        endMs: endMs,
        target: s.target,
        status: s.status,
        order: s.order,
      ),
    );
  }

  /// A segment without target from the playhead, 10 s long or up to the
  /// source end (STU-10).
  static StudioSegment newAt(
    int playheadMs,
    int sourceMs,
    String id, {
    int order = 0,
  }) {
    final end = playheadMs + StudioLimits.defaultSegmentMs;
    return StudioSegment(
      id: id,
      startMs: playheadMs,
      endMs: end < sourceMs ? end : sourceMs,
      order: order,
    );
  }

  /// False at 16 segments (STU-22).
  static bool canAdd(List<StudioSegment> segments) =>
      segments.length < StudioLimits.maxSegments;
}
