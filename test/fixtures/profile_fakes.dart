import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/profile/local_data_eraser.dart';
import 'package:cantae/domain/profile/profile_photo_files.dart';
import 'package:cantae/domain/profile/storage_usage.dart';

/// The photo port without a picker or files. [resolve] returns a path that
/// does not exist, so the avatar never decodes a real image in a test.
class FakeProfilePhotoFiles implements ProfilePhotoFiles {
  /// What the next [pick] returns: a photo, null (cancelled) or a failure.
  Result<PickedPhoto?, StorageFailure> nextPick = const Result.success(
      PickedPhoto(path: '/picked/ana.png', name: 'ana.png'));

  /// When set, [store] fails with it.
  StorageFailure? storeFailure;

  final stored = <String>[];
  final deleted = <String>[];

  /// Stored files that went missing from the folder (PRF-50).
  final missing = <String>{};

  @override
  Future<Result<PickedPhoto?, StorageFailure>> pick() async => nextPick;

  @override
  Future<Result<String, StorageFailure>> store(PickedPhoto photo) async {
    final f = storeFailure;
    if (f != null) return Result.failure(f);
    final name = 'photo-${stored.length + 1}.png';
    stored.add(name);
    return Result.success(name);
  }

  @override
  Future<void> delete(String fileName) async => deleted.add(fileName);

  @override
  Future<String?> resolve(String fileName) async =>
      missing.contains(fileName) ? null : pathOf(fileName);

  static String pathOf(String fileName) => '/missing/profile/$fileName';
}

/// Space used, answered when [answer] or [fail] is called; until then the
/// screen is still measuring.
class FakeStorageUsageReader implements StorageUsageReader {
  final _pending = <Completer<Result<StorageUsage, StorageFailure>>>[];
  var reads = 0;

  @override
  Future<Result<StorageUsage, StorageFailure>> read() {
    reads++;
    final c = Completer<Result<StorageUsage, StorageFailure>>();
    _pending.add(c);
    return c.future;
  }

  void answer(StorageUsage usage) {
    for (final c in _pending) {
      c.complete(Result.success(usage));
    }
    _pending.clear();
  }

  void fail() {
    for (final c in _pending) {
      c.complete(Result.failure(StorageFailure(code: 'storage.usage-failed')));
    }
    _pending.clear();
  }
}

/// The eraser, held by [gate] while it runs and failing with [failure].
class FakeLocalDataEraser implements LocalDataEraser {
  Completer<void>? gate;
  StorageFailure? failure;
  var calls = 0;

  @override
  Future<Result<Unit, StorageFailure>> eraseAll() async {
    calls++;
    await gate?.future;
    final f = failure;
    return f == null ? const Result.success(Unit()) : Result.failure(f);
  }
}
