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

  const NaipeKey(this.naipe, {this.customName});

  factory NaipeKey.of(SongTrack track) =>
      NaipeKey(track.naipe, customName: track.customNaipe?.name);

  String? get _nameKey {
    final name = customName;
    return name == null ? null : customNaipeNameKey(name);
  }

  @override
  bool operator ==(Object other) =>
      other is NaipeKey && other.naipe == naipe && other._nameKey == _nameKey;

  @override
  int get hashCode => Object.hash(naipe, _nameKey);

  @override
  String toString() => 'NaipeKey(${naipe.name}, $customName)';
}

enum MixLabel { moreYou, even, moreChoir }

abstract final class RoomMixPlan {
  static const _standardOrder = [
    Naipe.soprano,
    Naipe.contralto,
    Naipe.tenor,
    Naipe.bass,
  ];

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
  /// in S/C/T/B order, then the custom ones by name (REH-29).
  static List<NaipeKey> options(Song song) {
    final present = <NaipeKey>{
      for (final track in song.tracks)
        if (!track.isPlayback) NaipeKey.of(track),
    };
    final custom = present.where((k) => k.naipe == Naipe.custom).toList()
      ..sort((a, b) => a._nameKey!.compareTo(b._nameKey!));
    return [
      for (final naipe in _standardOrder)
        if (present.contains(NaipeKey(naipe))) NaipeKey(naipe),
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
