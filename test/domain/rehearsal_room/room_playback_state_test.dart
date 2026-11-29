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
}
