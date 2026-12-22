// Failure modes (written before the code, CLAUDE.md rule 3):
// volumes
// 1. No naipe chosen: every track at 1.0, the whole choir even (REH-30).
// 2. Naipe chosen: its tracks at `mix`, every other track at `1 − mix`
//    (REH-31, AudioMixCalculator).
// 3. The playback track is choir, even when it carries the chosen naipe.
// 4. Silenced: every track at 0, whatever the naipe and mix (REH-36).
// 5. A mix outside 0..1 is limited, never a gain above 1 or below 0.
// 6. A custom naipe is matched by its name key (trimmed, lowercased), not by
//    the device-local id.
// options (REH-29, REH-35)
// 7. Standard naipes in the order Soprano, Contralto, Tenor, Baixo, then the
//    custom ones by name; each naipe once even with several tracks.
// 8. A naipe with no track in the song is not an option; the playback track
//    adds no option.
// label (REH-32)
// 9. Exactly 0.4 and exactly 0.6 are "even"; above 0.6 "more you"; below 0.4
//    "more choir".

import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:flutter_test/flutter_test.dart';

const _solista = CustomNaipe(id: 'n-1', name: 'Solista');

const _tracks = [
  SongTrack(id: 's', filePath: '/s.mp3', naipe: Naipe.soprano),
  SongTrack(id: 'c', filePath: '/c.mp3', naipe: Naipe.contralto),
  SongTrack(id: 'c2', filePath: '/c2.mp3', naipe: Naipe.contralto),
  SongTrack(
    id: 'solo',
    filePath: '/solo.mp3',
    naipe: Naipe.custom,
    customNaipe: _solista,
  ),
  SongTrack(
    id: 'pb',
    filePath: '/pb.mp3',
    naipe: Naipe.contralto,
    isPlayback: true,
  ),
];

void _expectGains(Map<String, double> actual, Map<String, double> expected) {
  expect(actual.keys.toSet(), equals(expected.keys.toSet()));
  for (final entry in expected.entries) {
    expect(actual[entry.key], closeTo(entry.value, 1e-9), reason: entry.key);
  }
}

