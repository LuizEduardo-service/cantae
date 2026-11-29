import 'package:flutter/material.dart';

import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// The words for a [MixLabel] (REH-32).
String mixLabelText(MixLabel label) => switch (label) {
      MixLabel.moreYou => 'mais você',
      MixLabel.even => 'meio a meio',
      MixLabel.moreChoir => 'mais coro',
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
        ExcludeSemantics(
          child: Row(
            children: [
              Text('Minha voz', style: side),
              Expanded(
                child: Text(
                  mixLabelText(RoomMixPlan.label(mix)),
                  textAlign: TextAlign.center,
                  style: CantaeTypography.label.copyWith(color: colors.text),
                ),
              ),
              Text('Coro', style: side),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: 'Minha voz e coro',
            child: SizedBox(
              height: CantaeSpacing.minTouchTarget,
              child: Slider(
                value: choir,
                activeColor: colors.accent,
                inactiveColor: colors.fillMuted,
                semanticFormatterCallback: (v) =>
                    mixLabelText(RoomMixPlan.label(1 - v)),
                onChanged: (v) => onChanged(1 - v),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
