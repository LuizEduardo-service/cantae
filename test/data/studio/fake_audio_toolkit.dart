import 'dart:typed_data';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';

/// [AudioToolkit] without FFmpeg: answers from fields set by the test.
class FakeAudioToolkit implements AudioToolkit {
  /// Probe answer for every path; null means `studio.unreadable`.
  int? durationMs = 1200000;

  /// Waveform answer; null means it could not be drawn.
  Uint8List? peaks = Uint8List.fromList([0, 128, 255]);

  final probed = <String>[];

  @override
  Future<Result<int, StudioFailure>> probeDurationMs(String path) async {
    probed.add(path);
    final ms = durationMs;
    return ms == null
        ? Result.failure(StudioFailure(code: 'studio.unreadable'))
        : Result.success(ms);
  }

  @override
  Future<Result<Uint8List, StudioFailure>> waveform(
    String path, {
    required int peaksPerSecond,
  }) async {
    final p = peaks;
    return p == null
        ? Result.failure(StudioFailure(code: 'studio.unreadable'))
        : Result.success(p);
  }

  @override
  ExtractionJob extract({
    required String source,
    required int startMs,
    required int endMs,
    required String output,
  }) =>
      throw UnimplementedError();
}
