import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';

/// What this device's engine does to match the room state.
sealed class AlignmentAction {
  const AlignmentAction();
}

/// Play from [positionMs] starting at [atEpochMs] (this device's clock).
final class PlayFrom extends AlignmentAction {
  final int positionMs;
  final int atEpochMs;

  const PlayFrom(this.positionMs, this.atEpochMs);
}

/// Stay still at [positionMs] (paused or stopped).
final class HoldAt extends AlignmentAction {
  final int positionMs;

  const HoldAt(this.positionMs);
}

/// The room is playing but the song already reached its end.
final class Finished extends AlignmentAction {
  const Finished();
}

/// One path for every case: start ahead, late join, late message and back
/// from the network (REH-20/25/26/28/49).
abstract final class PlaybackAlignment {
  static AlignmentAction plan(
    RoomPlaybackState state, {
    required int nowMs,
    required int durationMs,
    int lateLeadMs = 300,
  }) {
    if (state.phase != RoomPhase.playing) {
      return HoldAt(state.anchorPositionMs);
    }
    if (state.positionAt(nowMs, durationMs) >= durationMs) {
      return const Finished();
    }
    if (state.anchorEpochMs > nowMs) {
      return PlayFrom(state.anchorPositionMs, state.anchorEpochMs);
    }
    final at = nowMs + lateLeadMs;
    return PlayFrom(state.positionAt(at, durationMs), at);
  }
}
