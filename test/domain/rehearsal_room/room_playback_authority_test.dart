// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. `start` while already playing must fail and leave the state untouched.
// 2. `pause` while stopped (or already paused) must fail; nothing is paused.
// 3. `changeSong` while playing must fail with
//    `room.song-change-while-playing` (REH-13).
// 4. `start` with no song chosen must fail; there is nothing to play.
// 5. The state revision must never go back or repeat: every successful
//    transition increments it, a failed one leaves it unchanged.
// 6. `start` must anchor at the current position `startLeadMs` (2000 ms)
//    after now (REH-18, PRD §7.2); a resume must anchor at the paused
//    position, not at 0 (REH-24).
// 7. `pause` must hold the position at the moment of the tap (REH-22).
// 8. `end` must stop at 0 (REH-25); `changeSong` must bump the song revision
//    and stop at 0 (REH-14).
// 9. Regression (ponytail review, phase 1): a `pause` tapped after the song
//    ran past its end must hold at the song length, never beyond it.
//
// Loop and metronome (rehearsal-room-controls T2, AD-019):
// 10. `setLoop` while paused or stopped must fail with `room.not-playing`
//     and set no loop (CTL-04).
// 11. `setLoop` with end ≤ start, start < 0 or end > duration must fail with
//     `room.loop-invalid` (CTL-03); end = duration is accepted (CTL-45).
// 12. A valid `setLoop` must re-anchor now at the loop end, so the breath
//     starts at once and the room goes back to the start (CTL-02).
// 13. `clearLoop` with no loop must fail and change nothing.
// 14. `clearLoop` must continue from the room's current position, not from
//     0 (CTL-07); inside the breath that position is the loop start.
// 15. Pause and continue must keep the loop and the metronome (CTL-09).
// 16. A song change must clear the loop and set the metronome from the new
//     song's "ligar ao abrir" (CTL-11, CTL-21).
// 17. `setMetronome` must keep the anchor and the phase.
// 18. Every successful loop / metronome transition bumps `stateRevision`;
//     a failed one leaves it unchanged.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_authority.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:flutter_test/flutter_test.dart';

RoomPlaybackState _ok(Result result) => result.when(
      success: (s) => s as RoomPlaybackState,
      failure: (f) => fail('expected success, got $f'),
    );

String _code(Result result) => result.when(
      success: (s) => fail('expected failure, got $s'),
      failure: (f) => (f as RoomFailure).code,
    );

/// "Ave Maria" lasts 2:58.
const _durationMs = 178000;

RoomPlaybackAuthority _withSong() {
  final authority = RoomPlaybackAuthority();
  authority.changeSong('ave-maria');
  return authority;
}

