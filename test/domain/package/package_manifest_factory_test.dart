// Failure modes (written before the code, CLAUDE.md rule 3):
// 1. A field is lost or swapped on the way (naipe, custom naipe name, delay,
//    playback flag, hash, size, extension, lyrics, tempo): the importer would
//    rebuild a different song (PKG-05).
// 2. The playback track is left out of the manifest, since it lives apart
//    from `Song.tracks`.
// 3. A song with no tempo gets a made-up tempo instead of none.
// 4. The extension keeps the file's case ("MP3"), which the room's rules and
//    the content-addressed entry name do not accept.
// 5. A song with no tracks and no playback still builds a manifest: it must
//    fail `package.no-tracks` (PKG-03).
// 6. Personal or device data leaks into the pack: origin, last rehearsal,
//    file path or picked file name (PKG-06). `songRevision` must be 0.
// 7. A track with no hash/size info builds a manifest with a hole: it must
//    fail `package.build-failed` (PKG-04).

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_manifest_factory.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = '/data/user/0/app/library/tracks';

final _info = <String, ({String sha256, int size})>{
  't-s': (sha256: 'a' * 64, size: 3145728),
  't-c': (sha256: 'b' * 64, size: 3000001),
  't-t': (sha256: 'c' * 64, size: 2900000),
  't-x': (sha256: 'd' * 64, size: 2800000),
  't-p': (sha256: 'e' * 64, size: 5000000),
};

const _lyrics = [
  LyricLine(
    text: 'Ave, ave verum corpus',
    onsetMs: 1200,
    naipe: Naipe.soprano,
    dynamics: 'p',
  ),
  LyricLine(text: 'natum de Maria virgine', onsetMs: null),
];

const _full = Song(
  id: 'ave-verum',
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  version: 'SATB',
  tracks: [
    SongTrack(id: 't-s', filePath: '$_dir/s.mp3', naipe: Naipe.soprano),
    SongTrack(
      id: 't-c',
      filePath: '$_dir/c.M4A',
      naipe: Naipe.contralto,
      startDelayMs: 250,
      fileName: 'contralto.m4a',
    ),
    SongTrack(id: 't-t', filePath: '$_dir/t.wav', naipe: Naipe.tenor),
    SongTrack(
      id: 't-x',
      filePath: '$_dir/x.aac',
      naipe: Naipe.custom,
      customNaipe: CustomNaipe(id: 'solista', name: 'Solista'),
    ),
  ],
  playbackTrack: SongTrack(
    id: 't-p',
    filePath: '$_dir/p.MP3',
    naipe: Naipe.soprano,
    isPlayback: true,
  ),
  lyrics: _lyrics,
  metronomeConfig: MetronomeConfig(
    bpm: 72,
    beatsPerMeasure: 3,
    downbeatAccent: false,
  ),
);

RoomSongManifest _ok(Result<RoomSongManifest, PackageFailure> r) =>
    r.when(success: (m) => m, failure: (f) => fail('unexpected ${f.code}'));

String? _code(Result<RoomSongManifest, PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

void main() {
  test('4 tracks + playback + custom naipe + lyrics + tempo, field by field',
      () {
    final m = _ok(PackageManifestFactory.fromSong(_full, _info));

    expect(m.songId, 'ave-verum');
    expect(m.songRevision, 0);
    expect(m.name, 'Ave Verum Corpus');
    expect(m.author, 'W. A. Mozart');
    expect(m.version, 'SATB');
    expect(m.lyrics, same(_lyrics));
    expect(m.tempo!.bpm, 72);
    expect(m.tempo!.beatsPerMeasure, 3);
    expect(m.tempo!.downbeatAccent, isFalse);

    final rows = [
      for (final t in m.tracks)
        (
          t.trackId,
          t.naipe,
          t.customNaipeName,
          t.startDelayMs,
          t.isPlayback,
          t.sha256,
          t.sizeBytes,
          t.extension,
        ),
    ];
    expect(rows, [
      ('t-s', Naipe.soprano, null, 0, false, 'a' * 64, 3145728, 'mp3'),
      ('t-c', Naipe.contralto, null, 250, false, 'b' * 64, 3000001, 'm4a'),
      ('t-t', Naipe.tenor, null, 0, false, 'c' * 64, 2900000, 'wav'),
      ('t-x', Naipe.custom, 'Solista', 0, false, 'd' * 64, 2800000, 'aac'),
      ('t-p', Naipe.soprano, null, 0, true, 'e' * 64, 5000000, 'mp3'),
    ]);
    expect(RoomSongManifest.validate(m).isSuccess, isTrue);
  });

  test('a song with no tempo gives a manifest with no tempo', () {
    const song = Song(
      id: 'cantate',
      name: 'Cantate Domino',
      author: 'H. L. Hassler',
      tracks: [
        SongTrack(id: 't-s', filePath: '$_dir/s.mp3', naipe: Naipe.soprano),
      ],
    );
    expect(_ok(PackageManifestFactory.fromSong(song, _info)).tempo, isNull);
  });

  test('the extension is lower-cased from the path', () {
    const song = Song(
      id: 'cantate',
      name: 'Cantate Domino',
      author: 'H. L. Hassler',
      tracks: [
        SongTrack(id: 't-s', filePath: '$_dir/s.Mp3', naipe: Naipe.soprano),
      ],
    );
    final m = _ok(PackageManifestFactory.fromSong(song, _info));
    expect(m.tracks.single.extension, 'mp3');
  });

  test('a song with no tracks and no playback is no-tracks', () {
    const song = Song(id: 'vazia', name: 'Sem faixas', author: 'Ana Souza');
    expect(
      _code(PackageManifestFactory.fromSong(song, _info)),
      'package.no-tracks',
    );
  });

  test('a song with only a playback track builds a manifest', () {
    final song = Song(
      id: 'so-playback',
      name: 'Só playback',
      author: 'Ana Souza',
      playbackTrack: _full.playbackTrack,
    );
    final m = _ok(PackageManifestFactory.fromSong(song, _info));
    expect(m.tracks.single.trackId, 't-p');
    expect(m.tracks.single.isPlayback, isTrue);
  });

  test('a received, rehearsed song carries neither origin nor date nor path',
      () {
    final song = Song(
      id: _full.id,
      name: _full.name,
      author: _full.author,
      version: _full.version,
      tracks: _full.tracks,
      playbackTrack: _full.playbackTrack,
      lyrics: _full.lyrics,
      metronomeConfig: _full.metronomeConfig,
      origin: SongOrigin.received,
      lastRehearsedAt: DateTime(2026, 12, 1, 19, 30),
    );
    final m = _ok(PackageManifestFactory.fromSong(song, _info));

    expect(m.songRevision, 0);
    // RoomSongManifest has no origin or date field; the strings carried by
    // the manifest hold no path or picked file name.
    final strings = [
      m.songId,
      m.name,
      m.author,
      m.version,
      for (final t in m.tracks) ...[
        t.trackId,
        t.sha256,
        t.extension,
        if (t.customNaipeName != null) t.customNaipeName!,
      ],
    ];
    expect(strings.where((s) => s.contains('/')), isEmpty);
    expect(strings, isNot(contains('contralto.m4a')));
    expect(strings.where((s) => s.contains('2026')), isEmpty);
  });

  test('a track with no hash/size info is build-failed', () {
    final missing = Map.of(_info)..remove('t-t');
    expect(
      _code(PackageManifestFactory.fromSong(_full, missing)),
      'package.build-failed',
    );
  });
}
