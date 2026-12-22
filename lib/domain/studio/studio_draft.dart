import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';

/// A refused or failed Studio operation. [code] is one of:
/// `studio.unreadable` (STU-05), `studio.too_large` (STU-06),
/// `studio.no_space` (STU-38), `studio.extract_failed` (STU-37),
/// `studio.cancelled` (STU-36), `studio.source_missing` (STU-53).
class StudioFailure extends Failure {
  StudioFailure({required super.code});
}

enum SegmentTargetKind { naipe, custom, playback }

/// Where a segment goes: a standard naipe, a custom naipe (by id) or the
/// Playback (STU-14). Equal by value.
class SegmentTarget {
  final SegmentTargetKind kind;

  /// Set only for [SegmentTargetKind.naipe]; never [Naipe.custom].
  final Naipe? naipe;

  /// Set only for [SegmentTargetKind.custom].
  final String? customNaipeId;

  /// 1 or 2 for a division of [naipe] (DIV-17); null for the whole naipe.
  final int? division;

  const SegmentTarget.naipe(Naipe this.naipe, {this.division})
      : kind = SegmentTargetKind.naipe,
        customNaipeId = null,
        assert(naipe != Naipe.custom, 'Use SegmentTarget.custom');

  const SegmentTarget.custom(String this.customNaipeId)
      : kind = SegmentTargetKind.custom,
        naipe = null,
        division = null;

  const SegmentTarget.playback()
      : kind = SegmentTargetKind.playback,
        naipe = null,
        customNaipeId = null,
        division = null;

  /// Whether [track] already fills this target in the song (STU-29).
  bool matchesTrack(SongTrack track) => switch (kind) {
        SegmentTargetKind.playback => track.isPlayback,
        SegmentTargetKind.naipe => !track.isPlayback &&
            track.naipe == naipe &&
            track.division == division,
        SegmentTargetKind.custom =>
          !track.isPlayback && track.customNaipe?.id == customNaipeId,
      };

  @override
  bool operator ==(Object other) =>
      other is SegmentTarget &&
      other.kind == kind &&
      other.naipe == naipe &&
      other.customNaipeId == customNaipeId &&
      other.division == division;

  @override
  int get hashCode => Object.hash(kind, naipe, customNaipeId, division);
}

enum SegmentStatus { draft, extracted, failed }

/// A cut of the source. [startMs] is inclusive and [endMs] exclusive, both
/// whole milliseconds (STU-13).
class StudioSegment {
  final String id;
  final int startMs;
  final int endMs;
  final SegmentTarget? target;
  final SegmentStatus status;
  final int order;

  const StudioSegment({
    required this.id,
    required this.startMs,
    required this.endMs,
    this.target,
    this.status = SegmentStatus.draft,
    required this.order,
  });
}

/// The source audio of a draft, copied into the Studio folder.
class StudioSource {
  final String songId;

  /// Display name as picked ("ensaio-geral.mp3").
  final String fileName;
  final AudioFormat format;
  final int durationMs;
  final int sizeBytes;
  final String sha256;
  final bool hasWaveform;

  const StudioSource({
    required this.songId,
    required this.fileName,
    required this.format,
    required this.durationMs,
    required this.sizeBytes,
    required this.sha256,
    required this.hasWaveform,
  });
}

/// One song's cut in progress: its source and its segments in order.
class StudioDraft {
  final StudioSource source;
  final List<StudioSegment> segments;

  const StudioDraft({required this.source, this.segments = const []});
}

abstract final class StudioLimits {
  static const int maxSourceBytes = 400 * 1024 * 1024;
  static const int maxSourceMs = 60 * 60 * 1000;
  static const int minSegmentMs = 500;
  static const int maxSegments = 16;
  static const int toleranceMs = 50;
  static const int defaultSegmentMs = 10000;
  static const int outputBitrate = 192000;
}
