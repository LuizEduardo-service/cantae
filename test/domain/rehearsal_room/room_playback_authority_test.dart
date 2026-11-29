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
}
