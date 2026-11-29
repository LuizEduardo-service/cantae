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
}
