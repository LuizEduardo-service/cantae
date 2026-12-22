import 'package:drift/drift.dart';
import 'package:cantae/infrastructure/database/tables/custom_naipes_table.dart';
import 'package:cantae/infrastructure/database/tables/local_profile_table.dart';
import 'package:cantae/infrastructure/database/tables/songs_table.dart';
import 'package:cantae/infrastructure/database/tables/song_tracks_table.dart';
import 'package:cantae/infrastructure/database/tables/lyric_lines_table.dart';
import 'package:cantae/infrastructure/database/tables/rehearsal_logs_table.dart';
import 'package:cantae/infrastructure/database/tables/studio_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    SongsTable,
    SongTracksTable,
    LyricLinesTable,
    RehearsalLogsTable,
    CustomNaipesTable,
    LocalProfileTable,
    StudioSourcesTable,
    StudioSegmentsTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 9;

  // SPEC_DEVIATION: AD-009/design.md's original sketch named drift's
  // `stepByStep(from1To2: ...)` helper. That helper now only exists as
  // `VersionedSchema.stepByStepHelper`, generated from an exported schema
  // snapshot (`drift_dev schema generate`) that this project has never
  // adopted (see design.md's Risks & Concerns). `Migrator.addColumn` is the
  // same additive primitive the helper would have called internally, used
  // directly in a hand-written `onUpgrade` step — still additive-only, still
  // versioned by `from`, just without the codegen layer.
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(songsTable, songsTable.origin);
            await m.addColumn(songsTable, songsTable.lastRehearsedAt);
          }
          if (from < 3) {
            // SQLite has no ALTER COLUMN, and addColumn cannot drop NOT NULL
            // from onset_ms. alterTable rebuilds lyric_lines from the current
            // (nullable) schema and copies every existing row unchanged.
            await m.alterTable(TableMigration(lyricLinesTable));
          }
          if (from < 4) {
            // rehearsal-history: a new table (and its index) only.
            await m.createTable(rehearsalLogsTable);
            await m.createIndex(rehearsalLogsSongId);
          }
          if (from < 5) {
            // track-upload: custom naipes and the picked file's facts.
            await m.createTable(customNaipesTable);
            await m.addColumn(songTracksTable, songTracksTable.customNaipeId);
            await m.addColumn(songTracksTable, songTracksTable.fileName);
            await m.addColumn(songTracksTable, songTracksTable.fileSizeBytes);
          }
          if (from < 6) {
            // room-entry: device id and room name (AD-014).
            await m.createTable(localProfileTable);
          }
          if (from == 6) {
            // profile-privacy: the profile preferences (AD-021). A database
            // older than v6 got them from createTable above.
            await m.addColumn(localProfileTable, localProfileTable.photoFile);
            await m.addColumn(
                localProfileTable, localProfileTable.defaultNaipe);
            await m.addColumn(
                localProfileTable, localProfileTable.showNameInRooms);
            await m.addColumn(localProfileTable, localProfileTable.themeChoice);
          }
          if (from < 8) {
            // studio: the draft of each song (STU-47).
            await m.createTable(studioSourcesTable);
            await m.createTable(studioSegmentsTable);
          }
          if (from < 9) {
            // naipe-divisions: Soprano 1 / Soprano 2 (DIV-21).
            await m.addColumn(songTracksTable, songTracksTable.division);
            // Created above with the column when coming from before v8.
            if (from >= 8) {
              await m.addColumn(
                  studioSegmentsTable, studioSegmentsTable.targetDivision);
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
        },
      );
}
