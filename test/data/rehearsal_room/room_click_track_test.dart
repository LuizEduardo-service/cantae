import 'package:cantae/data/rehearsal_room/room_click_track.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_click_track_builder.dart';
import '../../fixtures/recording_audio_engine.dart';

// Failure modes (CTL-16, CTL-19; design "Click track on every phone"):
// - a song with no tempo still gets a click track (or a builder call);
// - the builder fails and a track is added anyway, or the voices are
//   unloaded;
// - the engine cannot read the click file (`addTrack` throws) and the
//   exception escapes, so the device never becomes ready;
// - the click is added audible: the metronome would sound before the master
//   turns it on, or it toggles by reloading instead of by volume;
// - the click is added under solo, so a soloed voice silences it;
// - the click is built for a length other than the loaded song.
void main() {
  const duration = 180000;
  late RecordingAudioEngine engine;
  late FakeClickTrackBuilder builder;

  Song song({MetronomeConfig? tempo}) => Song(
        id: 'song-ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        tracks: const [
          SongTrack(
            id: 'track-soprano',
            filePath: '/songs/ave-verum/soprano.mp3',
            naipe: Naipe.soprano,
          ),
        ],
        metronomeConfig: tempo,
      );

  const tempo = MetronomeConfig(bpm: 72, beatsPerMeasure: 4);

  setUp(() {
    engine = RecordingAudioEngine(duration: duration);
    builder = FakeClickTrackBuilder();
  });

  tearDown(() => engine.close());

  test('a song with no tempo gives false and adds no track', () async {
    final loaded = await RoomClickTrack.load(engine, builder, song());

    expect(loaded, isFalse);
    expect(builder.builds, isEmpty);
    expect(engine.calls, isEmpty);
  });

  test('a builder failure gives false and adds no track (CTL-19)', () async {
    builder.fail = true;

    final loaded =
        await RoomClickTrack.load(engine, builder, song(tempo: tempo));

    expect(loaded, isFalse);
    expect(engine.calls, isEmpty);
  });

  test('an engine that cannot add the click gives false (CTL-19)', () async {
    engine.addTrackError = StateError('unreadable click file');

    final loaded =
        await RoomClickTrack.load(engine, builder, song(tempo: tempo));

    expect(loaded, isFalse);
    expect(engine.calls.where((c) => c.startsWith('add:')), isEmpty);
  });

  test(
      'success adds the click as the metronome track, exempt from solo, at '
      'volume 0, built from the song tempo and length (CTL-16)', () async {
    final loaded =
        await RoomClickTrack.load(engine, builder, song(tempo: tempo));

    expect(loaded, isTrue);
    expect(builder.builds.single.songId, 'song-ave-verum');
    expect(builder.builds.single.config, same(tempo));
    expect(builder.builds.single.durationMs, duration);
    expect(engine.calls,
        ['add:$metronomeTrackId', 'volume:$metronomeTrackId:0.0']);
    expect(metronomeTrackId, 'metronome');
    expect(engine.exemptFromSolo, {metronomeTrackId});
    expect(engine.addedFiles[metronomeTrackId],
        '/tmp/metronome_song-ave-verum_72.wav');
  });
}
