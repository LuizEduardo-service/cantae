// Failure modes (written before the code, CLAUDE.md rule 3):
// build (PKG-32, PKG-33)
// 1. A profile field or a rehearsal field is missing or holds the wrong value
//    (name, naipe, "Meu nome nas salas", theme; song, start, duration, mode,
//    role, participants, loops): the person's copy of their data is
//    incomplete (PKG-32).
// 2. A rehearsal whose song was deleted breaks the export or shows a song id:
//    it must give `song: null`.
// 3. The device id, the photo file name, or any internal id leaks into the
//    file (PKG-33).
// 4. The map is not JSON-ready (enum or DateTime values): `jsonEncode` fails.
// fileName (PKG-31)
// 5. Month or day without a leading zero: the name must be
//    `cantae-meus-dados-AAAA-MM-DD.json`.

import 'dart:convert';

import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/package/personal_data_export.dart';
import 'package:flutter_test/flutter_test.dart';

const _profile = LocalProfile(
  deviceId: 'device-7f3a9c',
  displayName: 'Ana Souza',
  photoFile: 'foto-1b2c.png',
  defaultNaipe: Naipe.contralto,
  showNameInRooms: false,
  themeChoice: ThemeChoice.dark,
);

final _solo = RehearsalLog(
  id: 'log-1',
  songId: 'ave-verum',
  startedAt: DateTime.utc(2026, 12, 5, 19, 30),
  endedAt: DateTime.utc(2026, 12, 5, 19, 45),
  durationMs: 750000,
  mode: RehearsalMode.solo,
  maxParticipants: 1,
  loopCount: 8,
);

final _room = RehearsalLog(
  id: 'log-2',
  songId: 'cantate-domino',
  startedAt: DateTime.utc(2026, 12, 6, 20),
  endedAt: DateTime.utc(2026, 12, 6, 21),
  durationMs: 3000000,
  mode: RehearsalMode.room,
  localRole: RehearsalRole.singer,
  maxParticipants: 6,
  loopCount: 0,
);

final _exportedAt = DateTime.utc(2026, 12, 7, 22, 40);

void main() {
  test('a full profile and 2 logs give every field', () {
    final map = PersonalDataExport.build(
      _profile,
      [_solo, _room],
      {'ave-verum': 'Ave Verum Corpus', 'cantate-domino': 'Cantate Domino'},
      _exportedAt,
    );

    expect(map, {
      'exportedAt': '2026-12-07T22:40:00.000Z',
      'profile': {
        'displayName': 'Ana Souza',
        'defaultNaipe': 'contralto',
        'showNameInRooms': false,
        'theme': 'dark',
      },
      'rehearsals': [
        {
          'song': 'Ave Verum Corpus',
          'startedAt': '2026-12-05T19:30:00.000Z',
          'durationMs': 750000,
          'mode': 'solo',
          'role': null,
          'participants': 1,
          'loops': 8,
        },
        {
          'song': 'Cantate Domino',
          'startedAt': '2026-12-06T20:00:00.000Z',
          'durationMs': 3000000,
          'mode': 'room',
          'role': 'singer',
          'participants': 6,
          'loops': 0,
        },
      ],
    });
  });

  test('a log whose song was deleted gives song: null', () {
    final map = PersonalDataExport.build(_profile, [_solo], {}, _exportedAt);
    final rehearsal = (map['rehearsals']! as List).single as Map;
    expect(rehearsal.containsKey('song'), isTrue);
    expect(rehearsal['song'], isNull);
  });

  test('the serialized map holds neither the device id nor the photo file', () {
    final json = jsonEncode(PersonalDataExport.build(
      _profile,
      [_solo, _room],
      {'ave-verum': 'Ave Verum Corpus'},
      _exportedAt,
    ));
    expect(json, isNot(contains('device-7f3a9c')));
    expect(json, isNot(contains('foto-1b2c.png')));
    expect(json, isNot(contains('log-1')));
    expect(json, isNot(contains('cantate-domino')));
  });

  test('the file name has a zero-padded month and day', () {
    expect(
      PersonalDataExport.fileName(DateTime(2027, 3, 4, 23, 59)),
      'cantae-meus-dados-2027-03-04.json',
    );
    expect(
      PersonalDataExport.fileName(DateTime(2026, 12, 17)),
      'cantae-meus-dados-2026-12-17.json',
    );
  });
}