void main() {
  group('RoomMixPlan.volumes', () {
    test('no naipe chosen plays every track at 1.0 (REH-30)', () {
      _expectGains(
        RoomMixPlan.volumes(_tracks, mix: 0.8, silenced: false),
        {'s': 1, 'c': 1, 'c2': 1, 'solo': 1, 'pb': 1},
      );
    });

    test('the chosen naipe gets mix, the rest and playback 1 − mix (REH-31)',
        () {
      _expectGains(
        RoomMixPlan.volumes(
          _tracks,
          chosen: const NaipeKey(Naipe.contralto),
          mix: 0.7,
          silenced: false,
        ),
        {'s': 0.3, 'c': 0.7, 'c2': 0.7, 'solo': 0.3, 'pb': 0.3},
      );
    });

    test('a custom naipe is matched by its name key', () {
      _expectGains(
        RoomMixPlan.volumes(
          _tracks,
          chosen: const NaipeKey(Naipe.custom, customName: ' solista '),
          mix: 0.9,
          silenced: false,
        ),
        {'s': 0.1, 'c': 0.1, 'c2': 0.1, 'solo': 0.9, 'pb': 0.1},
      );
    });

    test('a new standard naipe gets mix like the others (NAI-21)', () {
      _expectGains(
        RoomMixPlan.volumes(
          const [
            SongTrack(id: 'br', filePath: '/br.mp3', naipe: Naipe.baritone),
            SongTrack(id: 'b', filePath: '/b.mp3', naipe: Naipe.bass),
          ],
          chosen: const NaipeKey(Naipe.baritone),
          mix: 0.7,
          silenced: false,
        ),
        {'br': 0.7, 'b': 0.3},
      );
    });

    test('silenced sets every track to 0 (REH-36)', () {
      _expectGains(
        RoomMixPlan.volumes(
          _tracks,
          chosen: const NaipeKey(Naipe.soprano),
          mix: 0.5,
          silenced: true,
        ),
        {'s': 0, 'c': 0, 'c2': 0, 'solo': 0, 'pb': 0},
      );
    });

    test('silenced with no naipe also sets every track to 0', () {
      _expectGains(
        RoomMixPlan.volumes(_tracks, mix: 0.5, silenced: true),
        {'s': 0, 'c': 0, 'c2': 0, 'solo': 0, 'pb': 0},
      );
    });

    test('a mix above 1 is limited to 1', () {
      _expectGains(
        RoomMixPlan.volumes(
          _tracks,
          chosen: const NaipeKey(Naipe.soprano),
          mix: 1.4,
          silenced: false,
        ),
        {'s': 1, 'c': 0, 'c2': 0, 'solo': 0, 'pb': 0},
      );
    });

    test('a mix below 0 is limited to 0', () {
      _expectGains(
        RoomMixPlan.volumes(
          _tracks,
          chosen: const NaipeKey(Naipe.soprano),
          mix: -0.3,
          silenced: false,
        ),
        {'s': 0, 'c': 1, 'c2': 1, 'solo': 1, 'pb': 1},
      );
    });
  });

  // DIV-14: a division is its own voice; the other division is choir.
  group('RoomMixPlan with divisions', () {
    const divided = [
      SongTrack(
          id: 's1', filePath: '/s1.mp3', naipe: Naipe.soprano, division: 1),
      SongTrack(
          id: 's2', filePath: '/s2.mp3', naipe: Naipe.soprano, division: 2),
      SongTrack(id: 't', filePath: '/t.mp3', naipe: Naipe.tenor),
    ];

    test('choosing Soprano 2 makes only S2 the own voice', () {
      _expectGains(
        RoomMixPlan.volumes(
          divided,
          chosen: const NaipeKey(Naipe.soprano, division: 2),
          mix: 0.7,
          silenced: false,
        ),
        {'s1': 0.3, 's2': 0.7, 't': 0.3},
      );
    });

    // DIV-13 (domain list): each division is its own option, 1 before 2.
    test('each division is an option, in place of the naipe, 1 before 2', () {
      const song = Song(
        id: 'ave',
        name: 'Ave',
        author: 'A',
        tracks: [
          SongTrack(id: 't', filePath: '/t.mp3', naipe: Naipe.tenor),
          SongTrack(
              id: 's2', filePath: '/s2.mp3', naipe: Naipe.soprano, division: 2),
          SongTrack(
              id: 's1', filePath: '/s1.mp3', naipe: Naipe.soprano, division: 1),
        ],
      );
      expect(RoomMixPlan.options(song), const [
        NaipeKey(Naipe.soprano, division: 1),
        NaipeKey(Naipe.soprano, division: 2),
        NaipeKey(Naipe.tenor),
      ]);
    });
  });

  group('RoomMixPlan.options', () {
    // NAI-21: the six standard naipes keep the display order.
    test('the six standard naipes come in display order', () {
      const song = Song(
        id: 'ave',
        name: 'Ave',
        author: 'A',
        tracks: [
          SongTrack(id: 'b', filePath: '/b.mp3', naipe: Naipe.bass),
          SongTrack(id: 'br', filePath: '/br.mp3', naipe: Naipe.baritone),
          SongTrack(id: 't', filePath: '/t.mp3', naipe: Naipe.tenor),
          SongTrack(id: 'c', filePath: '/c.mp3', naipe: Naipe.contralto),
          SongTrack(id: 'mz', filePath: '/mz.mp3', naipe: Naipe.mezzoSoprano),
          SongTrack(id: 's', filePath: '/s.mp3', naipe: Naipe.soprano),
        ],
      );
      expect(RoomMixPlan.options(song), const [
        NaipeKey(Naipe.soprano),
        NaipeKey(Naipe.mezzoSoprano),
        NaipeKey(Naipe.contralto),
        NaipeKey(Naipe.tenor),
        NaipeKey(Naipe.baritone),
        NaipeKey(Naipe.bass),
      ]);
    });

    test('standard naipes in S/C/T/B order, then custom ones by name', () {
      const song = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        tracks: [
          SongTrack(
            id: 'm',
            filePath: '/m.mp3',
            naipe: Naipe.custom,
            customNaipe: CustomNaipe(id: 'n-2', name: 'Mezzo'),
          ),
          SongTrack(id: 'b', filePath: '/b.mp3', naipe: Naipe.bass),
          SongTrack(
            id: 'solo',
            filePath: '/solo.mp3',
            naipe: Naipe.custom,
            customNaipe: _solista,
          ),
          SongTrack(id: 't', filePath: '/t.mp3', naipe: Naipe.tenor),
          SongTrack(id: 's', filePath: '/s.mp3', naipe: Naipe.soprano),
          SongTrack(id: 'c', filePath: '/c.mp3', naipe: Naipe.contralto),
          SongTrack(
              id: 'a',
              filePath: '/a.mp3',
              naipe: Naipe.custom,
              customNaipe: CustomNaipe(id: 'n-3', name: 'Alto II')),
        ],
      );
      expect(
        RoomMixPlan.options(song),
        equals(const [
          NaipeKey(Naipe.soprano),
          NaipeKey(Naipe.contralto),
          NaipeKey(Naipe.tenor),
          NaipeKey(Naipe.bass),
          NaipeKey(Naipe.custom, customName: 'Alto II'),
          NaipeKey(Naipe.custom, customName: 'Mezzo'),
          NaipeKey(Naipe.custom, customName: 'Solista'),
        ]),
      );
    });

    test('each naipe once, absent naipes and the playback add nothing', () {
      const song = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        tracks: [
          SongTrack(id: 'c', filePath: '/c.mp3', naipe: Naipe.contralto),
          SongTrack(id: 'c2', filePath: '/c2.mp3', naipe: Naipe.contralto),
          SongTrack(id: 's', filePath: '/s.mp3', naipe: Naipe.soprano),
        ],
        playbackTrack: SongTrack(
          id: 'pb',
          filePath: '/pb.mp3',
          naipe: Naipe.tenor,
          isPlayback: true,
        ),
      );
      final options = RoomMixPlan.options(song);
      expect(
        options,
        equals(const [NaipeKey(Naipe.soprano), NaipeKey(Naipe.contralto)]),
      );
      expect(options.contains(const NaipeKey(Naipe.tenor)), isFalse);
      expect(options.contains(const NaipeKey(Naipe.bass)), isFalse);
    });

    test('a custom naipe outside the song is not an option (REH-35)', () {
      const song = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        tracks: [_tracksSoloOnly],
      );
      final options = RoomMixPlan.options(song);
      expect(
        options.contains(const NaipeKey(Naipe.custom, customName: 'SOLISTA')),
        isTrue,
      );
      expect(
        options.contains(const NaipeKey(Naipe.custom, customName: 'Mezzo')),
        isFalse,
      );
    });
  });

  group('NaipeKey', () {
    test('custom keys are equal by name key', () {
      expect(
        const NaipeKey(Naipe.custom, customName: ' Solista'),
        equals(const NaipeKey(Naipe.custom, customName: 'solista')),
      );
      expect(
        const NaipeKey(Naipe.custom, customName: ' Solista').hashCode,
        equals(const NaipeKey(Naipe.custom, customName: 'solista').hashCode),
      );
    });

    test('the whole naipe and each division are different keys', () {
      const whole = NaipeKey(Naipe.soprano);
      const one = NaipeKey(Naipe.soprano, division: 1);
      const two = NaipeKey(Naipe.soprano, division: 2);
      expect(whole, isNot(equals(one)));
      expect(one, isNot(equals(two)));
      expect(one, equals(const NaipeKey(Naipe.soprano, division: 1)));
      expect(
        NaipeKey.of(const SongTrack(
            id: 'x', filePath: '/x', naipe: Naipe.soprano, division: 2)),
        two,
      );
    });

    test('a standard and a custom key are different', () {
      expect(
        const NaipeKey(Naipe.soprano),
        isNot(equals(const NaipeKey(Naipe.custom, customName: 'Soprano'))),
      );
    });
  });

  group('RoomMixPlan.label (REH-32)', () {
    test('exactly 0.6 is even', () {
      expect(RoomMixPlan.label(0.6), equals(MixLabel.even));
    });

    test('exactly 0.4 is even', () {
      expect(RoomMixPlan.label(0.4), equals(MixLabel.even));
    });

    test('0.5 is even', () {
      expect(RoomMixPlan.label(0.5), equals(MixLabel.even));
    });

    test('above 0.6 is more you', () {
      expect(RoomMixPlan.label(0.61), equals(MixLabel.moreYou));
    });

    test('below 0.4 is more choir', () {
      expect(RoomMixPlan.label(0.39), equals(MixLabel.moreChoir));
    });
  });
}

const _tracksSoloOnly = SongTrack(
  id: 'solo',
  filePath: '/solo.mp3',
  naipe: Naipe.custom,
  customNaipe: _solista,
);
