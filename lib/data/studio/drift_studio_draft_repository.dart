import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/studio_ports.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

/// The Studio draft in `studio_sources` / `studio_segments`, with its files
/// in `<studio root>/<songId>/` (`library/studio/` in the app).
class DriftStudioDraftRepository implements StudioDraftRepository {
  DriftStudioDraftRepository(
    this._db, {
    required Future<Directory> Function() resolveStudioRoot,
  }) : _resolveStudioRoot = resolveStudioRoot;

  final AppDatabase _db;
  final Future<Directory> Function() _resolveStudioRoot;

  @override
  Future<Result<StudioDraft?, StorageFailure>> load(String songId) =>
      _guard('studio_draft_read_failed', () async {
        final source = await (_db.select(_db.studioSourcesTable)
              ..where((s) => s.songId.equals(songId)))
            .getSingleOrNull();
        if (source == null) return null;
        final segments = await (_db.select(_db.studioSegmentsTable)
              ..where((s) => s.songId.equals(songId))
              ..orderBy([(s) => OrderingTerm.asc(s.position)]))
            .get();
        return StudioDraft(
          source: _toSource(source),
          segments: segments.map(_toSegment).toList(),
        );
      });

  @override
  Future<Result<Unit, StorageFailure>> saveSource(StudioSource source) =>
      _guard('studio_draft_write_failed', () async {
        await _db.into(_db.studioSourcesTable).insertOnConflictUpdate(
              StudioSourcesTableCompanion.insert(
                songId: source.songId,
                fileName: source.fileName,
                format: source.format.name,
                durationMs: source.durationMs,
                sizeBytes: source.sizeBytes,
                sha256: source.sha256,
                hasWaveform: source.hasWaveform,
              ),
            );
        return const Unit();
      });

  @override
  Future<Result<Unit, StorageFailure>> saveSegments(
    String songId,
    List<StudioSegment> segments,
  ) =>
      _guard('studio_draft_write_failed', () async {
        await _db.transaction(() async {
          await (_db.delete(_db.studioSegmentsTable)
                ..where((s) => s.songId.equals(songId)))
              .go();
          await _db.batch((b) => b.insertAll(_db.studioSegmentsTable, [
                for (final s in segments) _toRow(songId, s),
              ]));
        });
        return const Unit();
      });

  @override
  Future<Result<Unit, StorageFailure>> discard(String songId) =>
      _guard('studio_draft_delete_failed', () async {
        // Segments go with the source (ON DELETE CASCADE).
        await (_db.delete(_db.studioSourcesTable)
              ..where((s) => s.songId.equals(songId)))
            .go();
        final folder =
            Directory(p.join((await _resolveStudioRoot()).path, songId));
        if (await folder.exists()) await folder.delete(recursive: true);
        return const Unit();
      });

  @override
  Future<Result<bool, StorageFailure>> exists(String songId) =>
      _guard('studio_draft_read_failed', () async {
        final row = await (_db.select(_db.studioSourcesTable)
              ..where((s) => s.songId.equals(songId)))
            .getSingleOrNull();
        return row != null;
      });

  Future<Result<T, StorageFailure>> _guard<T>(
    String code,
    Future<T> Function() body,
  ) async {
    try {
      return Result.success(await body());
    } catch (_) {
      return Result.failure(StorageFailure(code: code));
    }
  }

  static StudioSource _toSource(StudioSourcesTableData row) => StudioSource(
        songId: row.songId,
        fileName: row.fileName,
        format: AudioFormat.values.byName(row.format),
        durationMs: row.durationMs,
        sizeBytes: row.sizeBytes,
        sha256: row.sha256,
        hasWaveform: row.hasWaveform,
      );

  static StudioSegment _toSegment(StudioSegmentsTableData row) => StudioSegment(
        id: row.id,
        startMs: row.startMs,
        endMs: row.endMs,
        target: _toTarget(row),
        status: SegmentStatus.values.byName(row.status),
        order: row.position,
      );

  static SegmentTarget? _toTarget(StudioSegmentsTableData row) =>
      switch (row.targetKind) {
        'naipe' => SegmentTarget.naipe(Naipe.values.byName(row.targetNaipe!),
            division: row.targetDivision),
        'custom' => SegmentTarget.custom(row.targetCustomNaipeId!),
        'playback' => const SegmentTarget.playback(),
        _ => null,
      };

  static StudioSegmentsTableCompanion _toRow(String songId, StudioSegment s) =>
      StudioSegmentsTableCompanion.insert(
        id: s.id,
        songId: songId,
        startMs: s.startMs,
        endMs: s.endMs,
        targetKind: Value(s.target?.kind.name),
        targetNaipe: Value(s.target?.naipe?.name),
        targetCustomNaipeId: Value(s.target?.customNaipeId),
        targetDivision: Value(s.target?.division),
        status: s.status.name,
        position: s.order,
      );
}
