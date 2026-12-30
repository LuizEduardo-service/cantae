import 'package:flutter/material.dart';

import '../../domain/entities/custom_naipe.dart';
import '../../domain/entities/naipe.dart';
import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'listen_toggle.dart';
import 'naipe_labels.dart';

/// One track in Modo solo's "Mix por naipe" (COMPONENTS.md `MixTrackRow`):
/// selo + name, the sound button (`ListenToggle`), and a volume slider below.
///
/// [naipe] is null for the Playback track, which has no naipe selo.
class MixTrackRow extends StatelessWidget {
  const MixTrackRow({
    super.key,
    required this.naipe,
    required this.label,
    required this.volume,
    required this.muted,
    required this.onVolumeChanged,
    required this.onMuteToggled,
    this.customNaipe,
    this.division,
    this.besideVolume,
  });

  final Naipe? naipe;

  /// 1 or 2 for a division's badge ("S2", DIV-11).
  final int? division;

  /// The named custom naipe, shown with the neutral badge.
  final CustomNaipe? customNaipe;
  final String label;

  /// 0.0..1.0.
  final double volume;
  final bool muted;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onMuteToggled;

  /// Ends the volume line: the room's "Silenciar" on a short phone.
  final Widget? besideVolume;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final naipe = this.naipe;
    final toggle = ListenToggle(
      naipeName: label,
      listening: !muted,
      onTap: onMuteToggled,
    );
    final badgeWidth =
        naipe == null ? 0 : NaipeBadge.defaultSize + CantaeSpacing.space2;
    final nameWidth = (TextPainter(
      text: TextSpan(text: label, style: CantaeTypography.listTitle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout())
        .width;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, box) {
          // Beside the name only when the whole name still fits on one line,
          // as in `TrackAlignRow`.
          final beside = badgeWidth +
                  nameWidth +
                  CantaeSpacing.space2 +
                  ListenToggle.widthOf(context) <=
              box.maxWidth;
          final title = Row(
            children: [
              if (naipe != null) ...[
                NaipeBadge(
                    naipe: naipe, customNaipe: customNaipe, division: division),
                const SizedBox(width: CantaeSpacing.space2),
              ],
              Expanded(
                child: Text(
                  label,
                  style: CantaeTypography.listTitle
                      .copyWith(color: muted ? colors.text2 : colors.text),
                ),
              ),
              if (beside) ...[
                const SizedBox(width: CantaeSpacing.space2),
                toggle,
              ],
            ],
          );
          if (beside) return title;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              title,
              const SizedBox(height: CantaeSpacing.space2),
              toggle,
            ],
          );
        }),
        // Keeps two sound buttons apart, so a low tap never hits the other.
        if (besideVolume != null) const SizedBox(height: CantaeSpacing.space2),
        Row(
          children: [
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  showValueIndicator: ShowValueIndicator.never,
                ),
                child: Slider(
                  label: context.l10n.trackVolume(label),
                  value: volume.clamp(0.0, 1.0),
                  activeColor: colors.accent,
                  inactiveColor: colors.fillSecondary,
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()} %',
                  onChanged: onVolumeChanged,
                ),
              ),
            ),
            if (besideVolume != null) ...[
              const SizedBox(width: CantaeSpacing.space2),
              IntrinsicWidth(child: besideVolume),
            ],
          ],
        ),
      ],
    );
  }
}
