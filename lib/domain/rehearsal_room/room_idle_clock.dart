enum RoomIdleStatus { active, warning, expired }

/// The room's own inactivity rule (CTL-25–29): the master warns at 25 min
/// without activity and closes the room at 30 min. Any master action
/// ([touch]) or the room playing resets it.
class RoomIdleClock {
  static const warnAfterMs = 25 * 60 * 1000;
  static const closeAfterMs = 30 * 60 * 1000;

  int _lastActivityMs;

  RoomIdleClock(int nowMs) : _lastActivityMs = nowMs;

  int get lastActivityMs => _lastActivityMs;

  void touch(int nowMs) => _lastActivityMs = nowMs;

  /// While [playing] the room counts as active and the clock restarts.
  RoomIdleStatus status(int nowMs, {required bool playing}) {
    if (playing) {
      touch(nowMs);
      return RoomIdleStatus.active;
    }
    final idleMs = nowMs - _lastActivityMs;
    if (idleMs >= closeAfterMs) return RoomIdleStatus.expired;
    if (idleMs >= warnAfterMs) return RoomIdleStatus.warning;
    return RoomIdleStatus.active;
  }
}
