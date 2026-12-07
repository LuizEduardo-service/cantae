import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';

/// Space the app uses on this device, by category (PRF-46).
class StorageUsage {
  final int tracksBytes;

  /// The database file with its -wal and -shm files: lyrics and history.
  final int databaseBytes;
  final int photoBytes;
  final int tempBytes;

  const StorageUsage({
    required this.tracksBytes,
    required this.databaseBytes,
    required this.photoBytes,
    required this.tempBytes,
  });

  int get total => tracksBytes + databaseBytes + photoBytes + tempBytes;
}

/// Measures [StorageUsage] off the UI thread (PRF-49). Fails with
/// `storage.usage-failed` (PRF-48).
abstract class StorageUsageReader {
  Future<Result<StorageUsage, StorageFailure>> read();
}
