// Failure modes (written before the code, CLAUDE.md rule 3):
// classify (PKG-20, PKG-29)
// 1. No song with that id on the device: must be `isNew`, never a conflict.
// 2. Same content with tracks listed in another order: must be `identical`,
//    or the person sees a needless conflict sheet.
// 3. Any real difference (name, author, version, tempo, lyric text, lyric
//    onset, track delay, naipe, hash) reported as `identical`: the import
//    would silently drop the pack's changes.
// 4. The existing track's file name is not a content hash (old library file):
//    its content is unknown, so it must count as different (`conflict`), the
//    safe side.
// 5. A custom naipe whose name differs only in case ("solista" vs "Solista")
//    is the same naipe on this device: must stay `identical`.
// asCopy (PKG-25)
// 6. "Manter as duas" keeping the song id or any track id: it would overwrite
//    the original or collide on its track keys. Every id must be new, the name
//    gets " (cópia)", and every other field must be kept.

import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = '/data/user/0/app/library/tracks';
final _hS = 'a' * 64;
final _hC = 'b' * 64;
final _hX = 'c' * 64;
final _hP = 'd' * 64;

const _lyrics = [
  LyricLine(
    text: 'Ave, ave verum corpus',
    onsetMs: 1200,
    naipe: Naipe.soprano,
    dynamics: 'p',
  ),
  LyricLine(text: 'natum de Maria virgine', onsetMs: 4200),
];

Song _song({
  String name = 'Ave Verum Corpus',
  String customName = 'Solista',
  String sopranoFile = '',
  int? sopranoDivision,
}) =>
    Song(
      id: 'ave-verum',
      name: name,
      author: 'W. A. Mozart',
      version: 'SATB',
      tracks: [
        SongTrack(
          id: 'my-s',
          filePath: sopranoFile.isEmpty ? '$_dir/$_hS.mp3' : sopranoFile,
          naipe: Naipe.soprano,
          division: sopranoDivision,
        ),
        SongTrack(
          id: 'my-c',
          filePath: '$_dir/$_hC.m4a',
          naipe: Naipe.contralto,
          startDelayMs: 250,
        ),
        SongTrack(
          id: 'my-x',
          filePath: '$_dir/$_hX.mp3',
          naipe: Naipe.custom,
          customNaipe: CustomNaipe(id: 'solista', name: customName),
        ),
      ],
      playbackTrack: SongTrack(
        id: 'my-p',
        filePath: '$_dir/$_hP.mp3',
        naipe: Naipe.soprano,
        isPlayback: true,
      ),
      lyrics: _lyrics,
      metronomeConfig: const MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
      origin: SongOrigin.received,
      lastRehearsedAt: DateTime(2026, 12, 2, 19, 30),
    );

ManifestTrack _t(
  String id,
  String sha,
  Naipe naipe, {
  String? custom,
  int? division,
  int delay = 0,
  bool playback = false,
  String ext = 'mp3',
}) =>
    ManifestTrack(
      trackId: id,
      naipe: naipe,
      customNaipeName: custom,
      division: division,
      startDelayMs: delay,
      isPlayback: playback,
      sha256: sha,
      sizeBytes: 3000000,
      extension: ext,
    );

List<ManifestTrack> _tracks() => [
      _t('pk-s', _hS, Naipe.soprano),
      _t('pk-c', _hC, Naipe.contralto, delay: 250, ext: 'm4a'),
      _t('pk-x', _hX, Naipe.custom, custom: 'Solista'),
      _t('pk-p', _hP, Naipe.soprano, playback: true),
    ];

RoomSongManifest _manifest({
  String name = 'Ave Verum Corpus',
  String author = 'W. A. Mozart',
  String version = 'SATB',
  ManifestTempo? tempo =
      const ManifestTempo(bpm: 72, beatsPerMeasure: 4, downbeatAccent: true),
  List<LyricLine> lyrics = _lyrics,
  List<ManifestTrack>? tracks,
}) =>
    RoomSongManifest(
      songId: 'ave-verum',
      songRevision: 0,
      name: name,
      author: author,
      version: version,
      tracks: tracks ?? _tracks(),
      lyrics: lyrics,
      tempo: tempo,
    );

