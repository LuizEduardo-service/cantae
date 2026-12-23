import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'voice_part_badge.dart';
import 'naipe_labels.dart';

/// One library list row: title, "Autor · status" subtitle, one [VoicePartBadge] per
/// naipe with a track (below the title when they do not fit), and an optional "destacado" (highlighted) background.
/// See `docs/design/COMPONENTS.md`'s `SongRow`.
class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.song,
    this.highlighted = false,
    required this.onTap,
  });

  final Song song;
  final bool highlighted;
  final VoidCallback onTap;

  /// One badge per standard naipe or division with a track, in display
  /// order (NAI-06, NAI-22, DIV-11).
  List<({Naipe naipe, int? division})> get _covered => {
        for (final t in song.naipeTracks)
          if (!t.isPlayback && standardNaipes.contains(t.naipe))
            (naipe: t.naipe, division: t.division),
      }.toList();

  /// `null` when the song is complete (no status text is shown).
  String? _statusText(AppLocalizations l10n) =>
      song.isComplete ? null : l10n.songIncomplete;

  Widget _text(CantaeColors colors, String? status) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            song.name,
            // A long title at large font stays a row, not a page (ABA-14).
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CantaeTypography.listTitle.copyWith(color: colors.text),
          ),
          const SizedBox(height: CantaeSpacing.space1),
          Text.rich(
            TextSpan(
              style: CantaeTypography.caption.copyWith(
                color: colors.text2,
                fontWeight: FontWeight.w400,
              ),
              children: [
                TextSpan(text: song.author),
                if (status != null) ...[
                  const TextSpan(text: ' · '),
                  TextSpan(
                    text: status,
                    style: CantaeTypography.caption.copyWith(
                      color: colors.warningInline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );

  Widget _badges() => Wrap(
        spacing: CantaeSpacing.space1,
        runSpacing: CantaeSpacing.space1,
        children: [
          for (final c in _covered)
            VoicePartBadge(
              variant: VoicePartBadgeVariant.filled,
              part: voicePartForNaipe(c.naipe),
              division: c.division,
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final status = _statusText(context.l10n);

    return Semantics(
      button: true,
      label: song.name,
      child: InkWell(
        onTap: onTap,
        child: Container(
          color: highlighted ? colors.surface : null,
          padding: const EdgeInsets.symmetric(
            horizontal: CantaeSpacing.space4,
            vertical: CantaeSpacing.space3,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final text = _text(colors, status);
              final badges = _badges();
              // Beside the title only while it keeps at least half the row
              // (UI_SPEC §6.2: with large font the badges go below).
              final covered = _covered;
              var badgesWidth = CantaeSpacing.space3;
              for (final c in covered) {
                badgesWidth += CantaeSpacing.space1 +
                    VoicePartBadge.widthOf(context, voicePartForNaipe(c.naipe),
                        division: c.division);
              }
              if (badgesWidth <= constraints.maxWidth / 2) {
                return Row(
                  children: [
                    Expanded(child: text),
                    const SizedBox(width: CantaeSpacing.space3),
                    badges,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  text,
                  if (covered.isNotEmpty) ...[
                    const SizedBox(height: CantaeSpacing.space2),
                    badges,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
