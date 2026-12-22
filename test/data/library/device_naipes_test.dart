// Failure modes (written before the code, CLAUDE.md rule 3), PKG-36:
// 1. A custom naipe arriving as "Barítono" when the device already has
//    "barítono" is stored twice (custom_naipes.name_key): it must take the
//    device's naipe, id included.
// 2. The playback track is mapped apart from `tracks`, so it is forgotten:
//    it must be mapped too.
// 3. A custom naipe the device lacks must stay as it arrived.

import 'package:cantae/data/library/device_naipes.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a "Barítono" track takes the device "barítono" naipe and its id', () {
    const device = CustomNaipe(id: 'device-bar', name: 'barítono');
    const solista = CustomNaipe(id: 'pkg-sol', name: 'Solista');
    const song = Song(
      id: 'ave-verum',
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      tracks: [
        SongTrack(
          id: 't-bar',
          filePath: '/lib/b.mp3',
          naipe: Naipe.custom,
          startDelayMs: 120,
          customNaipe: CustomNaipe(id: 'pkg-bar', name: 'Barítono'),
        ),
        SongTrack(
          id: 't-sol',
          filePath: '/lib/s.mp3',
          naipe: Naipe.custom,
          customNaipe: solista,
        ),
      ],
      playbackTrack: SongTrack(
        id: 't-pb',
        filePath: '/lib/p.mp3',
        naipe: Naipe.custom,
        isPlayback: true,
        customNaipe: CustomNaipe(id: 'pkg-bar-2', name: ' BARÍTONO '),
      ),
    );

    final mapped = withDeviceNaipes(song, const [device]);

    final bar = mapped.tracks[0];
    expect(bar.customNaipe?.id, 'device-bar');
    expect(bar.customNaipe?.name, 'barítono');
    expect(
        (bar.id, bar.filePath, bar.startDelayMs), ('t-bar', '/lib/b.mp3', 120));
    expect(mapped.tracks[1].customNaipe?.id, 'pkg-sol');
    expect(mapped.tracks[1].customNaipe?.name, 'Solista');
    expect(mapped.playbackTrack?.customNaipe?.id, 'device-bar');
    expect(mapped.playbackTrack?.isPlayback, isTrue);
    expect(mapped.playbackTrack?.id, 't-pb');
  });
  // DIV-20: matching the device naipes keeps each track division.
  test('a Soprano 2 track keeps its division', () {
    const song = Song(
      id: 'ave',
      name: 'Ave',
      author: 'A',
      tracks: [
        SongTrack(
            id: 's2',
            filePath: '/lib/s2.mp3',
            naipe: Naipe.soprano,
            division: 2),
      ],
    );
    expect(withDeviceNaipes(song, const []).tracks.single.division, 2);
  });
}
