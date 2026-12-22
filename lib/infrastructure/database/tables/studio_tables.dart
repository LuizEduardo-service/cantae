import 'package:drift/drift.dart';
import 'package:cantae/infrastructure/database/tables/songs_table.dart';

/// The source of a song's Studio draft; one draft per song (STU-47).
class StudioSourcesTable extends Table {
  @override
  String get tableName => 'studio_sources';

  TextColumn get songId =>
      text().references(SongsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get fileName => text()();
  TextColumn get format => text()();
  IntColumn get durationMs => integer()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256 => text()();
  BoolColumn get hasWaveform => boolean()();

  @override
  Set<Column> get primaryKey => {songId};
}

/// The segments of a draft, in [position] order.
class StudioSegmentsTable extends Table {
  @override
  String get tableName => 'studio_segments';

  TextColumn get id => text()();
  TextColumn get songId => text()
      .references(StudioSourcesTable, #songId, onDelete: KeyAction.cascade)();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();

  /// `naipe` | `custom` | `playback`; null while the segment has no target.
  TextColumn get targetKind => text().nullable()();
  TextColumn get targetNaipe => text().nullable()();
  TextColumn get targetCustomNaipeId => text().nullable()();

  /// 1 or 2 when the target is a division of [targetNaipe] (DIV-17).
  IntColumn get targetDivision => integer().nullable()();

  /// `draft` | `extracted` | `failed`.
  TextColumn get status => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
