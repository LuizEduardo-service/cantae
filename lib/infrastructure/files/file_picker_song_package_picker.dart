import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:file_picker/file_picker.dart';

/// [SongPackagePicker] backed by `file_picker` (AD-013). Any file type:
/// Android does not know `.cantae`, so the content check decides.
class FilePickerSongPackagePicker implements SongPackagePicker {
  const FilePickerSongPackagePicker({
    Future<({String? path, String name})?> Function() pickFile =
        _pickWithPlugin,
    Future<void> Function() releaseTemporaryFiles =
        FilePicker.clearTemporaryFiles,
  })  : _pickFile = pickFile,
        _releaseTemporaryFiles = releaseTemporaryFiles;

  final Future<({String? path, String name})?> Function() _pickFile;
  final Future<void> Function() _releaseTemporaryFiles;

  static Future<({String? path, String name})?> _pickWithPlugin() async {
    // The default type is FileType.any.
    final file = await FilePicker.pickFile();
    return file == null ? null : (path: file.path, name: file.name);
  }

  @override
  Future<Result<PickedPackage?, PackageFailure>> pick() async {
    try {
      final file = await _pickFile();
      if (file == null) return const Result.success(null);
      // Android and iOS hand back a local copy; without one there is
      // nothing to open.
      final path = file.path;
      if (path == null) return _failed();
      return Result.success(PickedPackage(path: path, name: file.name));
    } catch (_) {
      return _failed();
    }
  }

  @override
  Future<void> releaseTemporaryFiles() async {
    try {
      await _releaseTemporaryFiles();
    } catch (_) {
      // Leftover cache copies are harmless; the OS may clear them too.
    }
  }

  static Result<PickedPackage?, PackageFailure> _failed() =>
      Result.failure(PackageFailure(code: 'package.pick-failed'));
}
