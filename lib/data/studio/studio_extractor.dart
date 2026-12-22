import 'dart:io';

import 'package:cantae/data/ids/uuid_v4.dart';
import 'package:cantae/data/library/song_tracks_saver.dart';
import 'package:cantae/data/library/track_file_inspector.dart';
import 'package:cantae/data/studio/studio_source_importer.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/repositories/custom_naipe_repository.dart';
import 'package:cantae/domain/studio/extraction_plan.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:path/path.dart' as p;

sealed class ExtractionEvent {
  const ExtractionEvent();
}

/// "Soprano: 40 %" (STU-31).
final class ExtractionProgress extends ExtractionEvent {
  const ExtractionProgress(this.segmentId, this.percent);

  final String segmentId;
  final int percent;
}

/// Nothing started: `studio.no_space` (STU-38).
final class ExtractionRefused extends ExtractionEvent {
  const ExtractionRefused(this.failure);

  final StudioFailure failure;
}

/// Stopped before publishing: the song and the segments are as they were
/// (STU-36).
final class ExtractionCancelled extends ExtractionEvent {
  const ExtractionCancelled();
}

/// Every segment ran (STU-35, STU-37). [song] is null when nothing was
/// published; when the save failed, every segment is listed in [failed].
final class ExtractionFinished extends ExtractionEvent {
  const ExtractionFinished({
    required this.song,
    required this.created,
    required this.failed,
  });

  final Song? song;
  final List<StudioSegment> created;
  final List<StudioSegment> failed;
}

/// Free space kept on top of the plan's estimate.
const _spaceMarginBytes = 50 * 1024 * 1024;

/// Cuts the draft's segments into `<temp>/studio/<runId>/`, checks each
/// output and publishes the valid ones in one save (STU-31..40). The run
/// folder is deleted in every outcome.
class StudioExtractor {
  StudioExtractor({
    required AudioToolkit toolkit,
    required StudioDraftRepository drafts,
    required SongTracksSaver saver,
    required FreeSpaceReader freeSpace,
    required CustomNaipeRepository customNaipes,
    required Future<Directory> Function() resolveStudioRoot,
    required Future<Directory> Function() resolveTemp,
    TrackFileInspector inspector = const TrackFileInspector(),
    String Function() newId = uuidV4,
  })  : _toolkit = toolkit,
        _drafts = drafts,
        _saver = saver,
        _freeSpace = freeSpace,
        _customNaipes = customNaipes,
        _resolveStudioRoot = resolveStudioRoot,
        _resolveTemp = resolveTemp,
        _inspector = inspector,
        _newId = newId;

  final AudioToolkit _toolkit;
  final StudioDraftRepository _drafts;
  final SongTracksSaver _saver;
  final FreeSpaceReader _freeSpace;
  final CustomNaipeRepository _customNaipes;
  final Future<Directory> Function() _resolveStudioRoot;
  final Future<Directory> Function() _resolveTemp;
  final TrackFileInspector _inspector;
  final String Function() _newId;

  ExtractionJob? _job;
  bool _cancelled = false;

  /// Stops the run before it publishes anything (STU-36).
  void cancel() {
    _cancelled = true;
    _job?.cancel();
  }

  /// [song] as it is now, so a track added since the draft began counts
  /// (STU-61).
  Stream<ExtractionEvent> run(Song song, StudioDraft draft) async* {
    _cancelled = false;
    _known = null;
    final plan = ExtractionPlan.build(song, draft.segments);
    final free = await _freeSpace.freeBytes();
    if (free != null && free < plan.estimatedBytes + _spaceMarginBytes) {
      yield ExtractionRefused(StudioFailure(code: 'studio.no_space'));
      return;
    }
    final source = StudioSourceImporter.sourcePath(
        await _resolveStudioRoot(), song.id, draft.source.format);
    final runDir =
        Directory(p.join((await _resolveTemp()).path, 'studio', _newId()));
    try {
      await runDir.create(recursive: true);
      final valid = <StudioSegment, InspectedTrackFile>{};
      final failed = <StudioSegment>[];
      for (final segment in plan.segments) {
        if (_cancelled) break;
        final output = p.join(runDir.path, '${segment.id}.m4a');
        yield* _cut(source, segment, output);
        if (_cancelled) break;
        final file = await _check(segment, output);
        file == null ? failed.add(segment) : valid[segment] = file;
      }
      if (_cancelled) {
        yield const ExtractionCancelled();
        return;
      }
      yield await _publish(song, draft, valid, failed);
    } finally {
      _job = null;
      try {
        if (await runDir.exists()) await runDir.delete(recursive: true);
      } on FileSystemException {
        // Emptied by bootstrapStudio() on the next start (STU-60).
      }
    }
  }

  Stream<ExtractionEvent> _cut(
    String source,
    StudioSegment s,
    String output,
  ) async* {
    final length = s.endMs - s.startMs;
    final job = _job = _toolkit.extract(
        source: source, startMs: s.startMs, endMs: s.endMs, output: output);
    yield ExtractionProgress(s.id, 0);
    await for (final ms in job.progress) {
      yield ExtractionProgress(s.id, (ms * 100 ~/ length).clamp(0, 100));
    }
  }

