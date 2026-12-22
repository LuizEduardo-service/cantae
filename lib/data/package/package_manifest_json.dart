import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/package/song_package.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

/// The `manifest.json` of a `.cantae` file (PKG-05). Every field must have
/// its type; unknown keys are ignored.
abstract final class PackageManifestJson {
  static Uint8List encode(RoomSongManifest m) => utf8.encode(
        jsonEncode({
          'formatVersion': SongPackage.formatVersion,
          'song': {
            'id': m.songId,
            'name': m.name,
            'author': m.author,
            'version': m.version,
            'tempo': m.tempo == null
                ? null
                : {
                    'bpm': m.tempo!.bpm,
                    'beatsPerMeasure': m.tempo!.beatsPerMeasure,
                    'downbeatAccent': m.tempo!.downbeatAccent,
                  },
            'lyrics': [
              for (final l in m.lyrics)
                {
                  'text': l.text,
                  'onsetMs': l.onsetMs,
                  'naipe': l.naipe?.name,
                  'dynamics': l.dynamics,
                },
            ],
            'tracks': [
              for (final t in m.tracks)
                {
                  'id': t.trackId,
                  'naipe': t.naipe.name,
                  'customNaipeName': t.customNaipeName,
                  'division': t.division,
                  'startDelayMs': t.startDelayMs,
                  'isPlayback': t.isPlayback,
                  'sha256': t.sha256,
                  'sizeBytes': t.sizeBytes,
                  'extension': t.extension,
                },
            ],
          },
        }),
      );

  /// The format version and the manifest. The version is read before the
  /// body, so a newer file is `package.newer-version` whatever its shape
  /// (PKG-13); anything malformed is `package.corrupt` (PKG-12).
  // SPEC_DEVIATION: a version above the current one fails here with `newer-version` instead
  // of returning `(2, manifest)`.
  // Reason: a newer body may not parse, so there is no manifest to return.
  // Versions 1 and 2 are version 3 without the new naipes or divisions, so
  // one parser reads all three.
  static Result<(int, RoomSongManifest), PackageFailure> decode(
    Uint8List bytes,
  ) {
    try {
      final root = jsonDecode(utf8.decode(bytes));
      if (root is! Map<String, Object?>) return _corrupt();
      final version = root['formatVersion'];
      if (version is! int) return _corrupt();
      if (version > SongPackage.formatVersion) {
        return Result.failure(PackageFailure(code: 'package.newer-version'));
      }
      return Result.success((version, _song(root['song']! as Map)));
    } on FormatException {
      return _corrupt();
    } on TypeError {
      return _corrupt();
    } on ArgumentError {
      return _corrupt();
    }
  }

  static RoomSongManifest _song(Map json) {
    final tempo = json['tempo'] as Map?;
    return RoomSongManifest(
      songId: json['id'] as String,
      songRevision: 0,
      name: json['name'] as String,
      author: json['author'] as String,
      version: json['version'] as String,
      tempo: tempo == null
          ? null
          : ManifestTempo(
              bpm: tempo['bpm'] as int,
              beatsPerMeasure: tempo['beatsPerMeasure'] as int,
              downbeatAccent: tempo['downbeatAccent'] as bool,
            ),
      lyrics: [for (final l in json['lyrics'] as List) _lyric(l as Map)],
      tracks: [for (final t in json['tracks'] as List) _track(t as Map)],
    );
  }

  static LyricLine _lyric(Map json) {
    final text = json['text'] as String;
    final onsetMs = json['onsetMs'] as int?;
    // LyricLine asserts these; a crafted file must be refused, not crash.
    if (text.isEmpty || (onsetMs != null && onsetMs < 0)) {
      throw ArgumentError('invalid lyric line');
    }
    final naipe = json['naipe'] as String?;
    return LyricLine(
      text: text,
      onsetMs: onsetMs,
      naipe: naipe == null ? null : Naipe.values.byName(naipe),
      dynamics: json['dynamics'] as String?,
    );
  }

  static ManifestTrack _track(Map json) => ManifestTrack(
        trackId: json['id'] as String,
        naipe: Naipe.values.byName(json['naipe'] as String),
        customNaipeName: json['customNaipeName'] as String?,
        division: json['division'] as int?,
        startDelayMs: json['startDelayMs'] as int,
        isPlayback: json['isPlayback'] as bool,
        sha256: json['sha256'] as String,
        sizeBytes: json['sizeBytes'] as int,
        extension: json['extension'] as String,
      );

  static Result<S, PackageFailure> _corrupt<S>() =>
      Result.failure(PackageFailure(code: 'package.corrupt'));
}
