/// Clock offset and latency to one person, from the master's probes
/// (PRD §7.2). `t0` = probe sent (master clock), `t1` = probe answered
/// (singer clock), `t3` = reply received (master clock).
/// Singer clock = master clock + [offsetMs].
class ClockOffsetEstimator {
  static const _window = 5;

  final List<({int t0, int t1, int t3})> _samples = [];

  /// Drops a sample whose reply arrived "before" the probe (`t3 < t0`).
  void addSample({required int t0, required int t1, required int t3}) {
    if (t3 < t0) return;
    _samples.add((t0: t0, t1: t1, t3: t3));
    if (_samples.length > _window) _samples.removeAt(0);
  }

  /// From the shortest round trip among the last 5 samples.
  int? get offsetMs {
    if (_samples.isEmpty) return null;
    var best = _samples.first;
    for (final s in _samples) {
      if (s.t3 - s.t0 < best.t3 - best.t0) best = s;
    }
    return best.t1 - (best.t0 + best.t3) ~/ 2;
  }

  /// Half the round trip of the last sample.
  int? get latencyMs {
    if (_samples.isEmpty) return null;
    final last = _samples.last;
    return (last.t3 - last.t0) ~/ 2;
  }
}
