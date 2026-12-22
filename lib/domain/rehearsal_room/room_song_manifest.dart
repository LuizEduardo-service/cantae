import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/library/song_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/transfer/chunk_planner.dart';

/// One track as it travels in the song manifest (REH-01).
final class ManifestTrack {
  final String trackId;
  final Naipe naipe;

  /// The name of the custom naipe when [naipe] is [Naipe.custom].
  final String? customNaipeName;

  /// 1 or 2 for a division of a standard naipe; null for the whole naipe.
  final int? division;
  final int startDelayMs;
  final bool isPlayback;

  /// Lowercase hex, 64 characters.
  final String sha256;

  /// At most 100 MB.
  final int sizeBytes;

  /// mp3 | m4a | wav | aac.
  final String extension;

  const ManifestTrack({
    required this.trackId,
    required this.naipe,
    this.customNaipeName,
    this.division,
    required this.startDelayMs,
    required this.isPlayback,
    required this.sha256,
    required this.sizeBytes,
    required this.extension,
  });
}

/// The song tempo as it travels in the song manifest (CTL-13).
final class ManifestTempo {
  final int bpm;
  final int beatsPerMeasure;
  final bool downbeatAccent;

  const ManifestTempo({
    required this.bpm,
    required this.beatsPerMeasure,
    required this.downbeatAccent,
  });

  /// The tempo of [song]'s metronome; `null` when it has none.
  static ManifestTempo? fromSong(Song song) {
    final config = song.metronomeConfig;
    if (config == null) return null;
    return ManifestTempo(
      bpm: config.bpm,
      beatsPerMeasure: config.beatsPerMeasure,
      downbeatAccent: config.downbeatAccent,
    );
  }

  bool get _isValid =>
      bpm >= MetronomeConfig.minBpm &&
      bpm <= MetronomeConfig.maxBpm &&
      beatsPerMeasure >= MetronomeConfig.minBeatsPerMeasure &&
      beatsPerMeasure <= MetronomeConfig.maxBeatsPerMeasure;
}

/// The song data the master sends to each person (REH-01). Built from
/// network bytes, so it carries no asserts: [validate] is the gate.
final class RoomSongManifest {
  static const maxTracks = 32;

  final String songId;
  final int songRevision;
  final String name;
  final String author;
  final String version;
  final List<ManifestTrack> tracks;
  final List<LyricLine> lyrics;

  /// `null` when the song has no tempo.
  final ManifestTempo? tempo;

  const RoomSongManifest({
    required this.songId,
    required this.songRevision,
    required this.name,
    required this.author,
    required this.version,
    required this.tracks,
    required this.lyrics,
    this.tempo,
  });

  /// Returns [manifest] when every field is acceptable, otherwise
  /// `room.manifest-invalid`.
  static Result<RoomSongManifest, RoomFailure> validate(
    RoomSongManifest manifest,
  ) {
    final valid = manifest.songId.isNotEmpty &&
        manifest.name.trim().isNotEmpty &&
        manifest.tracks.length <= maxTracks &&
        manifest.tracks.map((t) => t.trackId).toSet().length ==
            manifest.tracks.length &&
        manifest.tracks.every(_trackIsValid) &&
        divisionRuleCode([
              for (final t in manifest.tracks)
                (
                  naipe: t.naipe,
                  division: t.division,
                  isPlayback: t.isPlayback
                ),
            ]) ==
            null &&
        (manifest.tempo?._isValid ?? true);
    return valid
        ? Result.success(manifest)
        : Result.failure(RoomFailure(code: 'room.manifest-invalid'));
  }

  static final RegExp _sha256 = RegExp(r'^[0-9a-f]{64}$');

  static final Set<String> _extensions = {
    for (final format in AudioFormat.values) format.extension,
  };

  static bool _trackIsValid(ManifestTrack track) {
    final customName = track.customNaipeName?.trim() ?? '';
    final naipeIsValid = track.naipe == Naipe.custom
        ? customName.isNotEmpty
        : track.customNaipeName == null;
    return track.trackId.isNotEmpty &&
        naipeIsValid &&
        track.startDelayMs >= 0 &&
        _sha256.hasMatch(track.sha256) &&
        track.sizeBytes > 0 &&
        !ChunkPlanner.exceedsMaxSize(track.sizeBytes) &&
        _extensions.contains(track.extension);
  }
}
