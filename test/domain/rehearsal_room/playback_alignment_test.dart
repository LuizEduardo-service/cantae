// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. Anchor in the future: the device must schedule the anchor itself
//    (position and instant), not start now (REH-20).
// 2. Anchor in the past (late join, late message, back from the network):
//    the device must not start from the old point; it enters `lateLeadMs`
//    ahead at the position the room will have then (REH-26, REH-28, REH-49).
// 3. Anchor exactly now: there is no time left to seek, so it takes the late
//    path instead of a start that is already late.
// 4. Position at or past the duration while playing: `Finished`, not a play
//    beyond the end (REH-25).
// 5. Paused or stopped: `HoldAt` the anchor position, never a play (REH-22).
// 6. Duration 0 while playing: `Finished`, never a play.
//
// Loop breath and next jump (rehearsal-room-controls T3, AD-019):
// 7. Late join inside the loop section: enter `lateLeadMs` ahead at the
//    looped position, not at the unlooped one (CTL-10).
// 8. Inside a breath: play from the loop start at the breath end, not now
//    (CTL-06 with the breath).
// 9. Exactly at a jump, and a state that arrives before its anchor instant
//    anchored on the loop end: the breath starts there.
// 10. A late entry that would land inside the next breath must wait for the
//     breath end, not start the section early.
// 11. A loop ending at the duration never returns `Finished` (CTL-45).
// 12. `nextLoopJumpAt`: null without a loop or while paused / stopped; the
//     next arrival at the loop end, never the one happening now; the same
//     room instant on every clock (CTL-05).

import 'package:cantae/domain/rehearsal_room/playback_alignment.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _playFrom(int positionMs, int atEpochMs) => isA<PlayFrom>()
    .having((a) => a.positionMs, 'positionMs', positionMs)
    .having((a) => a.atEpochMs, 'atEpochMs', atEpochMs);

Matcher _holdAt(int positionMs) =>
    isA<HoldAt>().having((a) => a.positionMs, 'positionMs', positionMs);

