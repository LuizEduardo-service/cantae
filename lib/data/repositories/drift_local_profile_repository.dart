import 'package:cantae/data/ids/uuid_v4.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart';

/// The one-row `local_profile` table (AD-014).
class DriftLocalProfileRepository implements LocalProfileRepository {
  DriftLocalProfileRepository(
    this._db, {
    String Function() newId = uuidV4,
    DateTime Function() now = DateTime.now,
  })  : _newId = newId,
        _now = now;

  static const _rowId = 1;

  final AppDatabase _db;
  final String Function() _newId;
  final DateTime Function() _now;

  @override
  Future<Result<LocalProfile, StorageFailure>> load() async {
    try {
      return Result.success(_toProfile(await _row()));
    } catch (_) {
      return Result.failure(StorageFailure(code: 'local_profile_read_failed'));
    }
  }

  @override
  Future<Result<LocalProfile, StorageFailure>> saveDisplayName(String name) =>
      _write(LocalProfileTableCompanion(displayName: Value(name)));

  @override
  Future<Result<LocalProfile, StorageFailure>> saveProfile({
    required String displayName,
    Naipe? defaultNaipe,
    String? photoFile,
  }) =>
      _write(LocalProfileTableCompanion(
        displayName: Value(displayName),
        defaultNaipe: Value(defaultNaipe?.name),
        photoFile: Value(photoFile),
      ));

  @override
  Future<Result<LocalProfile, StorageFailure>> saveShowNameInRooms(
    bool show,
  ) =>
      _write(LocalProfileTableCompanion(showNameInRooms: Value(show)));

  @override
  Future<Result<LocalProfile, StorageFailure>> saveThemeChoice(
    ThemeChoice choice,
  ) =>
      _write(LocalProfileTableCompanion(themeChoice: Value(choice.name)));

  /// Writes only the columns present in [changes] and returns the profile.
  Future<Result<LocalProfile, StorageFailure>> _write(
    LocalProfileTableCompanion changes,
  ) async {
    try {
      await _row();
      await (_db.update(_db.localProfileTable)
            ..where((r) => r.id.equals(_rowId)))
          .write(changes);
      return Result.success(_toProfile(await _row()));
    } catch (_) {
      return Result.failure(StorageFailure(code: 'local_profile_save_failed'));
    }
  }

  /// The profile row, created with a new device id when missing.
  Future<LocalProfileTableData> _row() async {
    final query = _db.select(_db.localProfileTable)
      ..where((r) => r.id.equals(_rowId));
    final existing = await query.getSingleOrNull();
    if (existing != null) return existing;
    await _db.into(_db.localProfileTable).insert(
          LocalProfileTableCompanion.insert(
            id: const Value(_rowId),
            deviceId: _newId(),
            createdAt: _now(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return query.getSingle();
  }

  LocalProfile _toProfile(LocalProfileTableData row) => LocalProfile(
        deviceId: row.deviceId,
        displayName: row.displayName,
        photoFile: row.photoFile,
        defaultNaipe: _defaultNaipes[row.defaultNaipe],
        showNameInRooms: row.showNameInRooms,
        themeChoice: ThemeChoice.values.asNameMap()[row.themeChoice] ??
            ThemeChoice.system,
      );

  /// `custom` and unknown text read as no default naipe (design.md).
  static final _defaultNaipes = {
    for (final n in Naipe.values)
      if (n != Naipe.custom) n.name: n,
  };
}
