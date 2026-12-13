import 'dart:typed_data';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/studio/studio_draft.dart';

/// Reads and cuts audio files (STU-32). Paths are always app-generated.
abstract class AudioToolkit {
  /// Duration of the decoded audio; `studio.unreadable` when it does not
  /// decode.
  Future<Result<int, StudioFailure>> probeDurationMs(String path);

  /// Peaks 0–255, [peaksPerSecond] of them per second of audio.
  Future<Result<Uint8List, StudioFailure>> waveform(
    String path, {
    required int peaksPerSecond,
  });

  /// Re-encodes `[startMs, endMs)` of [source] into [output].
  ExtractionJob extract({
    required String source,
    required int startMs,
    required int endMs,
    required String output,
  });
}

/// One running cut.
abstract class ExtractionJob {
  /// Milliseconds of output written so far.
  Stream<int> get progress;

  /// Completes once; `studio.cancelled` after [cancel].
  Future<Result<Unit, StudioFailure>> get done;

  void cancel();
}

/// The draft of each song, kept across app restarts (STU-47).
abstract class StudioDraftRepository {
  /// The song's draft, or null when it has none.
  Future<Result<StudioDraft?, StorageFailure>> load(String songId);

  Future<Result<Unit, StorageFailure>> saveSource(StudioSource source);

  /// Replaces every segment of the song's draft with [segments].
  Future<Result<Unit, StorageFailure>> saveSegments(
    String songId,
    List<StudioSegment> segments,
  );

  /// Deletes the draft's rows and its folder.
  Future<Result<Unit, StorageFailure>> discard(String songId);

  Future<Result<bool, StorageFailure>> exists(String songId);
}

/// Free space for the app's files (STU-38).
abstract class FreeSpaceReader {
  /// Null when the platform cannot tell; the caller must not block then.
  Future<int?> freeBytes();
}
