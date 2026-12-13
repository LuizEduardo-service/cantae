// Failure modes (written before the code, CLAUDE.md rule 3):
// SegmentTarget.matchesTrack (STU-14, STU-29)
// 1. A standard naipe target matching the Playback track (or a custom track):
//    the replace sheet would list the wrong track.
// 2. A custom naipe target matched by name instead of by id: two naipes with
//    the same name, or a renamed naipe, would be confused.
// 3. The Playback target missing the Playback track: it would be added beside
//    the old one instead of replacing it.
// 4. A target matching a track of a different naipe.
// Equality (STU-15)
// 5. Two targets of the same kind and value not equal (or with different
//    hashes): duplicate destinations would not be detected.
// 6. Targets of different kinds or values equal: a false "Dois trechos" block.

import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const _tenor = SongTrack(id: 't', filePath: '/lib/t.m4a', naipe: Naipe.tenor);
const _soprano =
    SongTrack(id: 's', filePath: '/lib/s.m4a', naipe: Naipe.soprano);
const _solista = SongTrack(
  id: 'c',
  filePath: '/lib/c.m4a',
  naipe: Naipe.custom,
  customNaipe: CustomNaipe(id: 'solista-1', name: 'Solista'),
);
const _playback = SongTrack(
  id: 'p',
  filePath: '/lib/p.m4a',
  naipe: Naipe.soprano,
  isPlayback: true,
);

void main() {
  group('SegmentTarget.matchesTrack', () {
    test('a standard naipe matches its own track only', () {
      const target = SegmentTarget.naipe(Naipe.tenor);
      expect(target.matchesTrack(_tenor), isTrue);
      expect(target.matchesTrack(_soprano), isFalse);
      expect(target.matchesTrack(_solista), isFalse);
    });

    test('a standard naipe does not match the Playback track', () {
      expect(
        const SegmentTarget.naipe(Naipe.soprano).matchesTrack(_playback),
        isFalse,
      );
    });

    test('a custom naipe matches by id, not by name', () {
      expect(
        const SegmentTarget.custom('solista-1').matchesTrack(_solista),
        isTrue,
      );
      const sameNameOtherId = SongTrack(
        id: 'c2',
        filePath: '/lib/c2.m4a',
        naipe: Naipe.custom,
        customNaipe: CustomNaipe(id: 'solista-2', name: 'Solista'),
      );
      expect(
        const SegmentTarget.custom('solista-1').matchesTrack(sameNameOtherId),
        isFalse,
      );
      expect(
        const SegmentTarget.custom('Solista').matchesTrack(_solista),
        isFalse,
      );
    });

    test('Playback matches the Playback track only', () {
      const target = SegmentTarget.playback();
      expect(target.matchesTrack(_playback), isTrue);
      expect(target.matchesTrack(_soprano), isFalse);
      expect(target.matchesTrack(_solista), isFalse);
    });
  });

  group('SegmentTarget equality', () {
    test('same naipe targets are equal with equal hashes', () {
      const a = SegmentTarget.naipe(Naipe.bass);
      // Not const, so identity cannot make the check pass.
      final b = SegmentTarget.naipe(Naipe.values[3]);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const SegmentTarget.naipe(Naipe.tenor)));
    });

    test('same custom id targets are equal with equal hashes', () {
      const a = SegmentTarget.custom('solista-1');
      final b = SegmentTarget.custom(['solista', '1'].join('-'));
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const SegmentTarget.custom('solista-2')));
    });

    test('Playback targets are equal with equal hashes', () {
      // Not const, so identity cannot make the check pass.
      // ignore: prefer_const_constructors
      final a = SegmentTarget.playback();
      // ignore: prefer_const_constructors
      final b = SegmentTarget.playback();
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('targets of different kinds are not equal', () {
      expect(
        const SegmentTarget.naipe(Naipe.soprano),
        isNot(const SegmentTarget.playback()),
      );
      expect(
        const SegmentTarget.custom('soprano'),
        isNot(const SegmentTarget.naipe(Naipe.soprano)),
      );
    });
  });
}
