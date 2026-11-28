// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. No local copy: the received song must be saved (REH-04).
// 2. A local copy that was itself received: it must be replaced by the
//    master's version (REH-05).
// 3. A local copy created on this device: it must never be overwritten; the
//    room plays the master's version and the local one stays (REH-06).
// 4. A new SongOrigin value must not fall through silently: every value of
//    the enum gets a decision.

import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/rehearsal_room/received_song_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no local copy → save (REH-04)', () {
    expect(ReceivedSongRule.decide(null), equals(ReceivedSongAction.save));
  });

  test('a received local copy → replace (REH-05)', () {
    expect(
      ReceivedSongRule.decide(SongOrigin.received),
      equals(ReceivedSongAction.replace),
    );
  });

  test('a local copy created on this device → keepLocal (REH-06)', () {
    expect(
      ReceivedSongRule.decide(SongOrigin.created),
      equals(ReceivedSongAction.keepLocal),
    );
  });

  test('every SongOrigin value gets a decision', () {
    const expected = {
      SongOrigin.created: ReceivedSongAction.keepLocal,
      SongOrigin.received: ReceivedSongAction.replace,
    };
    expect(expected.keys.toSet(), equals(SongOrigin.values.toSet()));
    for (final origin in SongOrigin.values) {
      expect(ReceivedSongRule.decide(origin), equals(expected[origin]));
    }
  });
}
