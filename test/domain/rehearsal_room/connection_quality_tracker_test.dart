// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. Latency exactly 150 ms must not be weak; 151 ms must be (REH-43:
//    "passa de 150 ms").
// 2. Two misses in a row must not be weak; the third must (REH-43).
// 3. A good reply between misses must reset the miss count.
// 4. Recovery needs 3 good replies in a row: 2 must not recover, 3 must
//    (REH-44).
// 5. A bad reply or a miss in the middle of the recovery must restart the
//    count of good replies.

import 'package:cantae/domain/rehearsal_room/connection_quality_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

ConnectionQualityTracker _weakTracker() =>
    ConnectionQualityTracker()..onReply(400);

void main() {
  test('a new tracker is not weak', () {
    expect(ConnectionQualityTracker().weak, isFalse);
  });

  group('becoming weak (REH-43)', () {
    test('latency of exactly 150 ms is not weak', () {
      expect((ConnectionQualityTracker()..onReply(150)).weak, isFalse);
    });

    test('latency of 151 ms is weak', () {
      expect((ConnectionQualityTracker()..onReply(151)).weak, isTrue);
    });

    test('two misses in a row are not weak', () {
      final tracker = ConnectionQualityTracker()
        ..onMiss()
        ..onMiss();
      expect(tracker.weak, isFalse);
    });

    test('three misses in a row are weak', () {
      final tracker = ConnectionQualityTracker()
        ..onMiss()
        ..onMiss()
        ..onMiss();
      expect(tracker.weak, isTrue);
    });

    test('a good reply between misses resets the miss count', () {
      final tracker = ConnectionQualityTracker()
        ..onMiss()
        ..onMiss()
        ..onReply(40)
        ..onMiss()
        ..onMiss();
      expect(tracker.weak, isFalse);
    });
  });

  group('recovering (REH-44)', () {
    test('two good replies do not recover', () {
      final tracker = _weakTracker()
        ..onReply(40)
        ..onReply(40);
      expect(tracker.weak, isTrue);
    });

    test('three good replies in a row recover', () {
      final tracker = _weakTracker()
        ..onReply(40)
        ..onReply(40)
        ..onReply(150);
      expect(tracker.weak, isFalse);
    });

    test('three good replies recover from weak by misses too', () {
      final tracker = ConnectionQualityTracker()
        ..onMiss()
        ..onMiss()
        ..onMiss()
        ..onReply(40)
        ..onReply(40)
        ..onReply(40);
      expect(tracker.weak, isFalse);
    });

    test('a bad reply in the middle restarts the count', () {
      final tracker = _weakTracker()
        ..onReply(40)
        ..onReply(40)
        ..onReply(200)
        ..onReply(40)
        ..onReply(40);
      expect(tracker.weak, isTrue);
      tracker.onReply(40);
      expect(tracker.weak, isFalse);
    });

    test('a miss in the middle restarts the count', () {
      final tracker = _weakTracker()
        ..onReply(40)
        ..onReply(40)
        ..onMiss()
        ..onReply(40)
        ..onReply(40);
      expect(tracker.weak, isTrue);
      tracker.onReply(40);
      expect(tracker.weak, isFalse);
    });
  });
}
