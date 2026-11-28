import 'package:cantae/domain/entities/song_origin.dart';

enum ReceivedSongAction {
  /// No local copy: save the received song.
  save,

  /// The local copy was received too: replace it with the master's version.
  replace,

  /// The local copy was created here: play the master's version, keep this.
  keepLocal,
}

/// What to do with the local copy of a song received in a room
/// (REH-04/05/06).
abstract final class ReceivedSongRule {
  static ReceivedSongAction decide(SongOrigin? existing) => switch (existing) {
        null => ReceivedSongAction.save,
        SongOrigin.received => ReceivedSongAction.replace,
        SongOrigin.created => ReceivedSongAction.keepLocal,
      };
}
