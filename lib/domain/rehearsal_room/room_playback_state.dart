enum RoomPhase { stopped, playing, paused }

/// The room's authoritative playback value, owned by the master (AD-016).
/// [anchorEpochMs] is in the clock of the device that receives the state.
final class RoomPlaybackState {
  final String? songId;

  /// Changes on every song change.
  final int songRevision;
  final RoomPhase phase;

  /// Timeline position at [anchorEpochMs].
  final int anchorPositionMs;
  final int anchorEpochMs;

  /// Grows on every transition; the newest state wins.
  final int stateRevision;

  const RoomPlaybackState({
    this.songId,
    this.songRevision = 0,
    this.phase = RoomPhase.stopped,
    this.anchorPositionMs = 0,
    this.anchorEpochMs = 0,
    this.stateRevision = 0,
  });

  /// Timeline position at [nowEpochMs]. While playing it runs from the anchor,
  /// limited to `[anchorPositionMs, durationMs]`; otherwise it is the anchor.
  int positionAt(int nowEpochMs, int durationMs) {
    if (phase != RoomPhase.playing) return anchorPositionMs;
    var position = anchorPositionMs + (nowEpochMs - anchorEpochMs);
    if (position > durationMs) position = durationMs;
    if (position < anchorPositionMs) position = anchorPositionMs;
    return position;
  }

  /// The same state in the clock of a device [offsetMs] ahead of this one.
  RoomPlaybackState shiftedBy(int offsetMs) => RoomPlaybackState(
        songId: songId,
        songRevision: songRevision,
        phase: phase,
        anchorPositionMs: anchorPositionMs,
        anchorEpochMs: anchorEpochMs + offsetMs,
        stateRevision: stateRevision,
      );
}
