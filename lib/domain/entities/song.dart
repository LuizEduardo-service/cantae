import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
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

  /// [tracks] in display order (DIV-11): the standard naipes in
  /// [standardNaipes] order, a division in its naipe's place (1 before 2),
  /// then every other track as stored.
  List<SongTrack> get naipeTracks {
    int rank(SongTrack t) {
      final i = standardNaipes.indexOf(t.naipe);
      return i < 0 ? standardNaipes.length * 3 : i * 3 + (t.division ?? 0);
    }

    final indexed = tracks.indexed.toList()
      ..sort((a, b) {
        final byRank = rank(a.$2).compareTo(rank(b.$2));
        return byRank != 0 ? byRank : a.$1.compareTo(b.$1);
      });
    return [for (final (_, track) in indexed) track];
  }
}
