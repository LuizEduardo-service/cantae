import 'dart:io';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/infrastructure/audio/ffmpeg_audio_toolkit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Device-only check of [FfmpegAudioToolkit] on the real FFmpegKit
/// (STU-05, STU-07, STU-32, STU-33, STU-62).
///
/// Failure modes: the probe misreads a 20-minute MP3; the waveform has the
/// wrong number of peaks; a cut drifts more than 50 ms from the asked
/// duration, or the cut that ends at the source end loses its tail;
/// cancelling does not end as `studio.cancelled`; a PNG renamed to `.mp3`
/// passes the probe.
///
/// Artifact: `[studio-toolkit]` lines in the `flutter test` output. Run with:
///   flutter test integration_test/studio_toolkit_test.dart -d <device-id>
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('probe, waveform, cuts, cancel and an unreadable file',
      (tester) async {
    const toolkit = FfmpegAudioToolkit();
    final dir = Directory(
        p.join((await getTemporaryDirectory()).path, 'studio_toolkit_test'))
      ..createSync(recursive: true);
    addTearDown(() => dir.deleteSync(recursive: true));
    final src = p.join(dir.path, 'source.mp3');

    // 20 min, stereo, four tones of 5 min each.
    final generated = await FFmpegKit.executeWithArguments([
      '-y',
      for (final hz in [262, 330, 392, 523]) ...[
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=$hz:duration=300:sample_rate=44100',
      ],
      '-filter_complex', '[0][1][2][3]concat=n=4:v=0:a=1', //
      '-ac', '2', '-c:a', 'libmp3lame', '-b:a', '192k', src,
    ]);
    expect(ReturnCode.isSuccess(await generated.getReturnCode()), isTrue);

    final total = _value(await toolkit.probeDurationMs(src));
    _log('probe: $total ms (want 1200000 ±${StudioLimits.toleranceMs})');
    expect(
        (total - 1200000).abs(), lessThanOrEqualTo(StudioLimits.toleranceMs));

    var watch = Stopwatch()..start();
    final peaks = _value(await toolkit.waveform(src, peaksPerSecond: 10));
    _log('waveform: ${peaks.length} bytes at 10 peaks/s '
        'in ${watch.elapsedMilliseconds} ms (want 12000)');
    expect(peaks.length, 12000);

    const cuts = [
      (0, 300000),
      (300000, 600500),
      (600500, 900250),
      (900250, 1200000), // ends at the source end (STU-62)
    ];
    for (final (i, (start, end)) in cuts.indexed) {
      final out = p.join(dir.path, 'seg$i.m4a');
      watch = Stopwatch()..start();
      final job =
          toolkit.extract(source: src, startMs: start, endMs: end, output: out);
      var lastProgress = 0;
      final sub = job.progress.listen((ms) => lastProgress = ms);
      expect((await job.done).isSuccess, isTrue);
      await sub.cancel();
      final got = _value(await toolkit.probeDurationMs(out));
      _log('cut $i [$start, $end): want ${end - start} ms, got $got ms '
          '(diff ${got - (end - start)} ms), last progress $lastProgress ms, '
          '${watch.elapsedMilliseconds} ms');
      expect((got - (end - start)).abs(),
          lessThanOrEqualTo(StudioLimits.toleranceMs));
    }

    final cancelled = toolkit.extract(
        source: src,
        startMs: 0,
        endMs: 1200000,
        output: p.join(dir.path, 'cancel.m4a'));
    await cancelled.progress.first;
    cancelled.cancel();
    final cancelCode =
        _code(await cancelled.done.timeout(const Duration(seconds: 30)));
    _log('cancel: $cancelCode');
    expect(cancelCode, 'studio.cancelled');

    final png = File(p.join(dir.path, 'foto.mp3'))
      ..writeAsBytesSync([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
        ...List.filled(4096, 7),
      ]);
    final pngCode = _code(await toolkit.probeDurationMs(png.path));
    _log('renamed PNG probe: $pngCode');
    expect(pngCode, 'studio.unreadable');
  }, timeout: const Timeout(Duration(minutes: 20)));
}

void _log(String line) {
  // ignore: avoid_print
  print('[studio-toolkit] $line');
}

T _value<T>(Result<T, StudioFailure> r) =>
    r.when(success: (v) => v, failure: (f) => fail(f.code));

String? _code<T>(Result<T, StudioFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);
