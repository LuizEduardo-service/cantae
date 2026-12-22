import 'package:cantae/domain/audio/audio_mix_calculator.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/song_rules.dart';

/// A naipe as a person picks it in a room. A custom naipe is identified by
/// its name key (`custom_naipes.name_key`), never by a device-local id.
final class NaipeKey {
  final Naipe naipe;

  /// The custom naipe's name as shown, when [naipe] is [Naipe.custom].
  final String? customName;

  /// 1 or 2 for a division of a standard naipe; null for the whole naipe.
  final int? division;

  const NaipeKey(this.naipe, {this.customName, this.division});

  factory NaipeKey.of(SongTrack track) => NaipeKey(track.naipe,
      customName: track.customNaipe?.name, division: track.division);

  String? get _nameKey {
    final name = customName;
    return name == null ? null : customNaipeNameKey(name);
  }

  @override
  bool operator ==(Object other) =>
      other is NaipeKey &&
      other.naipe == naipe &&
      other._nameKey == _nameKey &&
      other.division == division;

  @override
  int get hashCode => Object.hash(naipe, _nameKey, division);

  @override
  String toString() => 'NaipeKey(${naipe.name}, $customName, $division)';
}

enum MixLabel { moreYou, even, moreChoir }

abstract final class RoomMixPlan {
  /// Gain per track id on this device (REH-30/31/36). The playback track is
  /// always choir.
  static Map<String, double> volumes(
    List<SongTrack> tracks, {
    NaipeKey? chosen,
    required double mix,
    required bool silenced,
  }) =>
      {
        for (final track in tracks)
          track.id: _gain(track, chosen: chosen, mix: mix, silenced: silenced),
      };

  static double _gain(
    SongTrack track, {
    required NaipeKey? chosen,
    required double mix,
    required bool silenced,
  }) {
    if (silenced) return 0;
    if (chosen == null) return 1;
    final own = !track.isPlayback && NaipeKey.of(track) == chosen;
    return own
        ? AudioMixCalculator.ownGain(mix)
        : AudioMixCalculator.choirGain(mix);
  }

  /// The naipes a person may pick for [song]: the standard ones with a track,
  /// in display order (divisions 1 then 2 in the naipe's place), then the custom ones by name (REH-29).
  static List<NaipeKey> options(Song song) {
    final present = <NaipeKey>{
      for (final track in song.tracks)
        if (!track.isPlayback) NaipeKey.of(track),
    };
    final custom = present.where((k) => k.naipe == Naipe.custom).toList()
      ..sort((a, b) => a._nameKey!.compareTo(b._nameKey!));
    return [
      for (final naipe in standardNaipes)
        for (final division in const [null, 1, 2])
          if (present.contains(NaipeKey(naipe, division: division)))
            NaipeKey(naipe, division: division),
      ...custom,
    ];
  }

  /// The text under the mix slider (REH-32).
  static MixLabel label(double mix) {
    if (mix > 0.6) return MixLabel.moreYou;
    if (mix < 0.4) return MixLabel.moreChoir;
    return MixLabel.even;
  }
}
