import 'dart:math';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// A track's sound switch in `TrackAlignRow` and `MixTrackRow`: speaker + "Ouvir" while it
/// plays, speaker off + "Mudo" while muted (COMPONENTS.md). Its width is
/// the wider of both labels, so toggling never moves the row.
class ListenToggle extends StatelessWidget {
  const ListenToggle({
    super.key,
    required this.naipeName,
    required this.listening,
    required this.onTap,
  });

  /// Read in the switch label, "Som de {naipeName}".
  final String naipeName;
  final bool listening;
  final VoidCallback onTap;

  static const double _padding = CantaeSpacing.space3;

  /// The fixed width: the wider of "Ouvir" and "Mudo" at the current text
  /// scale, so the row can lay itself out around it.
  static double widthOf(BuildContext context) {
    final l10n = context.l10n;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double labelWidth(String text) => (TextPainter(
          text: TextSpan(text: text, style: CantaeTypography.label),
          textScaler: scaler,
          textDirection: direction,
          maxLines: 1,
        )..layout())
            .width;
    return 2 * _padding +
        CantaeSpacing.buttonIcon +
        CantaeSpacing.space1 +
        max(labelWidth(l10n.listen), labelWidth(l10n.mute)).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final foreground = listening ? colors.onAccentSoft : colors.text2;

    return Semantics(
      toggled: listening,
      label: l10n.soundOf(naipeName),
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: widthOf(context),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusXs),
            child: Ink(
              decoration: BoxDecoration(
                color: listening ? colors.accentSoft : colors.fillSecondary,
                borderRadius: BorderRadius.circular(CantaeRadii.radiusXs),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    minHeight: CantaeSpacing.minTouchTarget),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      listening
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      size: CantaeSpacing.buttonIcon,
                      color: foreground,
                    ),
                    const SizedBox(width: CantaeSpacing.space1),
                    Text(
                      listening ? l10n.listen : l10n.mute,
                      maxLines: 1,
                      style: CantaeTypography.label.copyWith(color: foreground),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
