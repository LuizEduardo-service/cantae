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
/// from the network (REH-20/25/26/28/49), and the loop breath (AD-019).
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
      return _breathAt(state, state.anchorEpochMs) ??
          PlayFrom(state.anchorPositionMs, state.anchorEpochMs);
    }
    final breath = _breathAt(state, nowMs);
    if (breath != null) return breath;
    final at = nowMs + lateLeadMs;
    return _breathAt(state, at) ??
        PlayFrom(state.positionAt(at, durationMs), at);
  }

  /// This device's instant of the next arrival at the loop end, after
  /// [nowMs]; `null` without a loop or when the room is not playing.
  static int? nextLoopJumpAt(
    RoomPlaybackState state, {
    required int nowMs,
    required int durationMs,
  }) {
    if (state.phase != RoomPhase.playing || !state.hasLoop) return null;
    final from = nowMs > state.anchorEpochMs ? nowMs : state.anchorEpochMs;
    final sinceEnd = _sinceLoopEnd(state, from);
    if (sinceEnd < 0) return from - sinceEnd;
    final cycle = _cycle(state);
    return from + cycle - sinceEnd % cycle;
  }

  /// `PlayFrom(loop start, breath end)` when [epochMs] falls inside a loop
  /// breath; otherwise `null`.
  static PlayFrom? _breathAt(RoomPlaybackState state, int epochMs) {
    if (!state.hasLoop) return null;
    final sinceEnd = _sinceLoopEnd(state, epochMs);
    if (sinceEnd < 0) return null;
    final k = sinceEnd % _cycle(state);
    if (k >= RoomPlaybackState.loopBreathMs) return null;
    return PlayFrom(
      state.loopStartMs!,
      epochMs + RoomPlaybackState.loopBreathMs - k,
    );
  }

  /// Unlooped time past the loop end at [epochMs] (negative before it).
  static int _sinceLoopEnd(RoomPlaybackState state, int epochMs) {
    final elapsed =
        epochMs > state.anchorEpochMs ? epochMs - state.anchorEpochMs : 0;
    return state.anchorPositionMs + elapsed - state.loopEndMs!;
  }

  static int _cycle(RoomPlaybackState state) =>
      state.loopEndMs! - state.loopStartMs! + RoomPlaybackState.loopBreathMs;
}
