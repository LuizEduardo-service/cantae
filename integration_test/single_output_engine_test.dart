import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/domain/audio/metronome_pulse_generator.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/infrastructure/audio/click_track_wav.dart';
import 'package:cantae/infrastructure/audio/multi_track_audio_engine.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// Device-only check that [MultiTrackAudioEngine] keeps the naipes together
/// (AD-027). It records the mixed output: the soprano clicks only on the
/// left channel, the other seven tracks only on the right.
///
/// Failure modes: a resume or a jump leaves tracks apart; a delayed track
/// enters early or late, also after pauses or a jump; M4A goes back to being
/// decoded while it plays.
///
/// Artifact: `[single-output]` lines in the `flutter test` output. Run with:
///   flutter test --no-uninstall -d <device-id> \
///     integration_test/single_output_engine_test.dart
/// Without `--no-uninstall` Flutter removes Cantaê, and its songs, from the
/// device.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('eight M4A tracks stay on the same sample', (tester) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/engine_test')
      ..createSync(recursive: true);
    addTearDown(() => dir.deleteSync(recursive: true));
    final wav = File('${dir.path}/clicks.wav');
    await wav.writeAsBytes(ClickTrackWav.encode(
      pulses: [
        for (var t = 100; t < _songMs; t += 250)
          MetronomePulse(positionMs: t, isDownbeat: false),
      ],
      durationMs: _songMs,
      sampleRate: _rate,
    ));
    for (final (name, pan) in [
      ('left', 'c0=c0|c1=0*c0'),
      ('right', 'c0=0*c0|c1=c0')
    ]) {
      final session = await FFmpegKit.executeWithArguments([
        '-y', '-i', wav.path, '-af', 'pan=stereo|$pan', //
        '-c:a', 'aac', '-b:a', '192k', '${dir.path}/$name.m4a',
      ]);
      expect(ReturnCode.isSuccess(await session.getReturnCode()), isTrue);
    }

    Song song({int delayMs = 0}) =>
        Song(id: 's', name: 's', author: 's', tracks: [
          for (var i = 0; i < 8; i++)
            SongTrack(
              id: '$i',
              filePath: i == 0
                  ? '${dir.path}/left.m4a'
                  : File('${dir.path}/right.m4a')
                      .copySync('${dir.path}/right$i.m4a')
                      .path,
              naipe: Naipe.values[i % 4],
              startDelayMs: i == 0 ? 0 : delayMs,
            ),
        ]);

    final engine = MultiTrackAudioEngine();
    addTearDown(engine.dispose);
    final random = Random(11);
    Future<void> play() => engine.playAt(DateTime.now());
    Future<void> quiet() async {
      for (var i = 0; i < 8; i++) {
        await engine.setTrackVolume('$i', 0.03);
      }
    }

    var watch = Stopwatch()..start();
    await engine.loadSong(song());
    _log(
        'first load, 8 M4A of ${_songMs ~/ 1000} s: ${watch.elapsedMilliseconds} ms');
    watch = Stopwatch()..start();
    await engine.loadSong(song());
    _log('second load: ${watch.elapsedMilliseconds} ms');
    await quiet();

    _check(
        '40 pauses',
        0,
        await _record(() async {
          for (var i = 0; i < 40; i++) {
            await play();
            await _wait(320 + random.nextInt(60));
            await engine.pause();
            await _wait(20 + random.nextInt(60));
          }
        }),
        pairs: 30);

    _check(
        '30 jumps while playing',
        0,
        await _record(() async {
          await play();
          for (var i = 0; i < 30; i++) {
            await engine.seekAllTo(random.nextInt(_songMs - 2000));
            await _wait(420);
          }
          await engine.pause();
        }),
        pairs: 30);

    // The other seven enter 1090 ms later, so their clicks land 90 ms after
    // the soprano's.
    await engine.loadSong(song(delayMs: 1090));
    await quiet();
    for (var i = 0; i < 5; i++) {
      await _wait(700); // the audio device goes to sleep between rounds
      final entry = await _record(() async {
        await engine.seekAllTo(0);
        await play();
        // Between two clicks: a click cut by the pause would count twice.
        await _wait(340 + 250 * (i % 3));
        await engine.pause();
        await _wait(200);
        await play();
        await _wait(1800);
        await engine.pause();
      });
      _check('entry $i after a pause', 90, entry, pairs: 3);
      final first = entry.right.first;
      expect(entry.left.where((l) => l < first), hasLength(5),
          reason: 'the soprano clicks 5 times before the others enter');
    }
    for (final from in [400, 777]) {
      final entry = await _record(() async {
        await engine.seekAllTo(from);
        await play();
        await _wait(1800);
        await engine.pause();
      });
      _check('jump to $from ms, before the entry', 90, entry, pairs: 3);
    }
    await engine.seekAllTo(20000);
    _check(
        'jump past the entry',
        90,
        await _record(() async {
          await play();
          await _wait(1000);
          await engine.pause();
        }),
        pairs: 3);
  }, timeout: const Timeout(Duration(minutes: 4)));
}

const _songMs = 60000;
const _rate = 44100;

// ignore: avoid_print
void _log(String line) => print('[single-output] $line');

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

typedef _Clicks = ({List<int> left, List<int> right});

/// Where each channel of the mixed output clicks, in samples.
Future<_Clicks> _record(Future<void> Function() body) async {
  final bytes = BytesBuilder();
  final subscription =
      SoLoud.instance.startMixerOutputStream().listen(bytes.add);
  await body();
  SoLoud.instance.stopMixerOutputStream();
  await _wait(50);
  await subscription.cancel();
  final data = bytes.takeBytes();
  final samples = data.buffer.asFloat32List(0, data.length ~/ 4);
  return (left: _onsets(samples, 0), right: _onsets(samples, 1));
}

List<int> _onsets(Float32List samples, int channel) {
  var peak = 0.0;
  for (var i = channel; i < samples.length; i += 2) {
    peak = max(peak, samples[i].abs());
  }
  final onsets = <int>[];
  var last = -_rate;
  for (var i = channel; i < samples.length; i += 2) {
    if (peak == 0 || samples[i].abs() < peak * 0.3) continue;
    final frame = i ~/ 2;
    if (frame - last > _rate ~/ 20) onsets.add(frame);
    last = frame;
  }
  return onsets;
}

/// Every right click must come [wantMs] after a left one, within 1 ms.
void _check(String name, int wantMs, _Clicks clicks, {required int pairs}) {
  final errors = <double>[];
  for (final right in clicks.right) {
    final offsets = [
      for (final left in clicks.left)
        ((right - left) * 1000 / _rate - wantMs).abs(),
    ];
    final nearest = offsets.isEmpty ? double.infinity : offsets.reduce(min);
    // A left click cut off by a pause has no pair.
    if (nearest < 110) errors.add(nearest);
  }
  final worst = errors.isEmpty ? double.infinity : errors.reduce(max);
  _log('$name: ${errors.length} clicks, worst ${worst.toStringAsFixed(2)} ms');
  expect(errors.length, greaterThanOrEqualTo(pairs), reason: name);
  expect(worst, lessThan(1), reason: name);
}
