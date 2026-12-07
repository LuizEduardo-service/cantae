import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';

/// An image the person chose in the system picker.
class PickedPhoto {
  final String path;

  /// Display name as picked ("ana.png").
  final String name;

  const PickedPhoto({required this.path, required this.name});
}

/// Chooses and keeps the profile photo inside the app (PRF-39..43, PRF-50).
/// Implemented in `infrastructure/`, so the plugin never reaches the domain
/// or tests (AD-013). The photo never leaves the device (PRF-26).
abstract class ProfilePhotoFiles {
  /// The chosen image, `null` when the person cancels (PRF-41), or
  /// `picker_failed` when the system chooser could not open.
  Future<Result<PickedPhoto?, StorageFailure>> pick();

  /// Copies [photo] into the profile folder under a new name and returns
  /// that file name. Fails with `profile.photo-invalid` (PRF-40) or
  /// `profile.photo-store-failed`.
  Future<Result<String, StorageFailure>> store(PickedPhoto photo);

  /// Deletes the stored file [fileName]. Never fails.
  Future<void> delete(String fileName);

  /// The full path of the stored file [fileName], or `null` when it is
  /// missing (PRF-50).
  Future<String?> resolve(String fileName);
}
