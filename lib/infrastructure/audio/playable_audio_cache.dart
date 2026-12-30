import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:cantae/infrastructure/audio/ffmpeg_audio_toolkit.dart';

/// WAV copies of M4A and AAC tracks, in `<temp>/playback/` (AD-027).
///
/// After a jump the mixer decodes M4A from disk again, each track on its
/// own thread, and on the Redmi Note 11 a track could come back 46-93 ms
/// late. WAV needs no decoding. MP3 and WAV files play as they are.
class PlayableAudioCache {
  PlayableAudioCache({
    Future<Directory> Function() temporary = getTemporaryDirectory,
    Future<bool> Function(String source, String output) decode = decodeToWav,
    this.maxBytes = 1024 * 1024 * 1024,
  })  : _temporary = temporary,
        _decode = decode;

  final Future<Directory> Function() _temporary;
  final Future<bool> Function(String source, String output) _decode;

  /// About 100 minutes of stereo audio. The least recently used copies go
  /// first; the ones just asked for always stay.
  final int maxBytes;

  final Map<String, Future<String>> _running = {};

  static const _decoded = {'.m4a', '.aac'};

  /// What to play for each of [sources], in the same order. A track that
  /// cannot be copied (full disk, damaged file) is answered with itself.
  Future<List<String>> pathsFor(List<String> sources) async {
    final paths = await Future.wait(sources.map(_pathFor));
    if (sources.any(_needsCopy)) await _trim(keep: paths.toSet());
    return paths;
  }

  static bool _needsCopy(String path) =>
      _decoded.contains(p.extension(path).toLowerCase());

  Future<String> _pathFor(String source) {
    if (!_needsCopy(source)) return Future.value(source);
    return _running[source] ??= _copy(source).whenComplete(() {
      // Not `=>`: the removed value is this very future, and whenComplete
      // would wait for it forever.
      _running.remove(source);
    });
  }

  Future<String> _copy(String source) async {
    try {
      final folder = await _folder();
      final stat = await File(source).stat();
      // Size and date tell apart a file replaced under the same name.
      final copy = File(p.join(
        folder.path,
        '${p.basenameWithoutExtension(source)}-${stat.size}-'
        '${stat.modified.millisecondsSinceEpoch}.wav',
      ));
      if (await copy.exists()) {
        await copy.setLastModified(DateTime.now());
        return copy.path;
      }
      await folder.create(recursive: true);
      // Renamed only when whole: a copy cut short is never played.
      final part = File('${copy.path}.part');
      if (await _decode(source, part.path)) {
        await part.rename(copy.path);
        return copy.path;
      }
      if (await part.exists()) await part.delete();
    } catch (_) {
      // Falls through to the original file.
    }
    return source;
  }

  Future<Directory> _folder() async =>
      Directory(p.join((await _temporary()).path, 'playback'));

  Future<void> _trim({required Set<String> keep}) async {
    try {
      final files = [
        await for (final entity in (await _folder()).list())
          if (entity is File) (file: entity, stat: await entity.stat()),
      ]..sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
      var total = files.fold(0, (sum, f) => sum + f.stat.size);
      for (final (:file, :stat) in files) {
        if (total <= maxBytes) return;
        if (keep.contains(file.path)) continue;
        await file.delete();
        total -= stat.size;
      }
    } catch (_) {
      // Tried again on the next load; the OS also clears this folder.
    }
  }
}
