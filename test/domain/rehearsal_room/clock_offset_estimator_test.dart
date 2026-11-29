// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. No sample yet: offset and latency must be `null`, never a made-up 0.
// 2. A sample with `t3 < t0` (reply "before" the probe, clock jump) must be
//    discarded: it changes neither the offset nor the latency.
// 3. The window keeps only the last 5 samples: a 6th drops the 1st, even when
//    the 1st had the shortest round trip.
// 4. The offset must come from the sample with the shortest round trip
//    (least asymmetry), not from the last or an average.
// 5. A singer clock ahead gives a positive offset; behind, a negative one
//    (singer clock = master clock + offset, PRD §7.2).
// 6. Latency is half the round trip of the last sample (REH-42).

import 'package:cantae/domain/rehearsal_room/clock_offset_estimator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no sample yet gives null offset and latency', () {
    final estimator = ClockOffsetEstimator();
    expect(estimator.offsetMs, isNull);
    expect(estimator.latencyMs, isNull);
  });

  test('a singer clock 5000 ms ahead gives offset +5000', () {
    final estimator = ClockOffsetEstimator()
      ..addSample(t0: 1000, t1: 6020, t3: 1040);
    expect(estimator.offsetMs, equals(5000));
    expect(estimator.latencyMs, equals(20));
  });

  test('a singer clock 3000 ms behind gives offset −3000', () {
    final estimator = ClockOffsetEstimator()
      ..addSample(t0: 10000, t1: 7015, t3: 10030);
    expect(estimator.offsetMs, equals(-3000));
    expect(estimator.latencyMs, equals(15));
  });

  test('a sample with t3 < t0 is discarded', () {
    final estimator = ClockOffsetEstimator()
      ..addSample(t0: 1000, t1: 6020, t3: 1040)
      ..addSample(t0: 2000, t1: 9000, t3: 1990);
    expect(estimator.offsetMs, equals(5000));
    expect(estimator.latencyMs, equals(20));
  });

  test('a discarded sample alone leaves the estimate empty', () {
    final estimator = ClockOffsetEstimator()
      ..addSample(t0: 2000, t1: 9000, t3: 1990);
    expect(estimator.offsetMs, isNull);
    expect(estimator.latencyMs, isNull);
  });

  test('the offset comes from the shortest round trip, latency from the last',
      () {
    final estimator = ClockOffsetEstimator()
      // rtt 200 → offset 5100 − (1000 + 1200)/2 = 4000
      ..addSample(t0: 1000, t1: 5100, t3: 1200)
      // rtt 10 → offset 7510 − (3000 + 3010)/2 = 4505 (shortest)
      ..addSample(t0: 3000, t1: 7510, t3: 3010)
      // rtt 100 → offset 9050 − (5000 + 5100)/2 = 4000; latency 50
      ..addSample(t0: 5000, t1: 9050, t3: 5100);
    expect(estimator.offsetMs, equals(4505));
    expect(estimator.latencyMs, equals(50));
  });

  test('a 6th sample drops the 1st from the window', () {
    final estimator = ClockOffsetEstimator()
      // 1st: rtt 2, offset 900 − 1001 = −101 (best of all)
      ..addSample(t0: 1000, t1: 900, t3: 1002);
    for (var i = 1; i <= 4; i++) {
      // rtt 100, offset 2000
      final t0 = 1000 + i * 2000;
      estimator.addSample(t0: t0, t1: t0 + 2050, t3: t0 + 100);
    }
    expect(estimator.offsetMs, equals(-101));

    // 6th: rtt 60, offset 3000 → best of the last 5
    estimator.addSample(t0: 20000, t1: 23030, t3: 20060);
    expect(estimator.offsetMs, equals(3000));
    expect(estimator.latencyMs, equals(30));
  });
}
