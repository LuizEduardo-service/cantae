import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';

/// Erases everything the app stored on this device (PRF-32, AD-021).
abstract class LocalDataEraser {
  /// Idempotent: a run after a failure finishes what was left (PRF-36).
  /// Fails with `erase.database-failed` or `erase.files-failed` (PRF-35).
  Future<Result<Unit, StorageFailure>> eraseAll();
}
