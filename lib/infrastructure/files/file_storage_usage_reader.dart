import 'dart:io';
import 'dart:isolate';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/profile/storage_usage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// [StorageUsageReader] over the app's folders: `<docs>/library/tracks`,
/// `<docs>/cantae.sqlite` (+ `-wal`, `-shm`), `<docs>/profile` and the temp
/// directory. The sizes are summed in [Isolate.run] (PRF-49).
class FileStorageUsageReader implements StorageUsageReader {
  FileStorageUsageReader({
    Future<Directory> Function() documents = getApplicationDocumentsDirectory,
    Future<Directory> Function() temporary = getTemporaryDirectory,
    Future<List<int>> Function(List<int> Function() work)? run,
  })  : _documents = documents,
        _temporary = temporary,
        _run = run ?? Isolate.run;

  final Future<Directory> Function() _documents;
  final Future<Directory> Function() _temporary;

  /// Runs the folder walk off the calling isolate (PRF-49).
  final Future<List<int>> Function(List<int> Function() work) _run;

  @override
  Future<Result<StorageUsage, StorageFailure>> read() async {
    try {
      final docs = (await _documents()).path;
      final temp = (await _temporary()).path;
      final sizes = await _run(() => _measure(docs, temp));
      return Result.success(StorageUsage(
        tracksBytes: sizes[0],
        databaseBytes: sizes[1],
        photoBytes: sizes[2],
        tempBytes: sizes[3],
      ));
    } catch (_) {
      return Result.failure(StorageFailure(code: 'storage.usage-failed'));
    }
  }
}

/// Tracks, database, photo and temp bytes, in that order.
List<int> _measure(String docs, String temp) {
  final db = p.join(docs, 'cantae.sqlite');
  return [
    _folderBytes(p.join(docs, 'library', 'tracks')),
    [db, '$db-wal', '$db-shm'].fold(0, (sum, path) => sum + _fileBytes(path)),
    _folderBytes(p.join(docs, 'profile')),
    _folderBytes(temp),
  ];
}

int _fileBytes(String path) {
  final file = File(path);
  return file.existsSync() ? file.lengthSync() : 0;
}

int _folderBytes(String path) {
  final dir = Directory(path);
  if (!dir.existsSync()) return 0;
  var total = 0;
  for (final entity in dir.listSync(recursive: true, followLinks: false)) {
    if (entity is File) total += entity.lengthSync();
  }
  return total;
}
