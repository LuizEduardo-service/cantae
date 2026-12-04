import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/profile/profile_photo_files.dart';
import 'package:cantae/domain/profile/profile_rules.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// [ProfilePhotoFiles] backed by `file_picker` (AD-013), keeping the photo
/// as `<docs>/profile/photo-<id>.<ext>`. A new name on every store keeps the
/// image cache from showing the previous photo.
class FilePickerProfilePhotoFiles implements ProfilePhotoFiles {
  FilePickerProfilePhotoFiles({
    required String Function() newId,
    Future<Directory> Function() documents = getApplicationDocumentsDirectory,
    Future<PickedPhoto?> Function() pickImage = _pickWithPlugin,
    Future<void> Function() releaseTemporaryFiles =
        FilePicker.clearTemporaryFiles,
  })  : _newId = newId,
        _documents = documents,
        _pickImage = pickImage,
        _releaseTemporaryFiles = releaseTemporaryFiles;

  final String Function() _newId;
  final Future<Directory> Function() _documents;
  final Future<PickedPhoto?> Function() _pickImage;
  final Future<void> Function() _releaseTemporaryFiles;

  static Future<PickedPhoto?> _pickWithPlugin() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return null;
    // Android and iOS hand back a local copy; without one there is nothing
    // to copy.
    final path = file.path;
    if (path == null) throw StateError('picked image has no local path');
    return PickedPhoto(path: path, name: file.name);
  }

  @override
  Future<Result<PickedPhoto?, StorageFailure>> pick() async {
    try {
      return Result.success(await _pickImage());
    } catch (_) {
      return Result.failure(StorageFailure(code: 'picker_failed'));
    }
  }

  @override
  Future<Result<String, StorageFailure>> store(PickedPhoto photo) async {
    try {
      final source = File(photo.path);
      final check = checkPhoto(
        fileName: photo.name,
        sizeBytes: await source.length(),
      );
      if (check.isFailure) {
        return Result.failure(StorageFailure(code: 'profile.photo-invalid'));
      }
      final dir = await _profileDir();
      await dir.create(recursive: true);
      final extension = p.extension(photo.name).toLowerCase();
      final name = 'photo-${_newId()}$extension';
      await source.copy(p.join(dir.path, name));
      return Result.success(name);
    } catch (_) {
      return Result.failure(
        StorageFailure(code: 'profile.photo-store-failed'),
      );
    } finally {
      await _release();
    }
  }

  @override
  Future<void> delete(String fileName) async {
    try {
      await File(p.join((await _profileDir()).path, fileName)).delete();
    } catch (_) {
      // Already gone, or the folder is unreadable: nothing left to show.
    }
  }

  @override
  Future<String?> resolve(String fileName) async {
    try {
      final path = p.join((await _profileDir()).path, fileName);
      return await File(path).exists() ? path : null;
    } catch (_) {
      return null;
    }
  }

  Future<Directory> _profileDir() async =>
      Directory(p.join((await _documents()).path, 'profile'));

  Future<void> _release() async {
    try {
      await _releaseTemporaryFiles();
    } catch (_) {
      // Leftover cache copies are harmless; the OS may clear them too.
    }
  }
}
