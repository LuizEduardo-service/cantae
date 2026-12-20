import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:path/path.dart' as p;

/// The bytes the fake writes for the output named `<id>.m4a`: an M4A
/// header (`ftyp`) and the id, so every output has its own hash.
List<int> fakeM4a(String id) => [
      0, 0, 0, 0x18, ...ascii.encode('ftypM4A '), //
      ...utf8.encode(id), ...List<int>.filled(1000, 3),
    ];

/// [AudioToolkit] without FFmpeg: answers from fields set by the test, and
/// `extract` writes a real file at the output path.
class FakeAudioToolkit implements AudioToolkit {
  /// Probe answer for a source; null means `studio.unreadable`.
  int? durationMs = 1200000;

  /// Waveform answer; null means it could not be drawn.
  Uint8List? peaks = Uint8List.fromList([0, 128, 255]);

  /// Output ids (file name without `.m4a`) whose cut fails.
  final failIds = <String>{};

  /// Output id → ms the probed output differs from the requested cut.
  final skewMs = <String, int>{};

  /// Output id whose cut writes half its file and waits for `cancel()`.
  String? holdId;

  final probed = <String>[];
  final waveformed = <String>[];
  final extracted = <({String source, int startMs, int endMs})>[];

  /// Output ids whose job got `cancel()`.
  final cancelled = <String>[];
  final _outputs = <String, int>{};

  @override
  Future<Result<int, StudioFailure>> probeDurationMs(String path) async {
    probed.add(path);
    final ms = _outputs[path] ?? durationMs;
    return ms == null
        ? Result.failure(StudioFailure(code: 'studio.unreadable'))
        : Result.success(ms);
  }

  @override
  Future<Result<Uint8List, StudioFailure>> waveform(
    String path, {
    required int peaksPerSecond,
  }) async {
    waveformed.add(path);
    final p = peaks;
    return p == null
        ? Result.failure(StudioFailure(code: 'studio.unreadable'))
        : Result.success(p);
  }

  @override
  ExtractionJob extract({
    required String source,
    required int startMs,
    required int endMs,
    required String output,
  }) {
    extracted.add((source: source, startMs: startMs, endMs: endMs));
    final id = p.basenameWithoutExtension(output);
    final length = endMs - startMs;
    final job = _FakeJob(() => cancelled.add(id));
    () async {
      await File(output).writeAsBytes(fakeM4a(id));
      job._progress.add(length ~/ 2);
      if (id == holdId) return;
      job._progress.add(length);
      if (failIds.contains(id)) {
        job._finish(
            Result.failure(StudioFailure(code: 'studio.extract_failed')));
      } else {
        _outputs[output] = length + (skewMs[id] ?? 0);
        job._finish(const Result.success(Unit()));
      }
    }();
    return job;
  }
}

class _FakeJob implements ExtractionJob {
  _FakeJob(this._onCancel);

  final void Function() _onCancel;
  final _progress = StreamController<int>();
  final _done = Completer<Result<Unit, StudioFailure>>();

  @override
  Stream<int> get progress => _progress.stream;

  @override
  Future<Result<Unit, StudioFailure>> get done => _done.future;

  void _finish(Result<Unit, StudioFailure> result) {
    if (_done.isCompleted) return;
    _done.complete(result);
    _progress.close();
  }

  /// Like FFmpeg: the partial output stays for the caller to delete.
  @override
  void cancel() {
    _onCancel();
    _finish(Result.failure(StudioFailure(code: 'studio.cancelled')));
  }
}
