// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. Exactly 120 000 ms after the drop must not be expired; 120 001 ms must
//    (the master holds the place for 2 min, REH-50/52).
// 2. The attempt counter shown as "tentativa N" must start at 1, not 0, and
//    grow by one per attempt (REH-45/46).
// 3. The pace must be 3 s between attempts and 5 s per attempt (REH-46).

import 'package:cantae/domain/rehearsal_room/reconnect_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReconnectPolicy.expired (REH-50)', () {
    final policy = ReconnectPolicy(lostAtMs: 1000000);

    test('right after the drop is not expired', () {
      expect(policy.expired(1000000), isFalse);
    });

    test('exactly 120 000 ms after the drop is not expired', () {
      expect(policy.expired(1120000), isFalse);
    });

    test('120 001 ms after the drop is expired', () {
      expect(policy.expired(1120001), isTrue);
    });
  });

  group('ReconnectPolicy pace (REH-46)', () {
    test('waits 3 s between attempts', () {
      expect(
        ReconnectPolicy(lostAtMs: 0).retryDelay,
        equals(const Duration(seconds: 3)),
      );
    });

    test('gives each attempt up to 5 s', () {
      expect(
        ReconnectPolicy(lostAtMs: 0).attemptTimeout,
        equals(const Duration(seconds: 5)),
      );
    });
  });

  group('ReconnectPolicy.attempt', () {
    test('starts at 1', () {
      expect(ReconnectPolicy(lostAtMs: 0).attempt, equals(1));
    });

    test('grows by one per attempt', () {
      final policy = ReconnectPolicy(lostAtMs: 0)
        ..nextAttempt()
        ..nextAttempt();
      expect(policy.attempt, equals(3));
    });
  });
}
