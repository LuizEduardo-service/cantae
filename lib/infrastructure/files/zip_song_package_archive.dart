import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cantae/data/package/package_manifest_json.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// [SongPackageArchive] over `archive` (AD-022). Both directions stream
/// through files in [Isolate.run], so a pack is never held whole in memory
/// and the UI isolate never waits on it (PKG-07, PKG-18).
class ZipSongPackageArchive implements SongPackageArchive {
  const ZipSongPackageArchive();

  @override
  Future<Result<Unit, PackageFailure>> write(
    String outPath,
    Uint8List manifestJson,
    Map<String, String> sourceByEntry,
  ) async {
    try {
      await Isolate.run(() => _write(outPath, manifestJson, sourceByEntry));
      return const Result.success(Unit());
    } catch (_) {
      await _delete(File(outPath));
      return Result.failure(PackageFailure(code: 'package.build-failed'));
    }
  }

  @override
  Future<Result<OpenedPackage, PackageFailure>> open(
    String packagePath,
    String stagingDir,
  ) async {
    Result<OpenedPackage, PackageFailure> result;
    try {
      result = await Isolate.run(() => _open(packagePath, stagingDir));
    } catch (_) {
      result = Result.failure(PackageFailure(code: 'package.corrupt'));
    }
    // Nothing half-checked stays behind (PKG-17).
    if (result.isFailure) await _delete(Directory(stagingDir));
    return result;
  }
}

Future<void> _delete(FileSystemEntity entity) async {
  try {
    if (await entity.exists()) await entity.delete(recursive: true);
  } catch (_) {
    // Lives in the temp folder, which "Apagar tudo" also empties.
  }
}

/// Audio is already compressed, so every entry is stored (STORE).
void _write(String outPath, Uint8List manifestJson, Map<String, String> src) {
  final output = OutputFileStream(outPath);
  try {
    final encoder = ZipEncoder()..startEncode(output);
    encoder.add(
      ArchiveFile.bytes(SongPackage.manifestEntry, manifestJson)
        ..compression = CompressionType.none,
    );
    for (final MapEntry(key: entry, value: path) in src.entries) {
      encoder.add(
        ArchiveFile.stream(entry, InputFileStream(path))
          ..compression = CompressionType.none,
      );
    }
    encoder.endEncode();
  } finally {
    output.closeSync();
  }
}

/// Thrown by [_CappedOutput] past its cap.
final class _TooLarge implements Exception {
  const _TooLarge();
}

Future<Result<OpenedPackage, PackageFailure>> _open(
  String packagePath,
  String stagingDir,
) async {
  final input = InputFileStream(packagePath);
  try {
    // Reads the central directory only; entries stay on disk.
    final decoder = ZipDecoder();
    final zip = decoder.decodeStream(input, throwOnError: true);
    final manifestFile = zip.findFile(SongPackage.manifestEntry);
    if (manifestFile == null ||
        manifestFile.size > SongPackage.maxManifestBytes) {
      return _corrupt();
    }
    final json = OutputMemoryStream();
    manifestFile.writeContent(
      _CappedOutput(json, SongPackage.maxManifestBytes),
    );
    final decoded = PackageManifestJson.decode(json.getBytes());
    final accepted = decoded.when(
      success: (v) => SongPackage.accept(v.$1, v.$2),
      failure: (f) => Result<RoomSongManifest, PackageFailure>.failure(f),
    );
    RoomSongManifest? manifest;
    PackageFailure? refused;
    accepted.when(success: (m) => manifest = m, failure: (f) => refused = f);
    if (refused != null) return Result.failure(refused!);
    // Header names, not the archive's map: a duplicate name must be seen.
    final names = decoder.directory.fileHeaders.map((h) => h.filename);
    if (SongPackage.checkEntries(names, manifest!).isFailure) return _corrupt();

    final staged = <String, String>{};
    for (final track in manifest!.tracks) {
      final entry = SongPackage.trackEntry(track);
      if (staged.containsKey(entry)) continue;
      final path = p.join(stagingDir, p.basename(entry));
      if (!await _extract(zip.findFile(entry)!, track, path)) return _corrupt();
      staged[entry] = path;
    }
    return Result.success(
      OpenedPackage(manifest: manifest!, stagedPathByEntry: staged),
    );
  } on ArchiveException {
    return _corrupt();
  } on _TooLarge {
    return _corrupt();
  } on FileSystemException {
    return _corrupt();
  } finally {
    input.closeSync();
  }
}

/// Extracts [file] to [path] and checks its size, hash and content format
/// against [track] (PKG-12).
Future<bool> _extract(
    ArchiveFile file, ManifestTrack track, String path) async {
  if (file.size != track.sizeBytes) return false;
  Directory(p.dirname(path)).createSync(recursive: true);
  final out = OutputFileStream(path);
  try {
    // A ZIP may store more data than it declares: stop at the declared size.
    file.writeContent(_CappedOutput(out, track.sizeBytes));
  } finally {
    out.closeSync();
  }
  final staged = File(path);
  if (staged.lengthSync() != track.sizeBytes) return false;
  final hash = await sha256.bind(staged.openRead()).first;
  if (hash.toString() != track.sha256) return false;
  final raf = staged.openSync();
  try {
    final format = detectAudioFormat(raf.readSync(audioHeaderLength));
    return format?.extension == track.extension;
  } finally {
    raf.closeSync();
  }
}

Result<S, PackageFailure> _corrupt<S>() =>
    Result.failure(PackageFailure(code: 'package.corrupt'));

/// Passes writes on to [_out] and throws [_TooLarge] before more than
/// [_cap] bytes would reach it.
final class _CappedOutput extends OutputStream {
  _CappedOutput(this._out, this._cap) : super(byteOrder: _out.byteOrder);

  final OutputStream _out;
  final int _cap;
  int _written = 0;

  void _count(int n) {
    _written += n;
    if (_written > _cap) throw const _TooLarge();
  }

  @override
  int get length => _out.length;

  @override
  void flush() => _out.flush();

  @override
  void clear() => _out.clear();

  @override
  Uint8List subset(int start, [int? end]) => _out.subset(start, end);

  @override
  void writeByte(int value) {
    _count(1);
    _out.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _count(length ?? bytes.length);
    _out.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _count(stream.length);
    _out.writeStream(stream);
  }
}
