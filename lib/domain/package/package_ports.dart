import 'dart:typed_data';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

/// A refused or failed `.cantae` operation. [code] is one of:
/// `package.corrupt` (PKG-12), `package.newer-version` (PKG-13),
/// `package.no-tracks` (PKG-03), `package.build-failed` (PKG-04),
/// `package.share-failed`, `package.pick-failed` (PKG-39),
/// `package.save-failed` (PKG-40).
class PackageFailure extends Failure {
  PackageFailure({required super.code});
}

/// A pack whose content was fully checked and extracted to staging.
class OpenedPackage {
  final RoomSongManifest manifest;

  /// The extracted file of each ZIP entry (`tracks/<sha256>.<ext>`).
  final Map<String, String> stagedPathByEntry;

  const OpenedPackage({
    required this.manifest,
    required this.stagedPathByEntry,
  });
}

/// How the system share sheet ended (PKG-08).
enum ShareOutcome { shared, dismissed }

/// A `.cantae` file the person chose in the system picker.
class PickedPackage {
  final String path;

  /// Display name as picked ("Ave Verum.cantae").
  final String name;

  const PickedPackage({required this.path, required this.name});
}

/// Writes and reads the `.cantae` ZIP. Implemented in `infrastructure/`,
/// off the calling isolate (PKG-07, PKG-18).
abstract class SongPackageArchive {
  /// Writes `manifest.json` then each entry of [sourceByEntry] (entry name →
  /// file on disk) to [outPath]. Fails with `package.build-failed`.
  Future<Result<Unit, PackageFailure>> write(
    String outPath,
    Uint8List manifestJson,
    Map<String, String> sourceByEntry,
  );

  /// Validates [packagePath] whole and extracts its tracks into
  /// [stagingDir]. Fails with `package.corrupt` or `package.newer-version`,
  /// leaving no staging behind (PKG-12, PKG-13, PKG-17).
  Future<Result<OpenedPackage, PackageFailure>> open(
    String packagePath,
    String stagingDir,
  );
}

/// Opens the system share sheet (PKG-01, PKG-31). Implemented in
/// `infrastructure/`, so the plugin never reaches the domain or tests.
abstract class FileSharer {
  /// Fails with `package.share-failed` when the sheet could not open.
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  });
}

/// Opens the system file chooser for a `.cantae` file (PKG-09).
abstract class SongPackagePicker {
  /// The chosen file, `null` when the person cancels (PKG-10), or
  /// `package.pick-failed` when the chooser could not open (PKG-39).
  Future<Result<PickedPackage?, PackageFailure>> pick();

  /// Deletes copies the system chooser made for this app. Never fails.
  Future<void> releaseTemporaryFiles();
}
