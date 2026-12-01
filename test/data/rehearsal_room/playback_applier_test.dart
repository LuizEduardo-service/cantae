import 'dart:async';

import 'package:cantae/data/rehearsal_room/playback_applier.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';

// Failure modes (REH-20, REH-22, REH-24, REH-25, REH-28; design
// "PlaybackApplier"; reviews "Carried to T17"):
// - the same state arriving twice (a resend, the answer to Ready) calls the
//   engine again and makes the audio jump;
// - an older state (lower revision, delayed on the wire) overrides a newer
//   one;
// - playing → paused does not pause, or pauses at the wrong position;
// - a start anchored ahead plays at once, or from the wrong position;
// - a state whose instant already passed starts from the old anchor
//   instead of the position that corresponds to the elapsed time;
// - the end of the song is reported more than once, or not at all;
// - a state applied before the song is loaded (duration unknown or 0) is
//   planned as Finished and the song never starts.
//
// Loop repetitions (CTL-05, CTL-09, CTL-45, CTL-47; design "PlaybackApplier
// — loop jumps and adopt"), on a test clock:
// - the device waits for a network message to repeat, or jumps at an
//   instant other than the loop end, or restarts before the 500 ms breath;
// - the same state twice schedules two timers and jumps twice per cycle;
// - a pause (HoldAt) or a newer state leaves the old timer jumping;
// - a loop ending at the song's end reports finished instead of wrapping;
// - adopting a running state touches the engine (an audible gap on the
//   handover) or forgets to keep repeating the loop;
// - a jump fires after dispose.
void main() {
  const now = 1000000;
  const duration = 180000;
  late RecordingAudioEngine engine;
  late PlaybackApplier applier;
  var clock = now;

  RoomPlaybackState playing(int position, int epoch, int revision) =>
      RoomPlaybackState(
        songId: 'song-ave-verum',
        songRevision: 1,
        phase: RoomPhase.playing,
        anchorPositionMs: position,
        anchorEpochMs: epoch,
        stateRevision: revision,
      );

  RoomPlaybackState paused(int position, int revision) => RoomPlaybackState(
        songId: 'song-ave-verum',
        songRevision: 1,
        phase: RoomPhase.paused,
        anchorPositionMs: position,
        anchorEpochMs: now,
        stateRevision: revision,
      );

  setUp(() {
    clock = now;
    engine = RecordingAudioEngine(duration: duration);
    applier = PlaybackApplier(engine: engine, nowMs: () => clock);
  });

  tearDown(() async {
    applier.dispose();
    await engine.close();
  });

  test(
      'a start anchored ahead seeks to the anchor and plays at its instant '
      '(REH-20)', () async {
    await applier.apply(playing(10000, now + 2000, 1));

    expect(engine.calls, ['seekAllTo:10000', 'playAt:${now + 2000}']);
  });

  test('the same state twice calls the engine once', () async {
    await applier.apply(playing(10000, now + 2000, 1));
    engine.clear();

    await applier.apply(playing(10000, now + 2000, 1));

    expect(engine.calls, isEmpty);
  });

  test('an older revision is ignored', () async {
    await applier.apply(paused(30000, 5));
    engine.clear();

    await applier.apply(playing(0, now + 2000, 4));

    expect(engine.calls, isEmpty);
  });

  test('playing → paused pauses and holds at the paused position (REH-22)',
      () async {
    await applier.apply(playing(10000, now + 2000, 1));
    engine.clear();

    await applier.apply(paused(42000, 2));

    expect(engine.calls, ['pause', 'seekAllTo:42000']);
  });

  test('continuing while playing pauses first, then seeks and plays (REH-24)',
      () async {
    await applier.apply(playing(10000, now + 2000, 1));
    engine.clear();

    await applier.apply(playing(42000, now + 2000, 2));

    expect(engine.calls, ['pause', 'seekAllTo:42000', 'playAt:${now + 2000}']);
  });

  test(
      'a state whose instant passed plays 300 ms ahead at the elapsed '
      'position (REH-28)', () async {
    await applier.apply(playing(10000, now - 5000, 1));

    // 10000 + (now + 300 - (now - 5000)) = 15300
    expect(engine.calls, ['seekAllTo:15300', 'playAt:${now + 300}']);
  });

  test('stopped holds at 0 (REH-25)', () async {
    await applier.apply(playing(10000, now + 2000, 1));
    engine.clear();

    await applier.apply(const RoomPlaybackState(
      songId: 'song-ave-verum',
      songRevision: 1,
      stateRevision: 2,
    ));

    expect(engine.calls, ['pause', 'seekAllTo:0']);
  });

  test('the engine reaching the end emits finished once (REH-25)', () async {
    final finished = <Object>[];
    applier.finished.listen(finished.add);
    await applier.apply(playing(0, now - 1000, 1));

    engine.emitPosition(duration - 1);
    engine.emitPosition(duration);
    engine.emitPosition(duration);
    await pumpEventQueue();

    expect(finished, hasLength(1));
  });

  test('a state already past the end emits finished once (REH-25)', () async {
    final finished = <Object>[];
    applier.finished.listen(finished.add);

    await applier.apply(playing(duration - 100, now - 1000, 1));
    await applier.apply(playing(duration - 100, now - 1000, 1));
    await pumpEventQueue();

    expect(finished, hasLength(1));
    expect(engine.calls.where((c) => c.startsWith('playAt')), isEmpty);
  });

  test('a paused engine at the end does not emit finished', () async {
    final finished = <Object>[];
    applier.finished.listen(finished.add);
    await applier.apply(paused(duration, 1));

    engine.emitPosition(duration);
    await pumpEventQueue();

    expect(finished, isEmpty);
  });

  test(
      'before the song is loaded nothing is planned; once loaded the '
      'latest state applies', () async {
    final finished = <Object>[];
    applier.finished.listen(finished.add);
    for (final unknown in [null, 0]) {
      engine.duration = unknown;
      await applier.apply(playing(10000, now + 2000, 1));
      expect(engine.calls, isEmpty, reason: 'duration $unknown');
    }
    await applier.apply(playing(12000, now + 2000, 2));

    engine.duration = duration;
    await applier.songLoaded();

    expect(engine.calls, ['seekAllTo:12000', 'playAt:${now + 2000}']);
    expect(finished, isEmpty);
  });

  test('position is the engine position', () async {
    final positions = <int>[];
    applier.position.listen(positions.add);

    engine.emitPosition(1200);
    engine.emitPosition(1300);
    await pumpEventQueue();

    expect(positions, [1200, 1300]);
  });

  group('room loop', () {
    // Loop 0:10–0:20 marked at `now`: the room is at the end, so the breath
    // starts at once (cycle = 10000 + 500).
    const loopStart = 10000;
    const loopEnd = 20000;
    const cycle = loopEnd - loopStart + RoomPlaybackState.loopBreathMs;

    RoomPlaybackState looping(int revision,
            {int start = loopStart, int end = loopEnd}) =>
        RoomPlaybackState(
          songId: 'song-ave-verum',
          songRevision: 1,
          phase: RoomPhase.playing,
          anchorPositionMs: end,
          anchorEpochMs: now,
          stateRevision: revision,
          loopStartMs: start,
          loopEndMs: end,
        );

    List<String> jump(int atMs, {int start = loopStart}) =>
        ['pause', 'seekAllTo:$start', 'playAt:${atMs + 500}'];

    // Built inside each test so its futures and timers run on the test's
    // fake time; [clock] follows that time.
    late RecordingAudioEngine loopEngine;
    late PlaybackApplier loopApplier;

    void loopTest(
        String description, Future<void> Function(WidgetTester) body) {
      testWidgets(description, (tester) async {
        loopEngine = RecordingAudioEngine(duration: duration);
        loopApplier = PlaybackApplier(engine: loopEngine, nowMs: () => clock);
        await body(tester);
        loopApplier.dispose();
        unawaited(loopEngine.close());
      });
    }

    // Timers run on the test's fake time; [clock] follows it.
    Future<void> advanceTo(WidgetTester tester, int epochMs) async {
      final step = epochMs - clock;
      clock = epochMs;
      await tester.pump(Duration(milliseconds: step));
    }

    loopTest(
        'three repetitions jump three times at the loop end with no new state '
        '(CTL-05)', (tester) async {
      await loopApplier.apply(looping(1));
      expect(loopEngine.calls, ['seekAllTo:$loopStart', 'playAt:${now + 500}']);
      loopEngine.clear();

      await advanceTo(tester, now + cycle - 1);
      expect(loopEngine.calls, isEmpty, reason: 'no jump before the loop end');

      await advanceTo(tester, now + cycle);
      await advanceTo(tester, now + 2 * cycle);
      await advanceTo(tester, now + 3 * cycle);

      expect(loopEngine.calls, [
        ...jump(now + cycle),
        ...jump(now + 2 * cycle),
        ...jump(now + 3 * cycle),
      ]);
    });

    loopTest('a pause cancels the jump (CTL-09)', (tester) async {
      await loopApplier.apply(looping(1));
      await loopApplier.apply(const RoomPlaybackState(
        songId: 'song-ave-verum',
        songRevision: 1,
        phase: RoomPhase.paused,
        anchorPositionMs: 12000,
        anchorEpochMs: now,
        stateRevision: 2,
        loopStartMs: loopStart,
        loopEndMs: loopEnd,
      ));
      loopEngine.clear();

      await advanceTo(tester, now + 3 * cycle);

      expect(loopEngine.calls, isEmpty);
    });

    loopTest('a newer state replaces the old loop timer', (tester) async {
      await loopApplier.apply(looping(1));
      // The master clears the loop at now + 2000: the room continues from
      // 0:11.5 with no jump at the old loop end.
      await advanceTo(tester, now + 2000);
      await loopApplier.apply(const RoomPlaybackState(
        songId: 'song-ave-verum',
        songRevision: 1,
        phase: RoomPhase.playing,
        anchorPositionMs: 11500,
        anchorEpochMs: now + 2000,
        stateRevision: 2,
      ));
      loopEngine.clear();

      await advanceTo(tester, now + 3 * cycle);

      expect(loopEngine.calls, isEmpty);
    });

    loopTest('the same loop state twice keeps one jump per repetition (CTL-47)',
        (tester) async {
      await loopApplier.apply(looping(1));
      await loopApplier.apply(looping(1));
      loopEngine.clear();

      await advanceTo(tester, now + cycle);

      expect(loopEngine.calls, jump(now + cycle));
    });

    loopTest(
        'a loop ending at the song end wraps and never reports finished '
        '(CTL-45)', (tester) async {
      final finished = <Object>[];
      loopApplier.finished.listen(finished.add);
      await loopApplier.apply(looping(1, start: 170000, end: duration));
      loopEngine.clear();

      loopEngine.emitPosition(duration);
      await advanceTo(tester, now + 10500);

      expect(finished, isEmpty);
      expect(loopEngine.calls, jump(now + 10500, start: 170000));
    });

    loopTest(
        'adopt calls nothing on the engine, skips the same revision and keeps '
        'the loop going', (tester) async {
      await loopApplier.adopt(looping(4));
      await loopApplier.apply(looping(4));
      expect(loopEngine.calls, isEmpty);

      await advanceTo(tester, now + cycle);

      expect(loopEngine.calls, jump(now + cycle));
    });

    loopTest('dispose cancels the jump', (tester) async {
      await loopApplier.apply(looping(1));
      loopEngine.clear();

      loopApplier.dispose();
      await advanceTo(tester, now + 2 * cycle);

      expect(loopEngine.calls, isEmpty);
    });
  });
}
