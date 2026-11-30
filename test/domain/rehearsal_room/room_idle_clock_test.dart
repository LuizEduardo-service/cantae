// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. One ms before 25 min the room must still be active: no early warning.
// 2. Exactly 25 min without activity must warn (CTL-27), not wait for more.
// 3. One ms before 30 min must still only warn, never close early.
// 4. Exactly 30 min must expire (CTL-29).
// 5. A room playing must count as active even after 40 min, and playing
//    must reset the clock, so a pause right after starts a fresh 30 min
//    (CTL-24, CTL-26).
// 6. An action of the master (`touch`) must reset a warning back to active,
//    and the next warning must come 25 min after that touch (CTL-25,
//    CTL-28, CTL-30).

import 'package:cantae/domain/rehearsal_room/room_idle_clock.dart';
import 'package:flutter_test/flutter_test.dart';

const _minute = 60 * 1000;
const _opened = 1000000;

void main() {
  test('warns after 25 min and closes after 30 min', () {
    expect(RoomIdleClock.warnAfterMs, equals(25 * _minute));
    expect(RoomIdleClock.closeAfterMs, equals(30 * _minute));
  });

  group('stopped or paused room', () {
    test('24:59.999 without activity is active', () {
      final clock = RoomIdleClock(_opened);
      expect(
        clock.status(_opened + 25 * _minute - 1, playing: false),
        equals(RoomIdleStatus.active),
      );
    });

    test('25:00 without activity warns', () {
      final clock = RoomIdleClock(_opened);
      expect(
        clock.status(_opened + 25 * _minute, playing: false),
        equals(RoomIdleStatus.warning),
      );
    });

    test('29:59.999 without activity still only warns', () {
      final clock = RoomIdleClock(_opened);
      expect(
        clock.status(_opened + 30 * _minute - 1, playing: false),
        equals(RoomIdleStatus.warning),
      );
    });

    test('30:00 without activity expires', () {
      final clock = RoomIdleClock(_opened);
      expect(
        clock.status(_opened + 30 * _minute, playing: false),
        equals(RoomIdleStatus.expired),
      );
    });
  });

  group('activity', () {
    test('playing at 40 min is active and resets the clock', () {
      final clock = RoomIdleClock(_opened);
      const playingAt = _opened + 40 * _minute;
      expect(
        clock.status(playingAt, playing: true),
        equals(RoomIdleStatus.active),
      );
      expect(clock.lastActivityMs, equals(playingAt));
      // Paused right after: a fresh 25 min before the warning.
      expect(
        clock.status(playingAt + 25 * _minute - 1, playing: false),
        equals(RoomIdleStatus.active),
      );
      expect(
        clock.status(playingAt + 25 * _minute, playing: false),
        equals(RoomIdleStatus.warning),
      );
    });

    test('touch turns a warning back to active', () {
      final clock = RoomIdleClock(_opened);
      const warnedAt = _opened + 26 * _minute;
      expect(
        clock.status(warnedAt, playing: false),
        equals(RoomIdleStatus.warning),
      );
      clock.touch(warnedAt);
      expect(clock.lastActivityMs, equals(warnedAt));
      expect(
        clock.status(warnedAt, playing: false),
        equals(RoomIdleStatus.active),
      );
      expect(
        clock.status(warnedAt + 25 * _minute - 1, playing: false),
        equals(RoomIdleStatus.active),
      );
      expect(
        clock.status(warnedAt + 30 * _minute, playing: false),
        equals(RoomIdleStatus.expired),
      );
    });
  });
}
