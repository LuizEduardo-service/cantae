import 'package:flutter_test/flutter_test.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';

SongTrack _track(Naipe naipe, {bool isPlayback = false}) => SongTrack(
      id: 'track-${naipe.name}${isPlayback ? '-pb' : ''}',
      filePath: '${naipe.name}.mp3',
      naipe: naipe,
      isPlayback: isPlayback,
    );

void main() {
  // NAI-06 (RF15, 2026-12-22): complete with at least one naipe track,
  // standard or custom; playback alone does not count.
  group('Song.isComplete', () {
    Song songWith(List<SongTrack> tracks) =>
        Song(id: 's1', name: 'Ave', author: 'A', tracks: tracks);

    test('one standard naipe track is complete', () {
      expect(songWith([_track(Naipe.tenor)]).isComplete, isTrue);
    });

    test('one new standard naipe track is complete', () {
      expect(songWith([_track(Naipe.baritone)]).isComplete, isTrue);
      expect(songWith([_track(Naipe.mezzoSoprano)]).isComplete, isTrue);
    });

    // DIV-12: division tracks are naipe tracks.
    test('only division tracks is complete', () {
      expect(
        songWith(const [
          SongTrack(
              id: 's2', filePath: '/s2', naipe: Naipe.soprano, division: 2),
        ]).isComplete,
        isTrue,
      );
    });

    test('one custom naipe track is complete', () {
      expect(songWith([_track(Naipe.custom)]).isComplete, isTrue);
    });

    test('playback tracks alone are not complete', () {
      expect(
        songWith([
          _track(Naipe.soprano, isPlayback: true),
          _track(Naipe.custom, isPlayback: true),
        ]).isComplete,
        isFalse,
      );
    });

    test('no tracks is not complete', () {
      expect(
          const Song(id: 's1', name: 'Empty', author: 'A').isComplete, isFalse);
    });

    test('a playback track next to a naipe track is complete', () {
      expect(
        songWith([
          _track(Naipe.custom, isPlayback: true),
          _track(Naipe.soprano),
        ]).isComplete,
        isTrue,
      );
    });
  });

  group('Song.origin / Song.lastRehearsedAt (LIB-12)', () {
    test('default to SongOrigin.created and null when not passed', () {
      const song = Song(id: 's1', name: 'Defaults', author: 'A');

      expect(song.origin, equals(SongOrigin.created));
      expect(song.lastRehearsedAt, isNull);
    });

    test(
        'round-trip an explicit origin and lastRehearsedAt through the constructor',
        () {
      final rehearsedAt = DateTime.utc(2026, 11, 1, 10, 30);
      final song = Song(
        id: 's1',
        name: 'Explicit',
        author: 'A',
        origin: SongOrigin.received,
        lastRehearsedAt: rehearsedAt,
      );

      expect(song.origin, equals(SongOrigin.received));
      expect(song.lastRehearsedAt, equals(rehearsedAt));
    });
  });
  // DIV-11: one display order for every list.
  test('naipeTracks: standard order, divisions 1 then 2, then the extras', () {
    const song = Song(
      id: 's',
      name: 'Ave',
      author: 'A',
      tracks: [
        SongTrack(
            id: 'sol',
            filePath: '/x',
            naipe: Naipe.custom,
            customNaipe: CustomNaipe(id: 'n', name: 'Solista')),
        SongTrack(id: 't', filePath: '/t', naipe: Naipe.tenor),
        SongTrack(id: 's2', filePath: '/s2', naipe: Naipe.soprano, division: 2),
        SongTrack(id: 'mz', filePath: '/mz', naipe: Naipe.mezzoSoprano),
        SongTrack(id: 's1', filePath: '/s1', naipe: Naipe.soprano, division: 1),
      ],
    );
    expect(song.naipeTracks.map((t) => t.id), ['s1', 's2', 'mz', 't', 'sol']);
  });
}
