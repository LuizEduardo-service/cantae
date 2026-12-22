import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

/// The rules of a `.cantae` file: a ZIP holding `manifest.json` and one
/// `tracks/<sha256>.<ext>` per distinct hash, nothing else (PKG-05).
abstract final class SongPackage {
  /// 2: Mezzo-soprano and Barítono (AD-024). Every version from
  /// [oldestFormatVersion] up reads.
  static const formatVersion = 2;
  static const oldestFormatVersion = 1;
  static const manifestEntry = 'manifest.json';
  static const maxManifestBytes = 1024 * 1024;

  static String trackEntry(ManifestTrack t) =>
      'tracks/${t.sha256}.${t.extension}';

  static Set<String> expectedEntries(RoomSongManifest m) =>
      {manifestEntry, for (final t in m.tracks) trackEntry(t)};

  /// [names] must be exactly [expectedEntries], each once. Anything else
  /// (missing, extra, duplicate or traversal paths) is `package.corrupt`.
  static Result<Unit, PackageFailure> checkEntries(
    Iterable<String> names,
    RoomSongManifest m,
  ) {
    final list = names.toList();
    final set = list.toSet();
    final expected = expectedEntries(m);
    final exact = set.length == list.length &&
        set.length == expected.length &&
        set.containsAll(expected);
    return exact ? const Result.success(Unit()) : _corrupt();
  }

  /// Checks a decoded manifest: newer format first (PKG-13), then older,
  /// then the room's limits and at least one track (PKG-12).
  static Result<RoomSongManifest, PackageFailure> accept(
    int version,
    RoomSongManifest m,
  ) {
    if (version > formatVersion) {
      return Result.failure(PackageFailure(code: 'package.newer-version'));
    }
    if (version < oldestFormatVersion) return _corrupt();
    final valid = RoomSongManifest.validate(m).isSuccess;
    return valid && m.tracks.isNotEmpty ? Result.success(m) : _corrupt();
  }

  static final RegExp _invalidChar = RegExp(r'[/\\:*?"<>|\x00-\x1F\x7F]');

  /// `<songName>.cantae`, with characters invalid in a file name replaced by
  /// "-"; `musica.cantae` when nothing valid is left (PKG-01).
  static String fileName(String songName) {
    if (songName.replaceAll(_invalidChar, '').trim().isEmpty) {
      return 'musica.cantae';
    }
    return '${songName.replaceAll(_invalidChar, '-').trim()}.cantae';
  }

  static Result<S, PackageFailure> _corrupt<S>() =>
      Result.failure(PackageFailure(code: 'package.corrupt'));
}
