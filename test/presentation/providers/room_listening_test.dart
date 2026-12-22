import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';

// Failure modes (REH-30, REH-31, REH-32, REH-33, REH-36):
// - with no naipe chosen the tracks are not all at the same volume;
// - the chosen naipe's tracks do not get "my voice" and the others (and the
//   playback) "the choir", or a mix change is not applied;
// - a naipe or mix change stops, pauses or seeks the playback;
// - a naipe the song does not have is applied;
// - the next song keeps the previous naipe or mix (the same song picked
//   again counts as a new song);
// - silence leaves a track audible, unsilence does not bring back the
//   volumes the person had, or a naipe/mix change while silenced makes
//   the audio come back;
// - a freshly loaded song plays out loud while the person silenced it;
// - the toasts are missing, repeated, or say the wrong naipe.
// Click (CTL-18, CTL-20):
// - the click sounds while the room metronome is off, or stays at 0 while
//   it is on;
// - the local click volume or M ("mudo") is ignored, or leaks into the
//   voices;
// - "Silenciar" leaves the click audible, or unsilencing does not bring it
//   back;
// - the click volume or M is lost on the next song of the same room;
// - a song with no tempo (no click loaded) gets a click volume.
Song _song(String id, {bool withCustom = false, bool withTempo = false}) =>
    Song(
      id: id,
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      tracks: [
        const SongTrack(id: 's', filePath: '/s.mp3', naipe: Naipe.soprano),
        const SongTrack(id: 't1', filePath: '/t1.mp3', naipe: Naipe.tenor),
        const SongTrack(id: 't2', filePath: '/t2.mp3', naipe: Naipe.tenor),
        const SongTrack(id: 'b', filePath: '/b.mp3', naipe: Naipe.bass),
        if (withCustom)
          const SongTrack(
            id: 'solo',
            filePath: '/solo.mp3',
            naipe: Naipe.custom,
            customNaipe: CustomNaipe(id: 'cn-1', name: 'Solista'),
          ),
      ],
      playbackTrack: const SongTrack(
        id: 'pb',
        filePath: '/pb.mp3',
        naipe: Naipe.soprano,
        isPlayback: true,
      ),
      metronomeConfig:
          withTempo ? const MetronomeConfig(bpm: 72, beatsPerMeasure: 4) : null,
    );

