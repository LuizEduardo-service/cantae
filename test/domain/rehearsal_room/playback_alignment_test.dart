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
}
