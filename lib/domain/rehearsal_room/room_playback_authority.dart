import 'package:cantae/domain/audio/loop_controller.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';

/// The master's playback transitions (REH-13/14/18/22/24/25). Holds the
/// room's [state] in the master's own clock; every successful transition
/// increments `stateRevision`.
class RoomPlaybackAuthority {
  /// Lead between the master's tap and the scheduled start (PRD §7.2).
  static const startLeadMs = 2000;

  RoomPlaybackState _state;

  RoomPlaybackAuthority({RoomPlaybackState initial = const RoomPlaybackState()})
      : _state = initial;

  RoomPlaybackState get state => _state;

  /// Starts (from stopped) or resumes (from paused) at the current position,
  /// anchored [startLeadMs] after [nowMs].
  Result<RoomPlaybackState, RoomFailure> start(int nowMs) {
    if (_state.songId == null) return _refuse('room.no-song');
    if (_state.phase == RoomPhase.playing) {
      return _refuse('room.already-playing');
    }
    return _move(
      phase: RoomPhase.playing,
      positionMs: _state.anchorPositionMs,
      epochMs: nowMs + startLeadMs,
    );
  }

  /// Pauses at the position the room reached at [nowMs], never past
  /// [durationMs].
  Result<RoomPlaybackState, RoomFailure> pause(
    int nowMs, {
    required int durationMs,
  }) {
    if (_state.phase != RoomPhase.playing) return _refuse('room.not-playing');
    return _move(
      phase: RoomPhase.paused,
      positionMs: _state.positionAt(nowMs, durationMs),
      epochMs: nowMs,
    );
  }

  /// The song reached its end: stopped at 0.
  Result<RoomPlaybackState, RoomFailure> end() =>
      _move(phase: RoomPhase.stopped, positionMs: 0, epochMs: 0);

  /// Picks another song (or none). Only while stopped or paused. Clears the
  /// loop; the metronome starts as the new song's "ligar ao abrir"
  /// (CTL-11, CTL-21).
  Result<RoomPlaybackState, RoomFailure> changeSong(
    String? songId, {
    bool metronomeOn = false,
  }) {
    if (_state.phase == RoomPhase.playing) {
      return _refuse('room.song-change-while-playing');
    }
    _state = RoomPlaybackState(
      songId: songId,
      songRevision: _state.songRevision + 1,
      stateRevision: _state.stateRevision + 1,
      metronomeOn: metronomeOn,
    );
    return Result.success(_state);
  }

  /// The master marked the loop end (CTL-02). Only while playing; the loop
  /// follows the `LoopController` rule. Re-anchors at [nowMs] on the loop
  /// end, so the breath starts at once (AD-019).
  Result<RoomPlaybackState, RoomFailure> setLoop(
    int startMs,
    int endMs,
    int nowMs, {
    required int durationMs,
  }) {
    if (_state.phase != RoomPhase.playing) return _refuse('room.not-playing');
    final loop =
        LoopController(startMs: startMs, endMs: endMs, maxMs: durationMs);
    if (!loop.isValid) return _refuse('room.loop-invalid');
    return _commit(
      phase: RoomPhase.playing,
      positionMs: endMs,
      epochMs: nowMs,
      loopStartMs: startMs,
      loopEndMs: endMs,
      metronomeOn: _state.metronomeOn,
    );
  }

  /// "Desligar loop" (CTL-07): the room continues from where it is at
  /// [nowMs], in the same phase.
  Result<RoomPlaybackState, RoomFailure> clearLoop(
    int nowMs, {
    required int durationMs,
  }) {
    if (!_state.hasLoop) return _refuse('room.no-loop');
    return _commit(
      phase: _state.phase,
      positionMs: _state.positionAt(nowMs, durationMs),
      epochMs: nowMs,
      loopStartMs: null,
      loopEndMs: null,
      metronomeOn: _state.metronomeOn,
    );
  }

  /// Turns the room metronome on or off; the anchor does not move.
  Result<RoomPlaybackState, RoomFailure> setMetronome(bool on) => _commit(
        phase: _state.phase,
        positionMs: _state.anchorPositionMs,
        epochMs: _state.anchorEpochMs,
        loopStartMs: _state.loopStartMs,
        loopEndMs: _state.loopEndMs,
        metronomeOn: on,
      );

  /// A playback move that keeps the loop and the metronome.
  Result<RoomPlaybackState, RoomFailure> _move({
    required RoomPhase phase,
    required int positionMs,
    required int epochMs,
  }) =>
      _commit(
        phase: phase,
        positionMs: positionMs,
        epochMs: epochMs,
        loopStartMs: _state.loopStartMs,
        loopEndMs: _state.loopEndMs,
        metronomeOn: _state.metronomeOn,
      );

  Result<RoomPlaybackState, RoomFailure> _commit({
    required RoomPhase phase,
    required int positionMs,
    required int epochMs,
    required int? loopStartMs,
    required int? loopEndMs,
    required bool metronomeOn,
  }) {
    _state = RoomPlaybackState(
      songId: _state.songId,
      songRevision: _state.songRevision,
      phase: phase,
      anchorPositionMs: positionMs,
      anchorEpochMs: epochMs,
      stateRevision: _state.stateRevision + 1,
      loopStartMs: loopStartMs,
      loopEndMs: loopEndMs,
      metronomeOn: metronomeOn,
    );
    return Result.success(_state);
  }

  static Result<RoomPlaybackState, RoomFailure> _refuse(String code) =>
      Result.failure(RoomFailure(code: code));
}
