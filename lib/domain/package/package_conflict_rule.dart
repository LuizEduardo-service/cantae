import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/song_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';

/// How an incoming pack relates to the library (PKG-20, PKG-29).
enum PackageArrival { isNew, identical, conflict }

/// The person's answer on the conflict sheet (PKG-21..26).
enum PackageChoice { keepBoth, ignore, replace }

abstract final class PackageConflictRule {
  /// [existing] is the device's song with the pack's song id, or null.
  /// Identical means same name, author, version, tempo, lyrics and the same
  /// multiset of tracks; anything else is a conflict.
  static PackageArrival classify(Song? existing, RoomSongManifest incoming) {
    if (existing == null) return PackageArrival.isNew;
    final same = existing.name == incoming.name &&
        existing.author == incoming.author &&
        existing.version == incoming.version &&
        _sameTempo(ManifestTempo.fromSong(existing), incoming.tempo) &&
        _sameLyrics(existing.lyrics, incoming.lyrics) &&
        _sameTracks(existing, incoming.tracks);
    return same ? PackageArrival.identical : PackageArrival.conflict;
  }

  /// "Manter as duas" (PKG-25): new ids for the song and every track, so the
  /// copy never overwrites the original's rows.
  static Song asCopy(Song s, String Function() newId) {
    SongTrack retag(SongTrack t) => SongTrack(
          id: newId(),
          filePath: t.filePath,
          naipe: t.naipe,
          startDelayMs: t.startDelayMs,
          isPlayback: t.isPlayback,
          customNaipe: t.customNaipe,
          fileName: t.fileName,
          fileSizeBytes: t.fileSizeBytes,
          division: t.division,
        );
    return Song(
      id: newId(),
      name: '${s.name} (cópia)',
      author: s.author,
      version: s.version,
      tracks: [for (final t in s.tracks) retag(t)],
      lyrics: s.lyrics,
      metronomeConfig: s.metronomeConfig,
      playbackTrack: s.playbackTrack == null ? null : retag(s.playbackTrack!),
      origin: s.origin,
      lastRehearsedAt: s.lastRehearsedAt,
    );
  }

  static bool _sameTempo(ManifestTempo? a, ManifestTempo? b) =>
      a == null || b == null
          ? a == b
          : a.bpm == b.bpm &&
              a.beatsPerMeasure == b.beatsPerMeasure &&
              a.downbeatAccent == b.downbeatAccent;

  static bool _sameLyrics(List<LyricLine> a, List<LyricLine> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].text != b[i].text ||
          a[i].onsetMs != b[i].onsetMs ||
          a[i].naipe != b[i].naipe ||
          a[i].dynamics != b[i].dynamics) {
        return false;
      }
    }
    return true;
  }

  static final RegExp _hashName = RegExp(r'^([0-9a-f]{64})\.[^./\\]+$');

  static bool _sameTracks(Song existing, List<ManifestTrack> incoming) {
    final mine = <String>[];
    for (final t in [
      ...existing.tracks,
      if (existing.playbackTrack != null) existing.playbackTrack!,
    ]) {
      final name = t.filePath.split(RegExp(r'[/\\]')).last;
      final hash = _hashName.firstMatch(name)?.group(1);
      // Not content-addressed: its content is unknown, so it differs (PKG-29).
      if (hash == null) return false;
      mine.add(_key(
        t.naipe,
        t.customNaipe?.name,
        t.division,
        t.startDelayMs,
        t.isPlayback,
        hash,
      ));
    }
    final theirs = [
      for (final t in incoming)
        _key(t.naipe, t.customNaipeName, t.division, t.startDelayMs,
            t.isPlayback, t.sha256),
    ];
    mine.sort();
    theirs.sort();
    return mine.join('\n') == theirs.join('\n');
  }

  static String _key(
    Naipe naipe,
    String? customName,
    int? division,
    int delay,
    bool playback,
    String sha256,
  ) =>
      [
        naipe.name,
        customName == null ? '' : customNaipeNameKey(customName),
        division ?? '',
        delay,
        playback,
        sha256,
      ].join('|');
}
