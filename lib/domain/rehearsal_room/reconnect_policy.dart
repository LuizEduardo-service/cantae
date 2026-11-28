/// Pace of a singer's attempts to return to the room after a drop
/// (REH-46/50).
class ReconnectPolicy {
  /// How long the master holds the place (matches the session's away TTL).
  static const windowMs = 120000;

  final int lostAtMs;
  int _attempt = 1;

  ReconnectPolicy({required this.lostAtMs});

  /// True once more than 2 min passed since the drop.
  bool expired(int nowMs) => nowMs - lostAtMs > windowMs;

  Duration get retryDelay => const Duration(seconds: 3);

  Duration get attemptTimeout => const Duration(seconds: 5);

  /// The attempt shown as "tentativa N"; starts at 1.
  int get attempt => _attempt;

  // SPEC_DEVIATION: design lists `int attempt`; it is a read-only getter
  // plus `nextAttempt()` instead of a writable field.
  // Reason: the counter only ever grows by one; a setter would allow
  // resetting or skipping it.
  void nextAttempt() => _attempt++;
}
