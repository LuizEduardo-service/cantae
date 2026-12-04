import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/repositories/drift_custom_naipe_repository.dart';
import 'package:cantae/data/repositories/drift_song_repository.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (REH-04, REH-05, REH-06; reviews "Carried to T18"):
// - a song received for the first time is not saved, or is saved as
//   created, and does not show in the library;
// - an older received copy is kept, or keeps its old tracks or lyrics;
// - a song created on this device is overwritten by the master's version,
//   or the room plays the local version instead of the master's;
// - a received custom naipe ("Mezzo") is stored again under another id
//   when the device already has it, or its tracks point at nothing;
// - a database error escapes as an exception instead of a StorageFailure.
//
// Tempo (CTL-13):
// - a received song loses the master's tempo, so the library and the room
//   click have none;
// - a song received without tempo gets a made-up one;
// - a replaced received copy keeps the old tempo;
// - the received tempo turns the metronome on when the song opens
//   (the master's "ligar ao abrir" is the master's choice).
const _sha = 'aa11bb22cc33dd44ee55ff6600112233445566778899aabbccddeeff00112233';

RoomSongManifest _manifest({
  String name = 'Ave Verum Corpus',
  List<ManifestTrack>? tracks,
  List<LyricLine>? lyrics,
  ManifestTempo? tempo,
}) =>
    RoomSongManifest(
      songId: 'song-ave-verum',
      songRevision: 2,
      name: name,
      author: 'W. A. Mozart',
      version: 'Coro misto',
      tracks: tracks ??
          const [
            ManifestTrack(
              trackId: 'r-soprano',
              naipe: Naipe.soprano,
              startDelayMs: 120,
              isPlayback: false,
              sha256: _sha,
              sizeBytes: 4200000,
              extension: 'mp3',
            ),
            ManifestTrack(
              trackId: 'r-playback',
              naipe: Naipe.bass,
              startDelayMs: 0,
              isPlayback: true,
              sha256: _sha,
              sizeBytes: 3900000,
              extension: 'm4a',
            ),
          ],
      lyrics: lyrics ??
          const [LyricLine(text: 'Ave, ave verum corpus', onsetMs: 1500)],
      tempo: tempo,
    );

Map<String, String> _paths(RoomSongManifest m) => {
      for (final t in m.tracks)
        t.trackId: '/sandbox/library/tracks/${t.sha256}.${t.extension}',
    };

