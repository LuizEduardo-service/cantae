enum RoomPhase { stopped, playing, paused }

/// The room's authoritative playback value, owned by the master (AD-016).
/// [anchorEpochMs] is in the clock of the device that receives the state.
final class RoomPlaybackState {
  /// Each loop repetition holds this long at the loop start before playing
  /// the section again (AD-019).
  static const loopBreathMs = 500;

  final String? songId;

  /// Changes on every song change.
  final int songRevision;
  final RoomPhase phase;

  /// Timeline position at [anchorEpochMs].
  final int anchorPositionMs;
  final int anchorEpochMs;

  /// Grows on every transition; the newest state wins.
  final int stateRevision;

  /// The room loop: both set or both null.
  final int? loopStartMs;
  final int? loopEndMs;

  /// The room metronome (the click plays on every ready device).
  final bool metronomeOn;

  const RoomPlaybackState({
    this.songId,
    this.songRevision = 0,
    this.phase = RoomPhase.stopped,
    this.anchorPositionMs = 0,
    this.anchorEpochMs = 0,
    this.stateRevision = 0,
    this.loopStartMs,
    this.loopEndMs,
    this.metronomeOn = false,
  });

  bool get hasLoop => loopStartMs != null && loopEndMs != null;

  /// Timeline position at [nowEpochMs]. While playing it runs from the anchor,
  /// limited to `[anchorPositionMs, durationMs]`; otherwise it is the anchor.
  /// With a loop, once the loop end is reached each repetition holds
  /// [loopBreathMs] at the loop start and then plays the section again
  /// (`k = e mod C`, `C = (end − start) + loopBreathMs`).
  int positionAt(int nowEpochMs, int durationMs) {
    if (phase != RoomPhase.playing) return anchorPositionMs;
    var position = anchorPositionMs + (nowEpochMs - anchorEpochMs);
    if (position < anchorPositionMs) position = anchorPositionMs;
    if (hasLoop && position >= loopEndMs!) {
      position = _loopedPosition(position - loopEndMs!);
    }
    if (position > durationMs) position = durationMs;
    return position;
  }

  /// Position [sinceEndMs] after the loop end was first reached.
  int _loopedPosition(int sinceEndMs) {
    final cycle = (loopEndMs! - loopStartMs!) + loopBreathMs;
    final k = sinceEndMs % cycle;
    if (k < loopBreathMs) return loopStartMs!;
    return loopStartMs! + (k - loopBreathMs);
  }

  /// The same state in the clock of a device [offsetMs] ahead of this one.
  RoomPlaybackState shiftedBy(int offsetMs) => RoomPlaybackState(
        songId: songId,
        songRevision: songRevision,
        phase: phase,
        anchorPositionMs: anchorPositionMs,
        anchorEpochMs: anchorEpochMs + offsetMs,
        stateRevision: stateRevision,
        loopStartMs: loopStartMs,
        loopEndMs: loopEndMs,
        metronomeOn: metronomeOn,
      );
}
