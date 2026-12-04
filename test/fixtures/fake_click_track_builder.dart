import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/metronome_config.dart';

/// A [ClickTrackBuilder] that writes nothing: it records each build and
/// returns a made-up path, or a failure while [fail] is set. Shared by the
/// rehearsal-room tests.
class FakeClickTrackBuilder implements ClickTrackBuilder {
  bool fail = false;
  final builds = <({String songId, MetronomeConfig config, int durationMs})>[];

  @override
  Future<Result<String, Failure>> build({
    required String songId,
    required MetronomeConfig config,
    required int durationMs,
  }) async {
    builds.add((songId: songId, config: config, durationMs: durationMs));
    if (fail) {
      return Result.failure(PlaybackFailure(code: 'click_track_build_failed'));
    }
    return Result.success('/tmp/metronome_${songId}_${config.bpm}.wav');
  }
}