  /// The output when the cut succeeded, it is an audio within the track
  /// limits, and its duration is within ±50 ms of the segment (STU-33).
  Future<InspectedTrackFile?> _check(StudioSegment s, String output) async {
    final done = await _job!.done;
    if (done.isFailure) return null;
    final name = await _fileName(s.target);
    if (name == null) return null;
    final inspected =
        (await _inspector.inspect(PickedTrackFile(path: output, name: name)))
            .when<InspectedTrackFile?>(success: (f) => f, failure: (_) => null);
    if (inspected == null) return null;
    final ms = (await _toolkit.probeDurationMs(output))
        .when<int?>(success: (ms) => ms, failure: (_) => null);
    if (ms == null) return null;
    final drift = (ms - (s.endMs - s.startMs)).abs();
    return drift <= StudioLimits.toleranceMs ? inspected : null;
  }

  Future<ExtractionFinished> _publish(
    Song song,
    StudioDraft draft,
    Map<StudioSegment, InspectedTrackFile> valid,
    List<StudioSegment> failed,
  ) async {
    final saved = valid.isEmpty
        ? null
        : (await _saver.save(await _request(song, valid)))
            .when<Song?>(success: (s) => s, failure: (_) => null);
    // A failed save keeps every segment as it was; no valid output still
    // marks the failed ones.
    if (saved == null && valid.isNotEmpty) {
      return ExtractionFinished(
          song: null,
          created: const [],
          failed: [...valid.keys, ...failed]
            ..sort((a, b) => a.order.compareTo(b.order)));
    }
    final status = {
      for (final s in valid.keys) s.id: SegmentStatus.extracted,
      for (final s in failed) s.id: SegmentStatus.failed,
    };
    await _drafts.saveSegments(song.id, [
      for (final s in draft.segments)
        StudioSegment(
          id: s.id,
          startMs: s.startMs,
          endMs: s.endMs,
          target: s.target,
          status: status[s.id] ?? s.status,
          order: s.order,
        ),
    ]);
    return ExtractionFinished(
        song: saved, created: valid.keys.toList(), failed: failed);
  }

  /// The song's tracks with each published target's track swapped in place
  /// (delay 0), then the targets it did not have yet.
  Future<SongSaveRequest> _request(
    Song song,
    Map<StudioSegment, InspectedTrackFile> valid,
  ) async {
    final pending = Map.of(valid);
    final choices = <TrackChoice>[];
    for (final track in [
      ...song.tracks,
      if (song.playbackTrack case final pb?) pb
    ]) {
      final hit = pending.keys.where((s) => s.target!.matchesTrack(track));
      if (hit.isEmpty) {
        choices.add(TrackChoice.kept(track));
      } else {
        final s = hit.first;
        choices.add(await _newChoice(s.target!, pending.remove(s)!));
      }
    }
    for (final MapEntry(key: s, value: file) in pending.entries) {
      choices.add(await _newChoice(s.target!, file));
    }
    return SongSaveRequest(
      songId: song.id,
      name: song.name,
      author: song.author,
      base: song,
      tracks: choices,
    );
  }

  Future<TrackChoice> _newChoice(
    SegmentTarget target,
    InspectedTrackFile file,
  ) async =>
      switch (target.kind) {
        SegmentTargetKind.naipe => TrackChoice.newFile(
            naipe: target.naipe!, division: target.division, file: file),
        SegmentTargetKind.playback => TrackChoice.newFile(
            naipe: Naipe.custom, isPlayback: true, file: file),
        SegmentTargetKind.custom => TrackChoice.newFile(
            naipe: Naipe.custom,
            customNaipe: await _customNaipe(target.customNaipeId!),
            file: file,
          ),
      };

  List<CustomNaipe>? _known;

  Future<CustomNaipe?> _customNaipe(String id) async {
    _known ??= (await _customNaipes.getAll())
        .when(success: (all) => all, failure: (_) => const <CustomNaipe>[]);
    return _known!.where((n) => n.id == id).firstOrNull;
  }

  /// "<destino>.m4a", never the source's name (STU-34); null when a custom
  /// naipe is no longer on the device.
  Future<String?> _fileName(SegmentTarget? target) async {
    if (target == null) return null;
    final name = switch (target.kind) {
      SegmentTargetKind.playback => 'Playback',
      SegmentTargetKind.custom =>
        (await _customNaipe(target.customNaipeId!))?.name,
      SegmentTargetKind.naipe => [
          _naipeNames[target.naipe],
          if (target.division case final d?) '$d',
        ].join(' '),
    };
    return name == null ? null : '$name.m4a';
  }

  static const _naipeNames = {
    Naipe.soprano: 'Soprano',
    Naipe.mezzoSoprano: 'Mezzo-soprano',
    Naipe.contralto: 'Contralto',
    Naipe.tenor: 'Tenor',
    Naipe.baritone: 'Barítono',
    Naipe.bass: 'Baixo',
  };
}
