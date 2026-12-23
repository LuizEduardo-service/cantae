import 'package:flutter/widgets.dart';

import '../../domain/entities/custom_naipe.dart';
import '../../domain/entities/naipe.dart';
import '../../domain/entities/song_track.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../../l10n/l10n.dart';
import 'voice_part_badge.dart';

/// pt-BR display name of a naipe ("Baixo", not "bass"). A `custom` naipe
/// without a name (the metronome click) reads "Outro naipe".
///
/// The app's only naipe → name mapping (track-upload T9).
String naipeDisplayName(AppLocalizations l10n, Naipe naipe) => switch (naipe) {
      Naipe.soprano => l10n.naipeSoprano,
      Naipe.mezzoSoprano => l10n.naipeMezzoSoprano,
      Naipe.contralto => l10n.naipeContralto,
      Naipe.tenor => l10n.naipeTenor,
      Naipe.baritone => l10n.naipeBaritone,
      Naipe.bass => l10n.naipeBass,
      Naipe.custom => l10n.naipeOther,
    };

/// A naipe's name, preferring the custom naipe's own name; a division reads
/// "Soprano 2" (DIV-09).
String naipeLabel(
  AppLocalizations l10n,
  Naipe naipe, {
  CustomNaipe? customNaipe,
  int? division,
}) {
  final name = customNaipe?.name ?? naipeDisplayName(l10n, naipe);
  return division == null ? name : l10n.naipeDivision(name, division);
}

/// A room naipe choice's name: the custom name, or "Soprano 2" (DIV-13).
String naipeKeyName(AppLocalizations l10n, NaipeKey key) =>
    key.customName ?? naipeLabel(l10n, key.naipe, division: key.division);

/// A track's name: "Playback", the custom naipe's name or the naipe's.
String trackDisplayName(AppLocalizations l10n, SongTrack track) =>
    track.isPlayback
        ? l10n.trackPlayback
        : naipeLabel(l10n, track.naipe,
            customNaipe: track.customNaipe, division: track.division);

/// The [VoicePart] whose color and letter a [VoicePartBadge] shows.
VoicePart voicePartForNaipe(Naipe naipe) {
  switch (naipe) {
    case Naipe.soprano:
      return VoicePart.soprano;
    case Naipe.mezzoSoprano:
      return VoicePart.mezzo;
    case Naipe.contralto:
      return VoicePart.contralto;
    case Naipe.tenor:
      return VoicePart.tenor;
    case Naipe.baritone:
      return VoicePart.baritono;
    case Naipe.bass:
      return VoicePart.baixo;
    case Naipe.custom:
      return VoicePart.todos;
  }
}

/// The badge for a naipe: the standard naipe's color and letter, or the
/// neutral badge with the custom naipe's initial (UPL-16).
class NaipeBadge extends StatelessWidget {
  const NaipeBadge({
    super.key,
    required this.naipe,
    this.customNaipe,
    this.division,
    this.missing = false,
    this.size = defaultSize,
  });

  static const double defaultSize = 22;

  final Naipe naipe;
  final CustomNaipe? customNaipe;

  /// 1 or 2 adds the number to the letter ("S2").
  final int? division;

  /// Dashed "no track yet" outline (standard naipes only).
  final bool missing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final custom = customNaipe;
    if (custom != null) {
      return VoicePartBadge(
        variant: VoicePartBadgeVariant.custom,
        glyph: custom.name.trim().characters.first.toUpperCase(),
        size: size,
      );
    }
    return VoicePartBadge(
      variant: missing
          ? VoicePartBadgeVariant.missing
          : VoicePartBadgeVariant.filled,
      part: voicePartForNaipe(naipe),
      division: division,
      size: size,
    );
  }
}
