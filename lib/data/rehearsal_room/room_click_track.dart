import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';

/// The room click (AD-019): loaded with the song on every device at volume
/// 0, so turning the room metronome on or off only changes its volume.
abstract final class RoomClickTrack {
  /// Builds the click from [song]'s tempo for the loaded length and adds it
  /// as [metronomeTrackId], exempt from solo, at volume 0. `false` when the
  /// song has no tempo or the click cannot be prepared (CTL-19); the voices
  /// stay loaded either way.
  static Future<bool> load(
    AudioPlaybackEngine engine,
    ClickTrackBuilder builder,
    Song song,
  ) async {
    final config = song.metronomeConfig;
    if (config == null) return false;
    final built = await builder.build(
      songId: song.id,
      config: config,
      durationMs: engine.durationMs ?? 0,
    );
    final path = built.when(success: (path) => path, failure: (_) => null);
    if (path == null) return false;
    try {
      await engine.addTrack(
        SongTrack(id: metronomeTrackId, filePath: path, naipe: Naipe.custom),
        exemptFromSolo: true,
      );
      await engine.setTrackVolume(metronomeTrackId, 0);
      return true;
    } catch (_) {
      // An unreadable click file is an engine exception: the room plays the
      // voices without the click.
      return false;
    }
  }
}
