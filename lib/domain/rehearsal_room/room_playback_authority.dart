import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';

/// The master's playback transitions (REH-13/14/18/22/24/25). Holds the
/// room's [state] in the master's own clock; every successful transition
/// increments `stateRevision`.
class RoomPlaybackAuthority {
  /// Lead between the master's tap and the scheduled start (PRD §7.2).
  static const startLeadMs = 2000;

  /// Upper bound for [pause]: the authority does not know the song length;
  /// the end of the song is reported through [end].
  static const _unbounded = 1 << 52;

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

  /// Pauses at the position the room reached at [nowMs].
  Result<RoomPlaybackState, RoomFailure> pause(int nowMs) {
    if (_state.phase != RoomPhase.playing) return _refuse('room.not-playing');
    return _move(
      phase: RoomPhase.paused,
      positionMs: _state.positionAt(nowMs, _unbounded),
      epochMs: nowMs,
    );
  }

  /// The song reached its end: stopped at 0.
  Result<RoomPlaybackState, RoomFailure> end() =>
      _move(phase: RoomPhase.stopped, positionMs: 0, epochMs: 0);

  /// Picks another song (or none). Only while stopped or paused.
  Result<RoomPlaybackState, RoomFailure> changeSong(String? songId) {
    if (_state.phase == RoomPhase.playing) {
      return _refuse('room.song-change-while-playing');
    }
    _state = RoomPlaybackState(
      songId: songId,
      songRevision: _state.songRevision + 1,
      stateRevision: _state.stateRevision + 1,
    );
    return Result.success(_state);
  }

  Result<RoomPlaybackState, RoomFailure> _move({
    required RoomPhase phase,
    required int positionMs,
    required int epochMs,
  }) {
    _state = RoomPlaybackState(
      songId: _state.songId,
      songRevision: _state.songRevision,
      phase: phase,
      anchorPositionMs: positionMs,
      anchorEpochMs: epochMs,
      stateRevision: _state.stateRevision + 1,
    );
    return Result.success(_state);
  }

  static Result<RoomPlaybackState, RoomFailure> _refuse(String code) =>
      Result.failure(RoomFailure(code: code));
}