void main() {
  late RecordingAudioEngine engine;
  late RoomListening listening;
  late List<String> toasts;

  setUp(() {
    engine = RecordingAudioEngine();
    listening = RoomListening(engine: engine);
    toasts = [];
    listening.toasts.listen(toasts.add);
  });

  tearDown(() async {
    listening.dispose();
    await engine.close();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Map<String, double> all(double v) => {
        for (final id in ['s', 't1', 't2', 'b', 'pb']) id: v
      };

  test('starts with no naipe, mix 0,5, not silenced', () {
    expect(listening.state.naipe, isNull);
    expect(listening.state.mix, 0.5);
    expect(listening.state.silenced, isFalse);
  });

  test('with no naipe every track, playback included, is at 1 (REH-30)',
      () async {
    await listening.useSong(_song('ave'));

    expect(engine.volumes, all(1));
    expect(toasts, isEmpty);
  });

  test(
      'a naipe puts its tracks at the mix and the rest at 1 − mix, without '
      'touching the playback, and says "Naipe: Tenor" (REH-31)', () async {
    await listening.useSong(_song('ave'));
    engine.clear();

    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await settle();

    expect(listening.state.naipe, const NaipeKey(Naipe.tenor));
    expect(
        engine.volumes, {'s': 0.5, 't1': 0.5, 't2': 0.5, 'b': 0.5, 'pb': 0.5});
    expect(engine.calls.every((c) => c.startsWith('volume:')), isTrue);
    expect(toasts, ['Naipe: Tenor']);
  });

  // DIV-13: a division is named in full in the toast.
  test('Soprano 2 is named in the toast', () async {
    await listening.useSong(const Song(
      id: 'div',
      name: 'Ave Maria',
      author: 'Arcadelt',
      tracks: [
        SongTrack(
            id: 's1', filePath: '/s1.mp3', naipe: Naipe.soprano, division: 1),
        SongTrack(
            id: 's2', filePath: '/s2.mp3', naipe: Naipe.soprano, division: 2),
      ],
    ));

    await listening.setMix(0.8);
    await listening.chooseNaipe(const NaipeKey(Naipe.soprano, division: 2));
    await settle();

    expect(toasts, ['Naipe: Soprano 2']);
    expect(engine.volumes['s2'], closeTo(0.8, 1e-9));
    expect(engine.volumes['s1'], closeTo(0.2, 1e-9));
  });

  test('a custom naipe is named in the toast', () async {
    await listening.useSong(_song('ave', withCustom: true));

    await listening
        .chooseNaipe(const NaipeKey(Naipe.custom, customName: 'Solista'));
    await settle();

    expect(toasts, ['Naipe: Solista']);
  });

  test('moving the mix applies new volumes, with no toast (REH-32)', () async {
    await listening.useSong(_song('ave'));
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await settle();
    toasts.clear();
    engine.clear();

    await listening.setMix(0.7);
    await settle();

    expect(listening.state.mix, 0.7);
    expect(engine.volumes['t1'], 0.7);
    expect(engine.volumes['t2'], 0.7);
    expect(engine.volumes['s'], closeTo(0.3, 1e-9));
    expect(engine.volumes['pb'], closeTo(0.3, 1e-9));
    expect(engine.calls.every((c) => c.startsWith('volume:')), isTrue);
    expect(toasts, isEmpty);
  });

  test('a naipe the song does not have is ignored', () async {
    await listening.useSong(_song('ave'));
    engine.clear();

    await listening.chooseNaipe(const NaipeKey(Naipe.contralto));
    await settle();

    expect(listening.state.naipe, isNull);
    expect(engine.calls, isEmpty);
    expect(toasts, isEmpty);
  });

  test('before any song a naipe is ignored', () async {
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await settle();

    expect(listening.state.naipe, isNull);
    expect(toasts, isEmpty);
  });

  test(
      'the next song clears the naipe and brings the mix back to 0,5 '
      '(REH-33)', () async {
    await listening.useSong(_song('ave'));
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await listening.setMix(0.8);

    await listening.useSong(_song('ubi'));

    expect(listening.state.naipe, isNull);
    expect(listening.state.mix, 0.5);
    expect(engine.volumes, all(1));
  });

  test('the same song picked again counts as a new song (REH-33)', () async {
    await listening.useSong(_song('ave'), revision: 1);
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await listening.setMix(0.8);

    await listening.useSong(_song('ave'), revision: 2);

    expect(listening.state.naipe, isNull);
    expect(listening.state.mix, 0.5);
  });

  test('the same song and revision again keeps the choice', () async {
    await listening.useSong(_song('ave'), revision: 1);
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));

    await listening.useSong(_song('ave'), revision: 1);

    expect(listening.state.naipe, const NaipeKey(Naipe.tenor));
    expect(engine.volumes['s'], 0.5);
  });

  test('no song clears the choice', () async {
    await listening.useSong(_song('ave'));
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));

    await listening.useSong(null);

    expect(listening.state.naipe, isNull);
    expect(listening.state.mix, 0.5);
  });

  test(
      'silence zeroes every track and says "Áudio silenciado"; again brings '
      'back the volumes and says "Áudio de volta" (REH-36)', () async {
    await listening.useSong(_song('ave'));
    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await listening.setMix(0.7);
    await settle();
    toasts.clear();
    engine.clear();

    await listening.toggleSilence();
    await settle();
    expect(listening.state.silenced, isTrue);
    expect(engine.volumes, all(0));
    expect(engine.calls.every((c) => c.startsWith('volume:')), isTrue);
    expect(toasts, ['Áudio silenciado']);

    await listening.toggleSilence();
    await settle();
    expect(listening.state.silenced, isFalse);
    expect(engine.volumes['t1'], 0.7);
    expect(engine.volumes['s'], closeTo(0.3, 1e-9));
    expect(toasts, ['Áudio silenciado', 'Áudio de volta']);
  });

  test('setSilenced does nothing when already in that state', () async {
    await listening.useSong(_song('ave'));
    engine.clear();

    await listening.setSilenced(false);
    await settle();

    expect(engine.calls, isEmpty);
    expect(toasts, isEmpty);
  });

  test('a naipe or mix change while silenced keeps the audio off', () async {
    await listening.useSong(_song('ave'));
    await listening.toggleSilence();

    await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
    await listening.setMix(0.9);

    expect(engine.volumes, all(0));
    expect(listening.state.naipe, const NaipeKey(Naipe.tenor));
  });

  test('a new song loaded while silenced stays silent', () async {
    await listening.useSong(_song('ave'));
    await listening.toggleSilence();

    await listening.useSong(_song('ubi'));

    expect(listening.state.silenced, isTrue);
    expect(engine.volumes, all(0));
  });

  test('silence works with no song loaded yet', () async {
    await listening.toggleSilence();
    await settle();

    expect(listening.state.silenced, isTrue);
    expect(toasts, ['Áudio silenciado']);
    expect(engine.calls, isEmpty);
  });

  group('click (CTL-18, CTL-20)', () {
    double? click() => engine.volumes[metronomeTrackId];

    test('starts at 100 %, not muted, with the room metronome off', () {
      expect(listening.state.metronomeOn, isFalse);
      expect(listening.state.clickVolume, 1.0);
      expect(listening.state.clickMuted, isFalse);
    });

    test('off: the click stays at 0', () async {
      await listening.useSong(_song('ave', withTempo: true));

      expect(click(), 0);
    });

    test('on: the click plays at the local volume, voices unchanged', () async {
      await listening.useSong(_song('ave', withTempo: true));
      await listening.chooseNaipe(const NaipeKey(Naipe.tenor));
      await listening.setMix(0.7);
      final voices = Map.of(engine.volumes)..remove(metronomeTrackId);

      await listening.setRoomMetronome(true);
      expect(click(), 1.0);

      await listening.setClickVolume(0.4);
      expect(listening.state.clickVolume, 0.4);
      expect(click(), 0.4);
      expect(Map.of(engine.volumes)..remove(metronomeTrackId), voices);
      expect(listening.state.naipe, const NaipeKey(Naipe.tenor));
      expect(listening.state.mix, 0.7);
    });

    test('the room metronome turned off puts the click back to 0', () async {
      await listening.useSong(_song('ave', withTempo: true));
      await listening.setRoomMetronome(true);

      await listening.setRoomMetronome(false);

      expect(listening.state.metronomeOn, isFalse);
      expect(click(), 0);
    });

    test('M mutes the click only, and again brings it back', () async {
      await listening.useSong(_song('ave', withTempo: true));
      await listening.setRoomMetronome(true);
      await listening.setClickVolume(0.6);

      await listening.setClickMuted(true);
      expect(listening.state.clickMuted, isTrue);
      expect(click(), 0);
      expect(engine.volumes['s'], 1);

      await listening.setClickMuted(false);
      expect(click(), 0.6);
    });

    test('"Silenciar" mutes the click too, and back restores it (CTL-20)',
        () async {
      await listening.useSong(_song('ave', withTempo: true));
      await listening.setRoomMetronome(true);
      await listening.setClickVolume(0.8);

      await listening.setSilenced(true);
      expect(click(), 0);

      await listening.setSilenced(false);
      expect(click(), 0.8);
    });

    test('the click volume is clamped to 0..1', () async {
      await listening.setClickVolume(1.7);
      expect(listening.state.clickVolume, 1.0);
      await listening.setClickVolume(-0.2);
      expect(listening.state.clickVolume, 0.0);
    });

    test('the click volume and M are kept on the next song of the room',
        () async {
      await listening.useSong(_song('ave', withTempo: true));
      await listening.setRoomMetronome(true);
      await listening.setClickVolume(0.3);
      await listening.setClickMuted(true);

      await listening.useSong(_song('ubi', withTempo: true));

      expect(listening.state.clickVolume, 0.3);
      expect(listening.state.clickMuted, isTrue);
      expect(click(), 0);
      await listening.setClickMuted(false);
      expect(click(), 0.3);
    });

    test('a song with no tempo gets no click volume', () async {
      await listening.useSong(_song('ave'));
      await listening.setRoomMetronome(true);

      expect(engine.volumes.containsKey(metronomeTrackId), isFalse);
      expect(engine.volumes, all(1));
    });
  });
}
