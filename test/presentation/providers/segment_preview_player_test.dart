import 'package:cantae/presentation/providers/segment_preview_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

import '../../infrastructure/audio/fakes/fake_just_audio_platform.dart';

// Failure modes (STU-23..27):
// - the preview plays the whole source instead of the segment, or from the
//   wrong start;
// - reaching the end leaves the player playing, or stays at the end
//   instead of going back to the segment start;
// - new limits during the preview are ignored, or re-clip another segment;
// - "Ouvir" on a second segment leaves the first one as the one playing;
// - "Parar" or leaving the Studio (dispose) keeps the audio going;
// - the playhead is reported relative to the clip, not to the source.
PlaybackEventMessage _event(ProcessingStateMessage state, Duration at) =>
    PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: at,
      bufferedPosition: at,
      duration: null,
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeJustAudioPlatform platform;
  late SegmentPreviewPlayer preview;

  setUp(() {
    platform = FakeJustAudioPlatform();
    JustAudioPlatform.instance = platform;
    preview =
        SegmentPreviewPlayer(AudioPlayer(handleAudioSessionActivation: false));
  });

  tearDown(() => preview.dispose());

  ClippingAudioSourceMessage lastClip() =>
      platform.created.single.loadCalls.last.audioSourceMessage
          as ClippingAudioSourceMessage;

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('play clips the source to the segment and starts it', () async {
    await preview.play('s1', '/studio/ave/source.mp3', 5000, 10000);
    await settle();

    final clip = lastClip();
    expect(clip.child.uri, Uri.file('/studio/ave/source.mp3').toString());
    expect(clip.start, const Duration(milliseconds: 5000));
    expect(clip.end, const Duration(milliseconds: 10000));
    expect(platform.created.single.playCalls, hasLength(1));
    expect(preview.playingId, 's1');
  });

  test('the playhead is reported in source milliseconds', () async {
    final positions = <int>[];
    final sub = preview.positionMs.listen(positions.add);
    addTearDown(sub.cancel);
    await preview.play('s1', '/src.mp3', 5000, 10000);

    platform.created.single.emitPlaybackEvent(
        _event(ProcessingStateMessage.ready, const Duration(seconds: 2)));
    await settle();

    // just_audio extrapolates a playing position from the wall clock, so the
    // event can read 1 ms late; 2000 (clip-relative) still fails.
    expect(positions.any((ms) => ms >= 7000 && ms < 7100), isTrue,
        reason: 'got $positions');
  });

  test('reaching the end pauses and goes back to the segment start', () async {
    final playing = <String?>[];
    final sub = preview.playingIds.listen(playing.add);
    addTearDown(sub.cancel);
    await preview.play('s1', '/src.mp3', 5000, 10000);
    final fake = platform.created.single;

    fake.emitPlaybackEvent(
        _event(ProcessingStateMessage.completed, const Duration(seconds: 5)));
    await settle();
    await settle();

    expect(fake.pauseCalls, isNotEmpty);
    expect(fake.seekCalls.last.position, Duration.zero,
        reason: 'zero is the clip start');
    expect(preview.playingId, isNull);
    expect(playing, ['s1', null]);
  });

  test('new limits during the preview re-clip it', () async {
    await preview.play('s1', '/src.mp3', 5000, 10000);

    await preview.updateClip('s1', 5500, 9000);

    expect(lastClip().start, const Duration(milliseconds: 5500));
    expect(lastClip().end, const Duration(milliseconds: 9000));
    expect(preview.playingId, 's1');
  });

  test('new limits of a segment not playing change nothing', () async {
    await preview.play('s1', '/src.mp3', 5000, 10000);
    final loads = platform.created.single.loadCalls.length;

    await preview.updateClip('s2', 0, 1000);

    expect(platform.created.single.loadCalls, hasLength(loads));
    expect(lastClip().start, const Duration(milliseconds: 5000));
  });

  test('playing another segment stops the first', () async {
    final playing = <String?>[];
    final sub = preview.playingIds.listen(playing.add);
    addTearDown(sub.cancel);
    await preview.play('s1', '/src.mp3', 5000, 10000);

    await preview.play('s2', '/src.mp3', 20000, 30000);
    await settle();

    expect(preview.playingId, 's2');
    expect(lastClip().start, const Duration(milliseconds: 20000));
    expect(lastClip().end, const Duration(milliseconds: 30000));
    expect(playing, ['s1', null, 's2']);
  });

  test('stop pauses the preview', () async {
    await preview.play('s1', '/src.mp3', 5000, 10000);

    await preview.stop();

    expect(platform.created.single.pauseCalls, isNotEmpty);
    expect(preview.playingId, isNull);
  });

  test('dispose stops the preview', () async {
    await preview.play('s1', '/src.mp3', 5000, 10000);

    await preview.dispose();
    await settle();

    expect(platform.created.single.disposed, isTrue);
    expect(preview.playingId, isNull);
  });
}