T _valueOf<T>(Result<T, Failure> r) =>
    r.when(success: (v) => v, failure: (f) => throw StateError(f.code));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DriftSongRepository songs;
  late DriftCustomNaipeRepository naipes;
  late ReceivedSongStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    songs = DriftSongRepository(db);
    naipes = DriftCustomNaipeRepository(db);
    store = ReceivedSongStore(songs: songs, customNaipes: naipes);
  });

  tearDown(() => db.close());

  test('a new song is saved as received and shows in the library (REH-04)',
      () async {
    final m = _manifest();

    final played = _valueOf(await store.store(m, _paths(m)));

    final all = _valueOf(await songs.getAll());
    expect(all.map((s) => s.id), ['song-ave-verum']);
    final saved = all.single;
    expect(saved.origin, SongOrigin.received);
    expect(saved.name, 'Ave Verum Corpus');
    expect(saved.tracks.single.id, 'r-soprano');
    expect(saved.tracks.single.startDelayMs, 120);
    expect(saved.tracks.single.filePath, '/sandbox/library/tracks/$_sha.mp3');
    expect(saved.playbackTrack!.id, 'r-playback');
    expect(saved.lyrics.single.text, 'Ave, ave verum corpus');
    expect(played.id, 'song-ave-verum');
    expect(played.origin, SongOrigin.received);
  });

  test(
      'an older received copy is replaced, with the new tracks and lyrics '
      '(REH-05)', () async {
    final old = _manifest(
      name: 'Ave Verum (antiga)',
      tracks: const [
        ManifestTrack(
          trackId: 'old-tenor',
          naipe: Naipe.tenor,
          startDelayMs: 0,
          isPlayback: false,
          sha256: _sha,
          sizeBytes: 100,
          extension: 'mp3',
        ),
      ],
      lyrics: const [LyricLine(text: 'verso antigo', onsetMs: 0)],
    );
    await store.store(old, _paths(old));
    final m = _manifest();

    await store.store(m, _paths(m));

    final saved = _valueOf(await songs.getById('song-ave-verum'));
    expect(saved.origin, SongOrigin.received);
    expect(saved.name, 'Ave Verum Corpus');
    expect(saved.tracks.map((t) => t.id), ['r-soprano']);
    expect(saved.playbackTrack!.id, 'r-playback');
    expect(saved.lyrics.map((l) => l.text), ['Ave, ave verum corpus']);
  });

  test(
      'a song created here is left untouched and the master\'s version is '
      'returned (REH-06)', () async {
    const local = Song(
      id: 'song-ave-verum',
      name: 'Ave Verum (meu arranjo)',
      author: 'Marina',
      tracks: [
        SongTrack(
          id: 'my-alto',
          filePath: '/sandbox/library/tracks/mine.mp3',
          naipe: Naipe.contralto,
        ),
      ],
      lyrics: [LyricLine(text: 'minha letra', onsetMs: 10)],
    );
    await songs.save(local);
    final m = _manifest();

    final played = _valueOf(await store.store(m, _paths(m)));

    final saved = _valueOf(await songs.getById('song-ave-verum'));
    expect(saved.origin, SongOrigin.created);
    expect(saved.name, 'Ave Verum (meu arranjo)');
    expect(saved.tracks.map((t) => t.id), ['my-alto']);
    expect(saved.lyrics.map((l) => l.text), ['minha letra']);
    expect(played.name, 'Ave Verum Corpus');
    expect(played.tracks.map((t) => t.id), ['r-soprano']);
    expect(played.playbackTrack!.id, 'r-playback');
    expect(played.lyrics.map((l) => l.text), ['Ave, ave verum corpus']);
  });

  test(
      'a received custom naipe reuses the device\'s naipe with the same '
      'name key', () async {
    const mezzo = CustomNaipe(id: 'cn-mezzo-local', name: 'Mezzo');
    await songs.save(const Song(
      id: 'song-other',
      name: 'Cantate Domino',
      author: 'Hassler',
      tracks: [
        SongTrack(
          id: 'other-mezzo',
          filePath: '/sandbox/library/tracks/x.mp3',
          naipe: Naipe.custom,
          customNaipe: mezzo,
        ),
      ],
    ));
    final m = _manifest(tracks: const [
      ManifestTrack(
        trackId: 'r-mezzo',
        naipe: Naipe.custom,
        customNaipeName: ' mezzo ',
        startDelayMs: 0,
        isPlayback: false,
        sha256: _sha,
        sizeBytes: 100,
        extension: 'mp3',
      ),
      ManifestTrack(
        trackId: 'r-solista',
        naipe: Naipe.custom,
        customNaipeName: 'Solista',
        startDelayMs: 0,
        isPlayback: false,
        sha256: _sha,
        sizeBytes: 100,
        extension: 'mp3',
      ),
    ]);

    final played = _valueOf(await store.store(m, _paths(m)));

    expect(played.tracks.first.customNaipe!.id, 'cn-mezzo-local');
    final saved = _valueOf(await songs.getById('song-ave-verum'));
    final byId = {for (final t in saved.tracks) t.id: t.customNaipe};
    expect(byId['r-mezzo']!.id, 'cn-mezzo-local');
    expect(byId['r-mezzo']!.name, 'Mezzo');
    expect(byId['r-solista']!.name, 'Solista');
    final device = _valueOf(await naipes.getAll());
    expect(device.map((n) => n.name), ['Mezzo', 'Solista']);
  });

  test('a write failure is a StorageFailure, not an exception', () async {
    await db.customStatement('DROP TABLE song_tracks');
    final m = _manifest();

    final result = await store.store(m, _paths(m));

    expect(result.when(success: (_) => null, failure: (f) => f),
        isA<StorageFailure>());
  });

  test('a track without a local path fails and saves nothing', () async {
    final m = _manifest();

    final result = await store.store(m, {'r-soprano': '/x.mp3'});

    expect(result.when(success: (_) => null, failure: (f) => f.code),
        'room.track-missing');
    expect(_valueOf(await songs.getAll()), isEmpty);
  });

  group('tempo (CTL-13)', () {
    test(
        'a song received with a tempo keeps it in the library, not turned on '
        'when it opens', () async {
      final m = _manifest(
        tempo: const ManifestTempo(
            bpm: 72, beatsPerMeasure: 3, downbeatAccent: false),
      );

      final played = _valueOf(await store.store(m, _paths(m)));

      final saved = _valueOf(await songs.getById('song-ave-verum'));
      for (final song in [saved, played]) {
        final config = song.metronomeConfig!;
        expect(config.bpm, 72);
        expect(config.beatsPerMeasure, 3);
        expect(config.downbeatAccent, isFalse);
        expect(config.enabledByDefault, isFalse);
      }
    });

    test('a song received without a tempo has none', () async {
      final m = _manifest();

      await store.store(m, _paths(m));

      final saved = _valueOf(await songs.getById('song-ave-verum'));
      expect(saved.metronomeConfig, isNull);
    });

    test('a replaced received song takes the new tempo', () async {
      final old = _manifest(
        tempo: const ManifestTempo(
            bpm: 60, beatsPerMeasure: 4, downbeatAccent: true),
      );
      await store.store(old, _paths(old));
      final m = _manifest(
        tempo: const ManifestTempo(
            bpm: 96, beatsPerMeasure: 6, downbeatAccent: false),
      );

      await store.store(m, _paths(m));

      final saved = _valueOf(await songs.getById('song-ave-verum'));
      expect(saved.metronomeConfig!.bpm, 96);
      expect(saved.metronomeConfig!.beatsPerMeasure, 6);
      expect(saved.metronomeConfig!.downbeatAccent, isFalse);

      final none = _manifest();
      await store.store(none, _paths(none));
      final cleared = _valueOf(await songs.getById('song-ave-verum'));
      expect(cleared.metronomeConfig, isNull);
    });
  });
}
