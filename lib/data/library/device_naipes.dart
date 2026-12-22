import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/song_rules.dart';

/// A received custom naipe matches the device's naipe with the same name
/// key, so it is not stored twice (custom_naipes.name_key).
Song withDeviceNaipes(Song song, List<CustomNaipe> deviceNaipes) {
  final byKey = {for (final n in deviceNaipes) customNaipeNameKey(n.name): n};
  SongTrack map(SongTrack t) {
    final received = t.customNaipe;
    final local =
        received == null ? null : byKey[customNaipeNameKey(received.name)];
    if (local == null) return t;
    return SongTrack(
      id: t.id,
      filePath: t.filePath,
      naipe: t.naipe,
      startDelayMs: t.startDelayMs,
      isPlayback: t.isPlayback,
      customNaipe: local,
      fileName: t.fileName,
      fileSizeBytes: t.fileSizeBytes,
      division: t.division,
    );
  }

  final playback = song.playbackTrack;
  return Song(
    id: song.id,
    name: song.name,
    author: song.author,
    version: song.version,
    tracks: song.tracks.map(map).toList(),
    lyrics: song.lyrics,
    metronomeConfig: song.metronomeConfig,
    playbackTrack: playback == null ? null : map(playback),
    origin: song.origin,
    lastRehearsedAt: song.lastRehearsedAt,
  );
}
