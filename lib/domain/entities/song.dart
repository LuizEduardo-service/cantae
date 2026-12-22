import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';

class Song {
  final String id;
  final String name;
  final String author;
  final String version;
  final List<SongTrack> tracks;
  final List<LyricLine> lyrics;
  final MetronomeConfig? metronomeConfig;
  final SongTrack? playbackTrack;
  final SongOrigin origin;
  final DateTime? lastRehearsedAt;

  const Song({
    required this.id,
    required this.name,
    required this.author,
    this.version = '',
    this.tracks = const [],
    this.lyrics = const [],
    this.metronomeConfig,
    this.playbackTrack,
    this.origin = SongOrigin.created,
    this.lastRehearsedAt,
  })  : assert(id.length > 0, 'Song.id must not be empty'),
        assert(name.length > 0, 'Song.name must not be empty');

  /// At least one naipe track; playback alone does not count (RF15).
  bool get isComplete => tracks.any((t) => !t.isPlayback);
}
