import 'dart:io';

import 'package:cantae/data/library/track_file_importer.dart' show sha256OfFile;
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:path/path.dart' as p;

/// Copies a picked audio into `<studio root>/<songId>/source.<ext>`, checks
/// it, stores its waveform beside it and saves the draft source (STU-03..08,
/// STU-55, STU-63). A refused file leaves nothing behind, and the previous
/// draft stays until the new source is accepted.
class StudioSourceImporter {
  StudioSourceImporter({
    required AudioToolkit toolkit,
    required StudioDraftRepository drafts,
    required TrackFilePicker picker,
    required Future<Directory> Function() resolveStudioRoot,
    Future<String> Function(String path) hashFile = sha256OfFile,
  })  : _toolkit = toolkit,
        _drafts = drafts,
        _picker = picker,
        _resolveStudioRoot = resolveStudioRoot,
        _hashFile = hashFile;

  final AudioToolkit _toolkit;
  final StudioDraftRepository _drafts;
  final TrackFilePicker _picker;
  final Future<Directory> Function() _resolveStudioRoot;
  final Future<String> Function(String path) _hashFile;

  /// 36 000 bytes for 60 minutes.
  static const peaksPerSecond = 10;

  static String sourcePath(Directory root, String songId, AudioFormat f) =>
      p.join(root.path, songId, 'source.${f.extension}');

  static String waveformPath(Directory root, String songId) =>
      p.join(root.path, songId, 'waveform.bin');

  /// `studio.unreadable` (STU-05) or `studio.too_large` (STU-06); a
  /// [StorageFailure] when the draft row cannot be saved.
  Future<Result<StudioSource, Failure>> import(
    String songId,
    PickedTrackFile file,
  ) async {
    try {
      return await _import(songId, file);
    } finally {
      await _picker.releaseTemporaryFiles();
    }
  }

  Future<Result<StudioSource, Failure>> _import(
    String songId,
    PickedTrackFile file,
  ) async {
    final AudioFormat? format;
    try {
      format = await _checkHeader(File(file.path));
    } on _TooLarge {
      return _failure('studio.too_large');
    } on FileSystemException {
      return _failure('studio.unreadable');
    }
    if (format == null) return _failure('studio.unreadable');

    final root = await _resolveStudioRoot();
    final folder = Directory(p.join(root.path, songId));
    // Staged beside the current draft, which stays until this one passes.
    final staged = File(p.join(folder.path, 'incoming.${format.extension}'));
    final stagedWave = File(p.join(folder.path, 'incoming-waveform.bin'));
    try {
      await folder.create(recursive: true);
      final part = await File(file.path).copy('${staged.path}.part');
      await part.rename(staged.path);
      final durationMs = (await _toolkit.probeDurationMs(staged.path))
          .when<int?>(success: (ms) => ms, failure: (_) => null);
      if (durationMs == null || durationMs > StudioLimits.maxSourceMs) {
        await _delete([staged]);
        return _failure(
            durationMs == null ? 'studio.unreadable' : 'studio.too_large');
      }
      final hasWaveform = await _writeWaveform(staged.path, stagedWave);
      final source = StudioSource(
        songId: songId,
        fileName: file.name,
        format: format,
        durationMs: durationMs,
        sizeBytes: await staged.length(),
        sha256: await _hashFile(staged.path),
        hasWaveform: hasWaveform,
      );
      return await _commit(root, source, staged, stagedWave);
    } on FileSystemException {
      await _delete([File('${staged.path}.part'), staged, stagedWave]);
      return _failure('studio.unreadable');
    }
  }

  /// The format by content; size is checked first, so a huge file is never
  /// read.
  Future<AudioFormat?> _checkHeader(File file) async {
    final size = await file.length();
    if (size > StudioLimits.maxSourceBytes) throw const _TooLarge();
    final raf = await file.open();
    try {
      return detectAudioFormat(await raf.read(audioHeaderLength));
    } finally {
      await raf.close();
    }
  }

  /// False when the toolkit cannot draw it: the cut still works (STU-63).
  Future<bool> _writeWaveform(String path, File out) async {
    final peaks = await _toolkit.waveform(path, peaksPerSecond: peaksPerSecond);
    final bytes = peaks.when(success: (b) => b, failure: (_) => null);
    if (bytes == null) return false;
    await out.writeAsBytes(bytes, flush: true);
    return true;
  }

  /// Swaps the staged files in for the old draft's and saves the source
  /// with no segments.
  Future<Result<StudioSource, Failure>> _commit(
    Directory root,
    StudioSource source,
    File staged,
    File stagedWave,
  ) async {
    final folder = staged.parent;
    await for (final entity in folder.list()) {
      if (entity.path != staged.path && entity.path != stagedWave.path) {
        await entity.delete(recursive: true);
      }
    }
    final files = [
      await staged.rename(sourcePath(root, source.songId, source.format)),
      if (source.hasWaveform)
        await stagedWave.rename(waveformPath(root, source.songId)),
    ];
    var saved = await _drafts.saveSource(source);
    if (saved.isSuccess) {
      saved = await _drafts.saveSegments(source.songId, const []);
    }
    final failure =
        saved.when<Failure?>(success: (_) => null, failure: (f) => f);
    if (failure == null) return Result.success(source);
    await _delete(files);
    return Result.failure(failure);
  }

  static Future<void> _delete(List<File> files) async {
    for (final f in files) {
      try {
        if (await f.exists()) await f.delete();
      } on FileSystemException {
        // Removed with the folder by the next import or discard.
      }
    }
  }

  static Result<T, StudioFailure> _failure<T>(String code) =>
      Result.failure(StudioFailure(code: code));
}

class _TooLarge implements Exception {
  const _TooLarge();
}
