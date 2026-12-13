import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/studio/studio_draft.dart';

/// What one extraction run does to the song as it is now (STU-29, STU-61).
class ExtractionPlan {
  /// Segments not yet extracted, by [StudioSegment.order].
  final List<StudioSegment> segments;

  /// Targets that already have a track in the song, once each.
  final List<SegmentTarget> replaced;

  /// Output size at 192 kbps plus 10 %.
  final int estimatedBytes;

  const ExtractionPlan._(this.segments, this.replaced, this.estimatedBytes);

  static ExtractionPlan build(Song song, List<StudioSegment> segments) {
    final todo = segments
        .where((s) => s.status != SegmentStatus.extracted)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final tracks = [...song.tracks, if (song.playbackTrack case final p?) p];
    final replaced = {
      for (final s in todo)
        if (s.target case final t? when tracks.any(t.matchesTrack)) t,
    }.toList();
    final totalMs = todo.fold(0, (sum, s) => sum + s.endMs - s.startMs);
    // ms × bits/s ÷ 8 bits ÷ 1000 ms × 1.1, in integers.
    final bytes = totalMs * StudioLimits.outputBitrate * 11 ~/ 80000;
    return ExtractionPlan._(todo, replaced, bytes);
  }
}