void main() {
  const playing = RoomPlaybackState(
    songId: 'ave-maria',
    phase: RoomPhase.playing,
    anchorPositionMs: 30000,
    anchorEpochMs: 100000,
  );

  test('the default late lead is 300 ms', () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 100000, durationMs: 180000),
      _playFrom(30300, 100300),
    );
  });

  test('anchor in the future plays from the anchor at the anchor instant', () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 98000, durationMs: 180000),
      _playFrom(30000, 100000),
    );
  });

  test('anchor in the past enters lateLeadMs ahead at the matching position',
      () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 112000, durationMs: 180000),
      _playFrom(42300, 112300),
    );
  });

  test('a custom late lead is honoured', () {
    expect(
      PlaybackAlignment.plan(
        playing,
        nowMs: 112000,
        durationMs: 180000,
        lateLeadMs: 500,
      ),
      _playFrom(42500, 112500),
    );
  });

  test('anchor exactly now takes the late path', () {
    expect(
      PlaybackAlignment.plan(
        playing,
        nowMs: 100000,
        durationMs: 180000,
        lateLeadMs: 500,
      ),
      _playFrom(30500, 100500),
    );
  });

  test('position exactly at the duration is Finished', () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 250000, durationMs: 180000),
      isA<Finished>(),
    );
  });

  test('position past the duration is Finished', () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 900000, durationMs: 180000),
      isA<Finished>(),
    );
  });

  test('one ms before the end is still a play', () {
    expect(
      PlaybackAlignment.plan(playing, nowMs: 249999, durationMs: 180000),
      isA<PlayFrom>(),
    );
  });

  test('duration 0 while playing is Finished', () {
    const fromStart = RoomPlaybackState(
      songId: 'ave-maria',
      phase: RoomPhase.playing,
      anchorEpochMs: 100000,
    );
    expect(
      PlaybackAlignment.plan(fromStart, nowMs: 98000, durationMs: 0),
      isA<Finished>(),
    );
  });

  test('paused holds at the paused position', () {
    const paused = RoomPlaybackState(
      songId: 'ave-maria',
      phase: RoomPhase.paused,
      anchorPositionMs: 42000,
      anchorEpochMs: 100000,
    );
    expect(
      PlaybackAlignment.plan(paused, nowMs: 500000, durationMs: 180000),
      _holdAt(42000),
    );
  });

  test('stopped holds at 0', () {
    const stopped = RoomPlaybackState(songId: 'ave-maria');
    expect(
      PlaybackAlignment.plan(stopped, nowMs: 500000, durationMs: 180000),
      _holdAt(0),
    );
  });

  group('loop', () {
    // Loop 0:10–0:20 just marked at 100000: the breath runs to 100500 and
    // each repetition lasts C = 10000 + 500 = 10500 ms.
    const looping = RoomPlaybackState(
      songId: 'ave-maria',
      phase: RoomPhase.playing,
      anchorPositionMs: 20000,
      anchorEpochMs: 100000,
      loopStartMs: 10000,
      loopEndMs: 20000,
    );

    test('exactly at a jump plays from the loop start after the breath', () {
      expect(
        PlaybackAlignment.plan(looping, nowMs: 100000, durationMs: 180000),
        _playFrom(10000, 100500),
      );
    });

    test('inside the breath plays from the loop start at the breath end', () {
      expect(
        PlaybackAlignment.plan(looping, nowMs: 100200, durationMs: 180000),
        _playFrom(10000, 100500),
      );
    });

    test('a state anchored ahead on the loop end starts with the breath', () {
      expect(
        PlaybackAlignment.plan(looping, nowMs: 99000, durationMs: 180000),
        _playFrom(10000, 100500),
      );
    });

    test('a late join inside the section enters at the looped position', () {
      // 104000 is 3.5 s into the first repetition; +300 ms lead.
      expect(
        PlaybackAlignment.plan(looping, nowMs: 104000, durationMs: 180000),
        _playFrom(13800, 104300),
      );
    });

    test('a late join in the n-th repetition uses the same formula', () {
      // Third repetition starts its breath at 100000 + 3 × 10500 = 131500.
      expect(
        PlaybackAlignment.plan(looping, nowMs: 133500, durationMs: 180000),
        _playFrom(11800, 133800),
      );
    });

    test('a late entry landing in the next breath waits for the breath end',
        () {
      // Next jump at 110500; 110400 + 300 lead = 110700 is inside the breath.
      expect(
        PlaybackAlignment.plan(looping, nowMs: 110400, durationMs: 180000),
        _playFrom(10000, 111000),
      );
    });

    test('a resumed state before the loop end plays from its anchor', () {
      const resumed = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.playing,
        anchorPositionMs: 13000,
        anchorEpochMs: 100000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(
        PlaybackAlignment.plan(resumed, nowMs: 98000, durationMs: 180000),
        _playFrom(13000, 100000),
      );
    });

    test('a loop ending at the duration never returns Finished (CTL-45)', () {
      // Loop 0:10–3:00 in a 3:00 song, end reached at 100000; C = 170500.
      const toTheEnd = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.playing,
        anchorPositionMs: 180000,
        anchorEpochMs: 100000,
        loopStartMs: 10000,
        loopEndMs: 180000,
      );
      expect(
        PlaybackAlignment.plan(toTheEnd, nowMs: 100000, durationMs: 180000),
        _playFrom(10000, 100500),
      );
      expect(
        PlaybackAlignment.plan(
          toTheEnd,
          nowMs: 100000 + 5 * 170500 + 169000,
          durationMs: 180000,
        ),
        isA<PlayFrom>(),
      );
      expect(
        PlaybackAlignment.plan(
          toTheEnd,
          nowMs: 100000 + 2 * 170500,
          durationMs: 180000,
        ),
        _playFrom(10000, 100000 + 2 * 170500 + 500),
      );
    });

    test('paused with a loop holds at the paused position', () {
      const paused = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.paused,
        anchorPositionMs: 15000,
        anchorEpochMs: 100000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(
        PlaybackAlignment.plan(paused, nowMs: 900000, durationMs: 180000),
        _holdAt(15000),
      );
    });
  });

  group('nextLoopJumpAt', () {
    const looping = RoomPlaybackState(
      songId: 'ave-maria',
      phase: RoomPhase.playing,
      anchorPositionMs: 20000,
      anchorEpochMs: 100000,
      loopStartMs: 10000,
      loopEndMs: 20000,
    );

    int? jump(RoomPlaybackState state, int nowMs) =>
        PlaybackAlignment.nextLoopJumpAt(
          state,
          nowMs: nowMs,
          durationMs: 180000,
        );

    test('no loop is null', () {
      expect(jump(playing, 100000), isNull);
    });

    test('paused or stopped with a loop is null', () {
      const paused = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.paused,
        anchorPositionMs: 15000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      const stopped = RoomPlaybackState(
        songId: 'ave-maria',
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(jump(paused, 100000), isNull);
      expect(jump(stopped, 100000), isNull);
    });

    test('exactly at a jump returns the next one, not this one', () {
      expect(jump(looping, 100000), equals(110500));
      expect(jump(looping, 110500), equals(121000));
    });

    test('inside a repetition returns the end of this repetition', () {
      expect(jump(looping, 100200), equals(110500));
      expect(jump(looping, 110499), equals(110500));
    });

    test('before reaching the loop end returns the first arrival at the end',
        () {
      const resumed = RoomPlaybackState(
        songId: 'ave-maria',
        phase: RoomPhase.playing,
        anchorPositionMs: 13000,
        anchorEpochMs: 100000,
        loopStartMs: 10000,
        loopEndMs: 20000,
      );
      expect(jump(resumed, 101000), equals(107000));
      // Scheduled start still ahead: counted from the anchor instant.
      expect(jump(resumed, 98000), equals(107000));
    });

    test('every clock gets the same room instant', () {
      final shifted = looping.shiftedBy(1250);
      expect(jump(shifted, 104000 + 1250), equals(110500 + 1250));
    });
  });
}
