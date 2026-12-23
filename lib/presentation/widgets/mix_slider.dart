import 'package:flutter/material.dart';

import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// The words for a [MixLabel] (REH-32).
String mixLabelText(AppLocalizations l10n, MixLabel label) => switch (label) {
      MixLabel.moreYou => l10n.mixMoreYou,
      MixLabel.even => l10n.mixEven,
      MixLabel.moreChoir => l10n.mixMoreChoir,
    };

/// "Minha voz" ↔ "Coro" (COMPONENTS.md `MixSlider`). [mix] is the share of
/// the person's own voice (0..1): dragging toward "Minha voz" raises it.
/// The center label and the announced value are the [MixLabel] words.
class MixSlider extends StatelessWidget {
  const MixSlider({super.key, required this.mix, required this.onChanged});

  final double mix;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final side = CantaeTypography.bodySmall.copyWith(color: colors.text2);
    // The slider runs from "Minha voz" (left) to "Coro" (right), so its
    // value is the choir's share.
    final choir = 1 - mix.clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // One row while the three labels fit; with a large font on a narrow
        // phone they stack instead of overflowing (UI_GUIDELINES §2.1).
        ExcludeSemantics(
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.center,
            spacing: CantaeSpacing.space2,
            children: [
              Text(context.l10n.mixMyVoice, style: side),
              Text(
                mixLabelText(context.l10n, RoomMixPlan.label(mix)),
                textAlign: TextAlign.center,
                style: CantaeTypography.label.copyWith(color: colors.text),
              ),
              Text(context.l10n.mixChoir, style: side),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: context.l10n.mixSliderLabel,
            child: SizedBox(
              height: CantaeSpacing.minTouchTarget,
              child: Slider(
                value: choir,
                activeColor: colors.accent,
                inactiveColor: colors.fillMuted,
                semanticFormatterCallback: (v) =>
                    mixLabelText(context.l10n, RoomMixPlan.label(1 - v)),
                onChanged: (v) => onChanged(1 - v),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
