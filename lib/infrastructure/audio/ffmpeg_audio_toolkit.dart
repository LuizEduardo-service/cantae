import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/level.dart';
import 'package:ffmpeg_kit_flutter_new_audio/log_redirection_strategy.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Sample rate of the PCM decoded for the waveform.
const _waveformRate = 2000;

/// The FFmpeg arguments that re-encode `[startMs, endMs)` of [source] into
/// [output] as AAC-LC M4A (AD-023). Always a list: a path is one argument
/// whatever it contains (STU-58).
List<String> cutArguments({
  required String source,
  required int startMs,
  required int endMs,
  required String output,
}) =>
    [
      '-y',
      '-ss',
      _seconds(startMs),
      '-i',
      source,
      '-t',
      _seconds(endMs - startMs),
      '-vn',
      '-c:a',
      'aac',
      '-b:a',
      '${StudioLimits.outputBitrate ~/ 1000}k',
      '-ar',
      '44100',
      output,
    ];

String _seconds(int ms) =>
    '${ms ~/ 1000}.${(ms % 1000).toString().padLeft(3, '0')}';

Future<void>? _silenced;

/// FFmpeg output never reaches the console: it would carry paths and file
/// names (STU-59).
Future<void> _silenceLogs() => _silenced ??= () async {
      FFmpegKitConfig.setLogRedirectionStrategy(
          LogRedirectionStrategy.neverPrintLogs);
      await FFmpegKitConfig.setLogLevel(Level.avLogQuiet);
    }();

/// Decodes [source] into a 16-bit WAV at [output], whatever [output] is
/// named. Keeps the sample rate and channels. False when FFmpeg fails.
Future<bool> decodeToWav(String source, String output) async {
  await _silenceLogs();
  final session = await FFmpegKit.executeWithArguments([
    '-y', '-i', source, '-vn', '-c:a', 'pcm_s16le', '-f', 'wav', output, //
  ]);
  return ReturnCode.isSuccess(await session.getReturnCode());
}

/// [AudioToolkit] on FFmpegKit (AD-023). Only this file imports the plugin.
class FfmpegAudioToolkit implements AudioToolkit {
  const FfmpegAudioToolkit();

  @override
  Future<Result<int, StudioFailure>> probeDurationMs(String path) async {
    try {
      await _silenceLogs();
      final session = await FFprobeKit.getMediaInformation(path);
      final seconds =
          double.tryParse(session.getMediaInformation()?.getDuration() ?? '');
      if (seconds == null || seconds <= 0) return _failure('studio.unreadable');
      return Result.success((seconds * 1000).round());
    } catch (_) {
      return _failure('studio.unreadable');
    }
  }

  @override
  Future<Result<Uint8List, StudioFailure>> waveform(
    String path, {
    required int peaksPerSecond,
  }) async {
    final pcm = File(p.join((await getTemporaryDirectory()).path, 'studio',
        'waveform-${DateTime.now().microsecondsSinceEpoch}.pcm'));
    try {
      await _silenceLogs();
      await pcm.parent.create(recursive: true);
      final session = await FFmpegKit.executeWithArguments([
        '-y', '-i', path, '-vn', '-ac', '1', '-ar', '$_waveformRate', //
        '-f', 's16le', '-c:a', 'pcm_s16le', pcm.path,
      ]);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) {
        return _failure('studio.unreadable');
      }
      final pcmPath = pcm.path;
      return Result.success(
          await Isolate.run(() => _peaks(pcmPath, peaksPerSecond)));
    } catch (_) {
      return _failure('studio.unreadable');
    } finally {
      if (await pcm.exists()) await pcm.delete();
    }
  }

  @override
  ExtractionJob extract({
    required String source,
    required int startMs,
    required int endMs,
    required String output,
  }) {
    final job = _FfmpegJob();
    if (startMs < 0 ||
        endMs <= startMs ||
        !p.isAbsolute(source) ||
        !p.isAbsolute(output)) {
      job._finish(_failure('studio.extract_failed'));
    } else {
      job._start(cutArguments(
          source: source, startMs: startMs, endMs: endMs, output: output));
    }
    return job;
  }
}

Result<T, StudioFailure> _failure<T>(String code) =>
    Result.failure(StudioFailure(code: code));

/// Peaks 0–255 of 16-bit mono PCM, [peaksPerSecond] per second.
Uint8List _peaks(String pcmPath, int peaksPerSecond) {
  final bytes = File(pcmPath).readAsBytesSync();
  final samples = bytes.buffer.asInt16List(0, bytes.lengthInBytes ~/ 2);
  final out = Uint8List(
      (samples.length * peaksPerSecond + _waveformRate - 1) ~/ _waveformRate);
  for (var i = 0; i < samples.length; i++) {
    final b = i * peaksPerSecond ~/ _waveformRate;
    out[b] = max(out[b], min(255, samples[i].abs() >> 7));
  }
  return out;
}

class _FfmpegJob implements ExtractionJob {
  final _progress = StreamController<int>.broadcast();
  final _done = Completer<Result<Unit, StudioFailure>>();
  int? _sessionId;
  bool _cancelled = false;

  @override
  Stream<int> get progress => _progress.stream;

  @override
  Future<Result<Unit, StudioFailure>> get done => _done.future;

  Future<void> _start(List<String> args) async {
    try {
      await _silenceLogs();
      final session = await FFmpegKit.executeWithArgumentsAsync(
        args,
        (s) async {
          final code = await s.getReturnCode();
          _finish(ReturnCode.isSuccess(code)
              ? const Result.success(Unit())
              : _failure(_cancelled || ReturnCode.isCancel(code)
                  ? 'studio.cancelled'
                  : 'studio.extract_failed'));
        },
        null,
        (statistics) {
          if (!_progress.isClosed) _progress.add(statistics.getTime());
        },
      );
      _sessionId = session.getSessionId();
      if (_cancelled) await FFmpegKit.cancel(_sessionId);
    } catch (_) {
      _finish(_failure('studio.extract_failed'));
    }
  }

  void _finish(Result<Unit, StudioFailure> result) {
    if (_done.isCompleted) return;
    _done.complete(result);
    _progress.close();
  }

  @override
  void cancel() {
    _cancelled = true;
    final id = _sessionId;
    if (id != null) FFmpegKit.cancel(id);
  }
}
