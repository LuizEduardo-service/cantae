import 'package:drift/drift.dart';

/// This device's identity and the name it shows in rooms (AD-014). Always
/// a single row with [id] 1.
class LocalProfileTable extends Table {
  @override
  String get tableName => 'local_profile';

  IntColumn get id => integer()();
  TextColumn get deviceId => text()();
  TextColumn get displayName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  // Schema v7 (AD-021): the profile preferences.
  TextColumn get photoFile => text().nullable()();
  TextColumn get defaultNaipe => text().nullable()();
  BoolColumn get showNameInRooms =>
      boolean().withDefault(const Constant(true))();
  TextColumn get themeChoice => text().withDefault(const Constant('system'))();

  @override
  Set<Column> get primaryKey => {id};
}
