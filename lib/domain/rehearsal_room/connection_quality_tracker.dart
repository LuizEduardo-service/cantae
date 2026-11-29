/// The master's "weak connection" rule for one person (REH-43/44): weak when
/// a reply's latency passes [maxLatencyMs] or [streak] probes in a row go
/// unanswered; back to normal after [streak] good replies in a row.
class ConnectionQualityTracker {
  static const maxLatencyMs = 150;
  static const streak = 3;

  bool _weak = false;
  int _misses = 0;
  int _goodReplies = 0;

  bool get weak => _weak;

  void onReply(int latencyMs) {
    _misses = 0;
    if (latencyMs > maxLatencyMs) {
      _weak = true;
      _goodReplies = 0;
      return;
    }
    _goodReplies++;
    if (_goodReplies >= streak) _weak = false;
  }

  void onMiss() {
    _goodReplies = 0;
    _misses++;
    if (_misses >= streak) _weak = true;
  }
}
