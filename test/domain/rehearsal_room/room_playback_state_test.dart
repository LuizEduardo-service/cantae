// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. Playing, asked before the anchor instant: the position must not run
//    backwards below the anchor position (the start is scheduled ahead).
// 2. Playing, asked after the anchor instant: the position must advance by the
//    elapsed time, not stay at the anchor (REH-20, REH-27).
// 3. Playing past the end: the position must stop at `durationMs`, never
//    report a point beyond the song.
// 4. Paused or stopped: the elapsed time must be ignored; the position stays at
//    the anchor position (REH-22).
// 5. `shiftedBy` must move only the anchor instant into the other device's
//    clock; song, revisions, phase and position must not change.
//
// Loop and metronome (rehearsal-room-controls T1, CTL-06, CTL-45, AD-019):
// 6. Before the loop end the position must run as without a loop.
// 7. Exactly at the loop end the position must go back to the loop start
//    (the 500 ms breath starts), never report the end itself.
// 8. Inside the breath the position must hold at the loop start; after it,
//    it must run from the start again.
// 9. The first and the n-th repetition must land on the same formula
//    (`k = e mod C`, `C = (end − start) + 500`), with no drift.
// 10. A loop ending at the song duration must wrap, not clamp at the end.
// 11. Paused or stopped with a loop must still ignore the elapsed time.
// 12. No loop must keep the old behavior (fields default to none / off).
// 13. `shiftedBy` must keep the loop and the metronome flag.

import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const playing = RoomPlaybackState(
    songId: 'ave-maria',
    songRevision: 3,
    phase: RoomPhase.playing,
    anchorPositionMs: 10000,
    anchorEpochMs: 50000,
    stateRevision: 7,
  );

  group('RoomPlaybackState.positionAt while playing', () {
    test('before the anchor instant the position stays at the anchor', () {
      expect(playing.positionAt(48000, 180000), equals(10000));
    });

    test('at the anchor instant the position is the anchor position', () {
      expect(playing.positionAt(50000, 180000), equals(10000));
    });

    test('after the anchor instant the position advances by the elapsed time',
        () {
      expect(playing.positionAt(53500, 180000), equals(13500));
    });

    test('past the end the position is limited to the duration', () {
      expect(playing.positionAt(500000, 180000), equals(180000));
    });

    test('exactly at the end the position equals the duration', () {
      expect(playing.positionAt(220000, 180000), equals(180000));
    });
  });

  group('RoomPlaybackState.positionAt while not playing', () {
    test('paused ignores the elapsed time', () {
      const paused = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.paused,
        anchorPositionMs: 42000,
        anchorEpochMs: 50000,
      );
      expect(paused.positionAt(90000, 180000), equals(42000));
    });

    test('stopped ignores the elapsed time', () {
      const stopped = RoomPlaybackState(
        songId: 'ave-maria',
        anchorEpochMs: 50000,
      );
      expect(stopped.phase, equals(RoomPhase.stopped));
      expect(stopped.positionAt(90000, 180000), equals(0));
    });
  });

  group('RoomPlaybackState.shiftedBy', () {
    test('a singer clock ahead moves only the anchor instant forward', () {
      final shifted = playing.shiftedBy(1250);
      expect(shifted.anchorEpochMs, equals(51250));
      expect(shifted.songId, equals('ave-maria'));
      expect(shifted.songRevision, equals(3));
      expect(shifted.phase, equals(RoomPhase.playing));
      expect(shifted.anchorPositionMs, equals(10000));
      expect(shifted.stateRevision, equals(7));
    });

    test('a singer clock behind moves the anchor instant back', () {
      expect(playing.shiftedBy(-800).anchorEpochMs, equals(49200));
    });

    test('the shifted state reports the same position in the other clock', () {
      final shifted = playing.shiftedBy(1250);
      expect(
        shifted.positionAt(53500 + 1250, 180000),
        equals(playing.positionAt(53500, 180000)),
      );
    });
  });

  group('loop and metronome (AD-019)', () {
    // Loop 0:10–0:20, playing from 0:10 at 50000: the end is reached at
    // 60000 and each repetition lasts C = 10000 + 500 = 10500 ms.
    const looping = RoomPlaybackState(
      songId: 'ave-maria',
      phase: RoomPhase.playing,
      anchorPositionMs: 10000,
      anchorEpochMs: 50000,
      stateRevision: 9,
      loopStartMs: 10000,
      loopEndMs: 20000,
      metronomeOn: true,
    );

    test('the breath lasts 500 ms', () {
      expect(RoomPlaybackState.loopBreathMs, equals(500));
    });

    test('no loop and the metronome off by default', () {
      expect(playing.loopStartMs, isNull);
      expect(playing.loopEndMs, isNull);
      expect(playing.metronomeOn, isFalse);
    });

    test('before the loop end the position runs as without a loop', () {
      expect(looping.positionAt(59999, 180000), equals(19999));
    });

    test('exactly at the loop end the position goes back to the start', () {
      expect(looping.positionAt(60000, 180000), equals(10000));
    });

    test('inside the breath the position holds at the loop start', () {
      expect(looping.positionAt(60300, 180000), equals(10000));
      expect(looping.positionAt(60500, 180000), equals(10000));
    });

    test('after the breath the position runs from the loop start', () {
      expect(looping.positionAt(60501, 180000), equals(10001));
      expect(looping.positionAt(65500, 180000), equals(15000));
    });

    test('the n-th repetition follows the same formula (no drift)', () {
      // Third repetition: 60000 + 3 × 10500 = 91500 is its loop end.
      expect(looping.positionAt(91500, 180000), equals(10000));
      expect(looping.positionAt(91500 + 500 + 4500, 180000), equals(14500));
      expect(looping.positionAt(91499, 180000), equals(19999));
    });

    test('a loop ending at the song duration wraps instead of clamping', () {
      const atEnd = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.playing,
        anchorPositionMs: 170000,
        loopStartMs: 10000,
        loopEndMs: 180000,
      );
      expect(atEnd.positionAt(10000, 180000), equals(10000));
      expect(atEnd.positionAt(15000, 180000), equals(14500));
    });

    test('paused with a loop ignores the elapsed time', () {
      const paused = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.paused,
        anchorPositionMs: 15000,
        anchorEpochMs: 50000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(paused.positionAt(200000, 180000), equals(15000));
    });

    test('stopped with a loop ignores the elapsed time', () {
      const stopped = RoomPlaybackState(
        songId: 'ave-maria',
        anchorEpochMs: 50000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(stopped.positionAt(200000, 180000), equals(0));
    });

    test('shiftedBy keeps the loop and the metronome', () {
      final shifted = looping.shiftedBy(-700);
      expect(shifted.anchorEpochMs, equals(49300));
      expect(shifted.loopStartMs, equals(10000));
      expect(shifted.loopEndMs, equals(20000));
      expect(shifted.metronomeOn, isTrue);
      expect(shifted.stateRevision, equals(9));
    });

    test('two clocks report the same looped position for the same instant',
        () {
      final shifted = looping.shiftedBy(1250);
      for (final now in [60000, 60250, 66000, 91700, 97000]) {
        expect(
          shifted.positionAt(now + 1250, 180000),
          equals(looping.positionAt(now, 180000)),
        );
      }
    });
  });
}