void main() {
  group('classify', () {
    test('no existing song is isNew', () {
      expect(
        PackageConflictRule.classify(null, _manifest()),
        PackageArrival.isNew,
      );
    });

    test('same content with tracks in another order is identical', () {
      final reversed = _manifest(tracks: _tracks().reversed.toList());
      expect(
        PackageConflictRule.classify(_song(), reversed),
        PackageArrival.identical,
      );
    });

    test('a custom naipe differing only in case is identical', () {
      expect(
        PackageConflictRule.classify(_song(customName: 'SOLISTA'), _manifest()),
        PackageArrival.identical,
      );
    });

    final differences = <String, RoomSongManifest Function()>{
      'name': () => _manifest(name: 'Ave Verum'),
      'author': () => _manifest(author: 'Mozart'),
      'version': () => _manifest(version: 'SSA'),
      'tempo': () => _manifest(
            tempo: const ManifestTempo(
              bpm: 80,
              beatsPerMeasure: 4,
              downbeatAccent: true,
            ),
          ),
      'no tempo': () => _manifest(tempo: null),
      'lyric text': () => _manifest(lyrics: [
            const LyricLine(
              text: 'Ave, ave verum',
              onsetMs: 1200,
              naipe: Naipe.soprano,
              dynamics: 'p',
            ),
            _lyrics[1],
          ]),
      'lyric onset': () => _manifest(lyrics: [
            _lyrics[0],
            const LyricLine(text: 'natum de Maria virgine', onsetMs: 4300),
          ]),
      'track delay': () => _manifest(tracks: [
            ..._tracks().take(1),
            _t('pk-c', _hC, Naipe.contralto, delay: 300, ext: 'm4a'),
            ..._tracks().skip(2),
          ]),
      'naipe': () => _manifest(tracks: [
            ..._tracks().take(1),
            _t('pk-c', _hC, Naipe.tenor, delay: 250, ext: 'm4a'),
            ..._tracks().skip(2),
          ]),
      // DIV-24: Soprano and Soprano 1 are different tracks.
      'division': () => _manifest(tracks: [
            _t('pk-s', _hS, Naipe.soprano, division: 1),
            ..._tracks().skip(1),
          ]),
      'hash': () => _manifest(tracks: [
            _t('pk-s', 'e' * 64, Naipe.soprano),
            ..._tracks().skip(1),
          ]),
    };
    differences.forEach((what, manifest) {
      test('a different $what is conflict', () {
        expect(
          PackageConflictRule.classify(_song(), manifest()),
          PackageArrival.conflict,
        );
      });
    });

    // DIV-24: Soprano 1 and Soprano 2 are different tracks.
    test('Soprano 1 against Soprano 2 is conflict, against Soprano 1 is not',
        () {
      final mine = _song(sopranoDivision: 1);
      ManifestTrack soprano(int d) =>
          _t('pk-s', _hS, Naipe.soprano, division: d);

      expect(
        PackageConflictRule.classify(
            mine, _manifest(tracks: [soprano(2), ..._tracks().skip(1)])),
        PackageArrival.conflict,
      );
      expect(
        PackageConflictRule.classify(
            mine, _manifest(tracks: [soprano(1), ..._tracks().skip(1)])),
        isNot(PackageArrival.conflict),
      );
    });

    test('an existing file name that is not a hash is conflict', () {
      final old = _song(sopranoFile: '$_dir/soprano.mp3');
      expect(
        PackageConflictRule.classify(old, _manifest()),
        PackageArrival.conflict,
      );
    });
  });

  group('asCopy', () {
    test('changes every id, adds " (cópia)" and keeps everything else', () {
      final original = _song();
      var n = 0;
      final copy = PackageConflictRule.asCopy(original, () => 'new-${n++}');

      final ids = [
        copy.id,
        ...copy.tracks.map((t) => t.id),
        copy.playbackTrack!.id,
      ];
      expect(ids.toSet(), hasLength(5));
      expect(ids.every((id) => id.startsWith('new-')), isTrue);
      expect(copy.name, 'Ave Verum Corpus (cópia)');

      expect(copy.author, original.author);
      expect(copy.version, original.version);
      expect(copy.lyrics, same(original.lyrics));
      expect(copy.metronomeConfig, same(original.metronomeConfig));
      expect(copy.origin, original.origin);
      expect(copy.lastRehearsedAt, original.lastRehearsedAt);
      final all = [...copy.tracks, copy.playbackTrack!];
      final before = [...original.tracks, original.playbackTrack!];
      for (var i = 0; i < all.length; i++) {
        expect(all[i].filePath, before[i].filePath);
        expect(all[i].naipe, before[i].naipe);
        expect(all[i].startDelayMs, before[i].startDelayMs);
        expect(all[i].isPlayback, before[i].isPlayback);
        expect(all[i].customNaipe?.name, before[i].customNaipe?.name);
        expect(all[i].fileName, before[i].fileName);
        expect(all[i].fileSizeBytes, before[i].fileSizeBytes);
      }
    });

    test('keeps each track division', () {
      final original = Song(
        id: 'ave',
        name: 'Ave',
        author: 'A',
        tracks: [
          SongTrack(
              id: 's2',
              filePath: '$_dir/$_hS.mp3',
              naipe: Naipe.soprano,
              division: 2),
        ],
      );
      final copy = PackageConflictRule.asCopy(original, () => 'new');
      expect(copy.tracks.single.division, 2);
    });
  });
}
