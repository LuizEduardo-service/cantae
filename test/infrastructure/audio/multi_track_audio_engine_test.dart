import 'dart:async';

import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/infrastructure/audio/multi_track_audio_engine.dart';
import 'package:cantae/infrastructure/audio/playable_audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_audio_mixer.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  late FakeAudioMixer mixer;
  late MultiTrackAudioEngine engine;

  setUp(() {
    mixer = FakeAudioMixer();
    engine = MultiTrackAudioEngine(mixer: mixer, playable: _NoCopies());
    addTearDown(engine.dispose);
  });

  Song songWith({
    required String sopranoId,
    required String contraltoId,
    int sopranoDelayMs = 0,
    int contraltoDelayMs = 0,
  }) =>
      Song(
        id: 'song-1',
        name: 'Ave Maria',
        author: 'Caccini',
        tracks: [
          SongTrack(
            id: sopranoId,
            filePath: '/tmp/soprano.mp3',
            naipe: Naipe.soprano,
            startDelayMs: sopranoDelayMs,
          ),
          SongTrack(
            id: contraltoId,
            filePath: '/tmp/contralto.mp3',
            naipe: Naipe.contralto,
            startDelayMs: contraltoDelayMs,
          ),
        ],
      );

  Future<void> load({int sopranoDelayMs = 0, int contraltoDelayMs = 0}) =>
      engine.loadSong(songWith(
        sopranoId: 's',
        contraltoId: 'c',
        sopranoDelayMs: sopranoDelayMs,
        contraltoDelayMs: contraltoDelayMs,
      ));

  Future<void> play() => engine.playAt(DateTime.now());

  Future<List<int>> positionsDuring(Future<void> Function() body) async {
    final events = <int>[];
    final subscription = engine.positionMs.listen(events.add);
    await body();
    await Future<void>.delayed(MultiTrackAudioEngine.tick * 2);
    await subscription.cancel();
    return events;
  }

  group('setTrackMuted', () {
    test('mutes the given track to volume 0, leaves others unchanged',
        () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackMuted('s', true);

      expect(mixer.volumeOf('soprano'), 0.0);
      expect(mixer.volumeOf('contralto'), 1.0);
    });

    test('unmuting restores the track\'s base gain', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackMuted('s', true);
      await engine.setTrackMuted('s', false);

      expect(mixer.volumeOf('soprano'), 1.0);
    });
  });

  group('setTrackSolo', () {
    test('solos the given track, silencing every other loaded track', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackSolo('s', true);

      expect(mixer.volumeOf('soprano'), 1.0);
      expect(mixer.volumeOf('contralto'), 0.0);
    });

    test('activating solo on a second track clears the first track\'s solo',
        () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackSolo('s', true);
      await engine.setTrackSolo('c', true);

      expect(mixer.volumeOf('soprano'), 0.0);
      expect(mixer.volumeOf('contralto'), 1.0);
    });

    test('clearing solo restores each track\'s volume per its own mute state',
        () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackMuted('c', true);
      await engine.setTrackSolo('s', true);
      await engine.setTrackSolo('s', false);

      expect(mixer.volumeOf('soprano'), 1.0);
      expect(mixer.volumeOf('contralto'), 0.0);
    });
  });

  group('setTrackVolume', () {
    test('applies the volume to that track only', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackVolume('s', 0.3);

      expect(mixer.volumeOf('soprano'), closeTo(0.3, 1e-9));
      expect(mixer.volumeOf('contralto'), 1.0);
    });

    test('clamps values above 1 and below 0', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackVolume('s', 1.7);
      expect(mixer.volumeOf('soprano'), 1.0);

      await engine.setTrackVolume('s', -0.2);
      expect(mixer.volumeOf('soprano'), 0.0);
    });

    test('a muted track stays silent, and unmuting restores its volume',
        () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackMuted('s', true);
      await engine.setTrackVolume('s', 0.4);
      expect(mixer.volumeOf('soprano'), 0.0);

      await engine.setTrackMuted('s', false);
      expect(mixer.volumeOf('soprano'), closeTo(0.4, 1e-9));
    });

    test('while another track is soloed, the track stays silent', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackSolo('s', true);
      await engine.setTrackVolume('c', 0.5);

      expect(mixer.volumeOf('contralto'), 0.0);
    });

    test('the soloed track plays at its own volume', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      await engine.setTrackVolume('s', 0.6);
      await engine.setTrackSolo('s', true);

      expect(mixer.volumeOf('soprano'), closeTo(0.6, 1e-9));
    });

    test('loading a song again resets every volume to 100 %', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.setTrackVolume('s', 0.2);

      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.setTrackMuted('s', false);

      expect(mixer.volumeOf('soprano'), 1.0);
    });
  });

  // Failure modes for setDucked (BGA-12): the duck is forgotten by a later
  // volume change; un-ducking does not restore the chosen volume; a track
  // added during a duck plays at full volume; a muted track becomes audible
  // at half volume; only some tracks duck.
  group('setDucked', () {
    const click = SongTrack(
      id: 'metronome',
      filePath: '/tmp/metronome.wav',
      naipe: Naipe.custom,
    );

    test('halves every track, click included, and restores on false', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.addTrack(click, exemptFromSolo: true);
      await play();
      await engine.setTrackVolume('s', 0.8);

      await engine.setDucked(true);

      expect(mixer.volumeOf('soprano'), closeTo(0.4, 1e-9));
      expect(mixer.volumeOf('contralto'), closeTo(0.5, 1e-9));
      expect(mixer.volumeOf('metronome'), closeTo(0.5, 1e-9));

      await engine.setDucked(false);

      expect(mixer.volumeOf('soprano'), closeTo(0.8, 1e-9));
      expect(mixer.volumeOf('contralto'), 1.0);
      expect(mixer.volumeOf('metronome'), 1.0);
    });

    test('a volume change while ducked stays halved', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.setDucked(true);

      await engine.setTrackVolume('s', 0.6);

      expect(mixer.volumeOf('soprano'), closeTo(0.3, 1e-9));
    });

    test('a track added while ducked starts halved', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.setDucked(true);

      await engine.addTrack(click);
      await play();

      expect(mixer.volumeOf('metronome'), closeTo(0.5, 1e-9));
    });

    test('a muted track stays silent while ducked and after', () async {
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());
      await engine.setTrackMuted('s', true);

      await engine.setDucked(true);
      expect(mixer.volumeOf('soprano'), 0.0);

      await engine.setDucked(false);
      expect(mixer.volumeOf('soprano'), 0.0);
    });
  });

  // trackDurationMs failure modes (ALT-05): answering the timeline duration
  // instead of the file's; leaking the start delay into it; answering for an
  // unknown or removed id; inventing a number when the file has none.
  group('trackDurationMs', () {
    test('is each loaded file\'s own duration, without the start delay',
        () async {
      mixer.defaultLength = const Duration(seconds: 3);
      await engine.loadSong(
        songWith(sopranoId: 's', contraltoId: 'c', contraltoDelayMs: 1200),
      );
      mixer.defaultLength = const Duration(seconds: 5);
      await engine.addTrack(const SongTrack(
        id: 'b',
        filePath: '/tmp/baixo.mp3',
        naipe: Naipe.bass,
      ));

      expect(engine.trackDurationMs('s'), 3000);
      expect(engine.trackDurationMs('c'), 3000);
      expect(engine.trackDurationMs('b'), 5000);
    });

    test('is null for an unknown id and after removeTrack', () async {
      mixer.defaultLength = const Duration(seconds: 3);
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      expect(engine.trackDurationMs('nope'), isNull);
      await engine.removeTrack('s');
      expect(engine.trackDurationMs('s'), isNull);
    });

    test('is null when the file reports no duration', () async {
      mixer.defaultLength = Duration.zero;
      await engine.loadSong(songWith(sopranoId: 's', contraltoId: 'c'));
      await engine.playAt(DateTime.now());

      expect(engine.trackDurationMs('s'), isNull);
    });
  });

  group('addTrack / removeTrack', () {
    const click = SongTrack(
      id: 'metronome',
      filePath: '/tmp/metronome.wav',
      naipe: Naipe.custom,
    );

    test('the added track enters with the others on the next play', () async {
      await load();
      await play();
      mixer.advance(_ms * 4000);
      await engine.pause();

      await engine.addTrack(click);
      await play();
      mixer.advance(_ms * 500);

      expect(mixer.heardMs('metronome'), 4500);
      expect(mixer.heardMs('soprano'), 4500);
      expect(mixer.volumeOf('metronome'), 1.0);
      expect(mixer.loads, hasLength(3), reason: 'the others are not reloaded');
    });

    test('a solo-exempt track keeps sounding while a voice is soloed',
        () async {
      await load();
      await engine.addTrack(click, exemptFromSolo: true);
      await play();

      await engine.setTrackSolo('s', true);

      expect(mixer.volumeOf('metronome'), 1.0);
      expect(mixer.volumeOf('contralto'), 0.0);
    });

    test('removeTrack silences only that track, the others play on', () async {
      await load();
      await engine.addTrack(click);
      await play();
      mixer.advance(_ms * 1000);

      await engine.removeTrack('metronome');
      mixer.advance(_ms * 1000);

      expect(mixer.sounding, {'soprano', 'contralto'});
      expect(mixer.heardMs('soprano'), 2000);
      expect(mixer.unloads, ['metronome']);
    });

    test('removeTrack with an unknown id does nothing', () async {
      await load();
      await engine.removeTrack('nope');
      expect(mixer.unloads, isEmpty);
    });
  });

  group('durationMs', () {
    test('is null before loadSong resolves', () {
      expect(engine.durationMs, isNull);
    });

    test('equals the maximum of startDelayMs + file duration across tracks',
        () async {
      mixer.defaultLength = const Duration(seconds: 3);
      await load(contraltoDelayMs: 1200);
      expect(engine.durationMs, 4200);
    });
  });

  // Failure modes, written before the engine (AD-027):
  //  - two tracks are started or resumed in different mixing steps (the
  //    21 ms bug), or a resume moves them;
  //  - a jump leaves a track behind, or reuses a voice that already ended;
  //  - a delayed track sounds before its entry (the old engine did), or
  //    loses its remaining wait over a pause;
  //  - a pause, stop or new song during an await is overtaken by the play;
  //  - the clock stops while no track sounds, or never reaches the end.
  group('playing together', () {
    test('every track starts in the same mixing step', () async {
      await load();
      await play();
      mixer.advance(_ms * 700);

      expect(mixer.sounding, {'soprano', 'contralto'});
      expect(mixer.heardMs('soprano'), 700);
      expect(mixer.heardMs('contralto'), 700);
      expect(mixer.resumes.last, hasLength(2),
          reason: 'one resume for both, not one each');
    });

    test('20 pauses keep the tracks on the same spot, with no jump', () async {
      await load();
      for (var i = 1; i <= 20; i++) {
        await play();
        mixer.advance(_ms * 137);
        await engine.pause();
        mixer.advance(_ms * 50);
        expect(mixer.heardMs('soprano'), 137 * i);
        expect(mixer.heardMs('contralto'), 137 * i);
      }
      expect(mixer.moves, isEmpty, reason: 'a resume never moves a voice');
    });

    test('a jump while playing moves every track at once', () async {
      await load(contraltoDelayMs: 400);
      await play();
      mixer.advance(_ms * 2000);

      await engine.seekAllTo(5000);
      mixer.advance(_ms * 100);

      expect(mixer.heardMs('soprano'), 5100);
      expect(mixer.heardMs('contralto'), 4700);
    });

    test('a jump while paused is heard on the next play', () async {
      await load();
      await play();
      await engine.pause();
      await engine.seekAllTo(3000);
      expect(mixer.sounding, isEmpty);

      await play();
      mixer.advance(_ms * 10);

      expect(mixer.heardMs('soprano'), 3010);
      expect(mixer.heardMs('contralto'), 3010);
    });

    test('a track that ended comes back after a jump to the start', () async {
      mixer.lengths['soprano'] = const Duration(seconds: 2);
      await load();
      await play();
      mixer.advance(_ms * 3000);
      expect(mixer.sounding, {'contralto'});

      await engine.seekAllTo(1000);
      mixer.advance(_ms * 100);

      expect(mixer.heardMs('soprano'), 1100);
      expect(mixer.heardMs('contralto'), 1100);
    });

    test('a jump past the end of a short track leaves it silent', () async {
      mixer.lengths['soprano'] = const Duration(seconds: 2);
      await load();
      await play();
      await engine.seekAllTo(4000);
      expect(mixer.sounding, {'contralto'});
    });
  });

  group('delayed entry', () {
    test('a delayed track is silent until its entry', () async {
      await load(contraltoDelayMs: 3000);
      await play();
      mixer.advance(_ms * 2900);
      expect(mixer.sounding, {'soprano'});

      mixer.advance(_ms * 1200);
      expect(mixer.sounding, {'soprano', 'contralto'});
      expect(mixer.heardMs('soprano') - mixer.heardMs('contralto'), 3000);
    });

    test('pauses before the entry do not change it', () async {
      await load(contraltoDelayMs: 3000);
      await play();
      mixer.advance(_ms * 1000);
      await engine.pause();
      mixer.advance(_ms * 5000);
      await play();
      mixer.advance(_ms * 1500);
      expect(mixer.sounding, {'soprano'});

      mixer.advance(_ms * 1500);
      expect(mixer.heardMs('soprano') - mixer.heardMs('contralto'), 3000);
    });

    test('a jump from before the entry to after it does not wait', () async {
      await load(contraltoDelayMs: 3000);
      await play();
      mixer.advance(_ms * 500);

      await engine.seekAllTo(3500);
      mixer.advance(_ms * 100);

      expect(mixer.heardMs('soprano'), 3600);
      expect(mixer.heardMs('contralto'), 600);
    });

    test('a new delay is used by the next jump and by the next play', () async {
      await load();
      await engine.setTrackStartDelayMs('c', 300);
      await engine.seekAllTo(1000);
      await play();
      mixer.advance(_ms * 100);
      expect(mixer.heardMs('contralto'), 800);

      await engine.pause();
      await engine.setTrackStartDelayMs('c', 500);
      await play();
      mixer.advance(_ms * 100);
      expect(mixer.heardMs('soprano'), 1200);
      expect(mixer.heardMs('contralto'), 700);
      expect(mixer.loads, hasLength(2), reason: 'no file is reloaded');
    });
  });

  group('overtaking', () {
    test('a pause while play waits wins', () async {
      await load();
      final playing =
          engine.playAt(DateTime.now().add(const Duration(milliseconds: 80)));
      await engine.pause();
      await playing;
      mixer.advance(_ms * 100);
      expect(mixer.sounding, isEmpty);
    });

    test('a new song while one loads never mixes the two', () async {
      final gate = mixer.loadGate = Completer<void>();
      final first = engine.loadSong(songWith(sopranoId: 'a', contraltoId: 'b'));
      final failed = expectLater(first, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      mixer.loadGate = null;
      await load();
      gate.complete();
      await failed;

      expect(engine.trackDurationMs('a'), isNull);
      expect(engine.trackDurationMs('s'), isNotNull);
      expect(mixer.unloads, ['soprano'], reason: 'the late file is released');
    });

    test('play does nothing when another app keeps the audio focus', () async {
      mixer.focus = false;
      await load();
      await play();
      expect(mixer.sounding, isEmpty);
    });

    test('play and jump with no song loaded do nothing', () async {
      await play();
      await engine.seekAllTo(100);
      await engine.pause();
      await engine.stop();
    });

    test('a file that cannot be read fails the load', () async {
      mixer.unreadable.add('contralto');
      await expectLater(load(), throwsException);
    });
  });

  group('positionMs', () {
    test('is the timeline time, not the file time', () async {
      await load(sopranoDelayMs: 500, contraltoDelayMs: 500);
      await engine.seekAllTo(500);
      final events = await positionsDuring(() async {
        await play();
        mixer.advance(_ms * 2000);
      });
      expect(events.last, 2500);
    });

    test('emits the target of a jump while paused', () async {
      await load();
      final events = await positionsDuring(() => engine.seekAllTo(1234));
      expect(events, [1234]);
    });

    test('keeps moving before the first entry', () async {
      await load(sopranoDelayMs: 4000, contraltoDelayMs: 4000);
      final events = await positionsDuring(() async {
        await play();
        mixer.advance(_ms * 1100); // 100 ms of it is the head start
      });
      expect(events.last, 1000);
    });

    test('goes on after a short track ends and stops at the end', () async {
      mixer.lengths['soprano'] = const Duration(seconds: 2);
      mixer.lengths['contralto'] = const Duration(seconds: 5);
      await load();
      await play();
      var events = await positionsDuring(() async => mixer.advance(_ms * 3000));
      expect(events.last, 3000);

      events = await positionsDuring(() async => mixer.advance(_ms * 9000));
      expect(events.last, 5000);
    });

    test('is still while paused, and stop keeps the place', () async {
      await load();
      await play();
      mixer.advance(_ms * 800);
      await engine.stop();
      final events = await positionsDuring(() async => mixer.advance(_ms * 99));
      expect(events, isEmpty);

      await play();
      mixer.advance(_ms * 10);
      expect(mixer.heardMs('soprano'), 810);
    });
  });
}

class _NoCopies extends PlayableAudioCache {
  @override
  Future<List<String>> pathsFor(List<String> sources) async => sources;
}