void main() {
  test('startLeadMs is 2000 ms (PRD §7.2)', () {
    expect(RoomPlaybackAuthority.startLeadMs, equals(2000));
  });

  group('start', () {
    test('from stopped anchors position 0 at now + 2000 (REH-18)', () {
      final authority = _withSong();
      final state = _ok(authority.start(10000));
      expect(state.phase, equals(RoomPhase.playing));
      expect(state.songId, equals('ave-maria'));
      expect(state.anchorPositionMs, equals(0));
      expect(state.anchorEpochMs, equals(12000));
      expect(authority.state.anchorEpochMs, equals(12000));
    });

    test('while playing fails and keeps the state', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      final before = authority.state.stateRevision;
      expect(_code(authority.start(11000)), equals('room.already-playing'));
      expect(authority.state.stateRevision, equals(before));
      expect(authority.state.anchorEpochMs, equals(12000));
    });

    test('with no song fails', () {
      final authority = RoomPlaybackAuthority();
      expect(_code(authority.start(10000)), equals('room.no-song'));
      expect(authority.state.phase, equals(RoomPhase.stopped));
    });
  });

  group('pause', () {
    test('holds the position at the moment of the tap (REH-22)', () {
      final authority = _withSong();
      _ok(authority.start(10000)); // plays from 0 at 12000
      final state = _ok(authority.pause(20500, durationMs: _durationMs));
      expect(state.phase, equals(RoomPhase.paused));
      expect(state.anchorPositionMs, equals(8500));
    });

    test('before the scheduled start holds the start position', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      expect(
          _ok(authority.pause(11000, durationMs: _durationMs)).anchorPositionMs,
          equals(0));
    });

    test('after the song ran past its end holds at the song length', () {
      final authority = _withSong();
      _ok(authority.start(10000)); // plays from 0 at 12000
      // 3:01 into a 2:58 song: the end was not processed yet.
      final state =
          _ok(authority.pause(12000 + 181000, durationMs: _durationMs));
      expect(state.anchorPositionMs, equals(_durationMs));
    });

    test('while stopped fails', () {
      final authority = _withSong();
      expect(_code(authority.pause(10000, durationMs: _durationMs)),
          equals('room.not-playing'));
      expect(authority.state.phase, equals(RoomPhase.stopped));
    });

    test('while already paused fails and keeps the paused position', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      _ok(authority.pause(20500, durationMs: _durationMs));
      expect(_code(authority.pause(30000, durationMs: _durationMs)),
          equals('room.not-playing'));
      expect(authority.state.anchorPositionMs, equals(8500));
    });
  });

  group('resume (start from paused)', () {
    test('anchors the paused position at now + 2000 (REH-24)', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      _ok(authority.pause(20500, durationMs: _durationMs));
      final state = _ok(authority.start(40000));
      expect(state.phase, equals(RoomPhase.playing));
      expect(state.anchorPositionMs, equals(8500));
      expect(state.anchorEpochMs, equals(42000));
    });
  });

  group('end', () {
    test('stops at 0 (REH-25)', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      final state = _ok(authority.end());
      expect(state.phase, equals(RoomPhase.stopped));
      expect(state.anchorPositionMs, equals(0));
      expect(state.songId, equals('ave-maria'));
    });

    test('a start after the end plays from 0 again', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      _ok(authority.end());
      expect(_ok(authority.start(300000)).anchorPositionMs, equals(0));
    });
  });

  group('changeSong', () {
    test('while stopped sets the song, bumps the song revision, stops at 0',
        () {
      final authority = _withSong();
      final before = authority.state.songRevision;
      final state = _ok(authority.changeSong('o-filho-prodigo'));
      expect(state.songId, equals('o-filho-prodigo'));
      expect(state.songRevision, equals(before + 1));
      expect(state.phase, equals(RoomPhase.stopped));
      expect(state.anchorPositionMs, equals(0));
    });

    test('while paused is allowed and drops the paused position (REH-12)', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      _ok(authority.pause(20500, durationMs: _durationMs));
      final state = _ok(authority.changeSong('o-filho-prodigo'));
      expect(state.phase, equals(RoomPhase.stopped));
      expect(state.anchorPositionMs, equals(0));
    });

    test('while playing fails with room.song-change-while-playing (REH-13)',
        () {
      final authority = _withSong();
      _ok(authority.start(10000));
      final revision = authority.state.songRevision;
      expect(
        _code(authority.changeSong('o-filho-prodigo')),
        equals('room.song-change-while-playing'),
      );
      expect(authority.state.songId, equals('ave-maria'));
      expect(authority.state.songRevision, equals(revision));
      expect(authority.state.phase, equals(RoomPhase.playing));
    });

    test('to no song clears the song', () {
      final authority = _withSong();
      expect(_ok(authority.changeSong(null)).songId, isNull);
    });
  });

  group('state revision', () {
    test('grows by one on every successful transition and never goes back', () {
      final authority = RoomPlaybackAuthority();
      final seen = <int>[authority.state.stateRevision];
      _ok(authority.changeSong('ave-maria'));
      seen.add(authority.state.stateRevision);
      _ok(authority.start(10000));
      seen.add(authority.state.stateRevision);
      authority.start(10500); // fails
      seen.add(authority.state.stateRevision);
      _ok(authority.pause(20000, durationMs: _durationMs));
      seen.add(authority.state.stateRevision);
      authority.changeSong(null); // allowed (paused) → counts
      seen.add(authority.state.stateRevision);
      authority.pause(30000, durationMs: _durationMs); // fails
      seen.add(authority.state.stateRevision);
      _ok(authority.end());
      seen.add(authority.state.stateRevision);
      expect(seen, equals([0, 1, 2, 2, 3, 4, 4, 5]));
    });
  });

  group('loop', () {
    /// Plays from 0 at 12000; at 32000 the room is at 0:20.
    RoomPlaybackAuthority playing() {
      final authority = _withSong();
      _ok(authority.start(10000));
      return authority;
    }

    /// Loop 0:10–0:20 marked at 32000 (the room is at 0:20).
    RoomPlaybackAuthority looping() {
      final authority = playing();
      _ok(authority.setLoop(10000, 20000, 32000, durationMs: _durationMs));
      return authority;
    }

    test('set while playing re-anchors now at the loop end (CTL-02)', () {
      final authority = playing();
      final before = authority.state.stateRevision;
      final state =
          _ok(authority.setLoop(10000, 20000, 32000, durationMs: _durationMs));
      expect(state.loopStartMs, equals(10000));
      expect(state.loopEndMs, equals(20000));
      expect(state.phase, equals(RoomPhase.playing));
      expect(state.anchorPositionMs, equals(20000));
      expect(state.anchorEpochMs, equals(32000));
      expect(state.stateRevision, equals(before + 1));
      // The breath starts at once: the room is back at the loop start.
      expect(state.positionAt(32000, _durationMs), equals(10000));
      expect(state.positionAt(32500 + 3000, _durationMs), equals(13000));
    });

    test('set while paused fails with room.not-playing (CTL-04)', () {
      final authority = playing();
      _ok(authority.pause(20500, durationMs: _durationMs));
      final before = authority.state.stateRevision;
      expect(
        _code(authority.setLoop(1000, 8000, 21000, durationMs: _durationMs)),
        equals('room.not-playing'),
      );
      expect(authority.state.loopStartMs, isNull);
      expect(authority.state.loopEndMs, isNull);
      expect(authority.state.stateRevision, equals(before));
    });

    test('set while stopped fails with room.not-playing', () {
      final authority = _withSong();
      expect(
        _code(authority.setLoop(0, 8000, 10000, durationMs: _durationMs)),
        equals('room.not-playing'),
      );
      expect(authority.state.loopStartMs, isNull);
    });

    test('end before the start fails with room.loop-invalid (CTL-03)', () {
      final authority = playing();
      final before = authority.state.stateRevision;
      expect(
        _code(authority.setLoop(20000, 15000, 32000, durationMs: _durationMs)),
        equals('room.loop-invalid'),
      );
      expect(authority.state.loopStartMs, isNull);
      expect(authority.state.anchorPositionMs, equals(0));
      expect(authority.state.stateRevision, equals(before));
    });

    test('end equal to the start fails with room.loop-invalid (CTL-03)', () {
      expect(
        _code(playing().setLoop(20000, 20000, 32000, durationMs: _durationMs)),
        equals('room.loop-invalid'),
      );
    });

    test('a negative start fails with room.loop-invalid', () {
      expect(
        _code(playing().setLoop(-1, 20000, 32000, durationMs: _durationMs)),
        equals('room.loop-invalid'),
      );
    });

    test('an end past the duration fails with room.loop-invalid', () {
      expect(
        _code(playing()
            .setLoop(10000, _durationMs + 1, 32000, durationMs: _durationMs)),
        equals('room.loop-invalid'),
      );
    });

    test('an end equal to the duration is accepted (CTL-45)', () {
      final state = _ok(playing()
          .setLoop(10000, _durationMs, 32000, durationMs: _durationMs));
      expect(state.loopEndMs, equals(_durationMs));
    });

    test('clear with no loop fails and changes nothing', () {
      final authority = playing();
      final before = authority.state.stateRevision;
      expect(
        _code(authority.clearLoop(20000, durationMs: _durationMs)),
        equals('room.no-loop'),
      );
      expect(authority.state.stateRevision, equals(before));
      expect(authority.state.anchorEpochMs, equals(12000));
    });

    test('clear continues from the current room position (CTL-07)', () {
      final authority = looping();
      final before = authority.state.stateRevision;
      // 32000 + 500 breath + 3000 → the room is at 0:13.
      final state = _ok(authority.clearLoop(35500, durationMs: _durationMs));
      expect(state.loopStartMs, isNull);
      expect(state.loopEndMs, isNull);
      expect(state.phase, equals(RoomPhase.playing));
      expect(state.anchorPositionMs, equals(13000));
      expect(state.anchorEpochMs, equals(35500));
      expect(state.stateRevision, equals(before + 1));
      // Past the old loop end it keeps going, no wrap.
      expect(state.positionAt(35500 + 9000, _durationMs), equals(22000));
    });

    test('clear inside the breath continues from the loop start', () {
      final state = _ok(looping().clearLoop(32200, durationMs: _durationMs));
      expect(state.anchorPositionMs, equals(10000));
      expect(state.anchorEpochMs, equals(32200));
      expect(state.phase, equals(RoomPhase.playing));
    });

    test('clear while paused keeps the phase and the paused position', () {
      final authority = looping();
      _ok(authority.pause(35500, durationMs: _durationMs));
      final state = _ok(authority.clearLoop(40000, durationMs: _durationMs));
      expect(state.phase, equals(RoomPhase.paused));
      expect(state.anchorPositionMs, equals(13000));
      expect(state.loopStartMs, isNull);
    });

    test('pause and continue keep the loop and the metronome (CTL-09)', () {
      final authority = looping();
      _ok(authority.setMetronome(true));
      final paused = _ok(authority.pause(35500, durationMs: _durationMs));
      expect(paused.anchorPositionMs, equals(13000));
      expect(paused.loopStartMs, equals(10000));
      expect(paused.loopEndMs, equals(20000));
      expect(paused.metronomeOn, isTrue);

      final resumed = _ok(authority.start(40000));
      expect(resumed.anchorPositionMs, equals(13000));
      expect(resumed.anchorEpochMs, equals(42000));
      expect(resumed.loopStartMs, equals(10000));
      expect(resumed.loopEndMs, equals(20000));
      expect(resumed.metronomeOn, isTrue);
      // Resumes inside the section and wraps at its end again.
      expect(resumed.positionAt(42000 + 7000, _durationMs), equals(10000));
    });

    test('a song change clears the loop (CTL-11)', () {
      final authority = looping();
      _ok(authority.pause(35500, durationMs: _durationMs));
      final state = _ok(authority.changeSong('o-filho-prodigo'));
      expect(state.loopStartMs, isNull);
      expect(state.loopEndMs, isNull);
    });
  });

  group('metronome', () {
    test('off by default and after a song change without "ligar ao abrir"', () {
      final authority = _withSong();
      expect(authority.state.metronomeOn, isFalse);
      _ok(authority.setMetronome(true));
      expect(_ok(authority.changeSong('o-filho-prodigo')).metronomeOn, isFalse);
    });

    test('a song change with "ligar ao abrir" turns it on (CTL-21)', () {
      final authority = _withSong();
      final state =
          _ok(authority.changeSong('o-filho-prodigo', metronomeOn: true));
      expect(state.metronomeOn, isTrue);
      expect(state.songId, equals('o-filho-prodigo'));
    });

    test('switching keeps the anchor and the phase and bumps the revision', () {
      final authority = _withSong();
      _ok(authority.start(10000));
      final before = authority.state;
      final on = _ok(authority.setMetronome(true));
      expect(on.metronomeOn, isTrue);
      expect(on.phase, equals(RoomPhase.playing));
      expect(on.anchorPositionMs, equals(before.anchorPositionMs));
      expect(on.anchorEpochMs, equals(before.anchorEpochMs));
      expect(on.stateRevision, equals(before.stateRevision + 1));

      final off = _ok(authority.setMetronome(false));
      expect(off.metronomeOn, isFalse);
      expect(off.anchorEpochMs, equals(before.anchorEpochMs));
      expect(off.stateRevision, equals(before.stateRevision + 2));
    });
  });
}
