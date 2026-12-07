import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import '../theme/voice_part_colors.dart';

/// A radio in a card (COMPONENTS.md `ChoiceTile`): `surface`, at least 56 dp
/// high, 2 px `accent` border and a filled ring when selected. With a
/// [voicePart] it shows the naipe's color dot before the name, never the
/// color alone. Tapping the selected tile clears it (PRF-44): [onChanged]
/// gets the new selected state. A [destructive] option ("Substituir a
/// minha") has its label in `onDanger` and its selection in `dangerSolid`.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.voicePart,
    this.destructive = false,
  });

  static const double _minHeight = 56;
  static const double _border = 2;
  static const double _dot = 12;
  static const double _ring = 20;
  static const double _ringOn = 6;

  final String label;
  final bool selected;
  final ValueChanged<bool> onChanged;
  final VoicePart? voicePart;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<CantaeColors>()!;
    final part = voicePart;
    final mark = destructive ? colors.dangerSolid : colors.accent;
    void toggle() => onChanged(!selected);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: label,
      excludeSemantics: true,
      onTap: toggle,
      child: GestureDetector(
        onTap: toggle,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: _minHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: CantaeSpacing.space3,
            vertical: CantaeSpacing.space2,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
            border: Border.all(
              color: selected ? mark : colors.surface,
              width: _border,
            ),
          ),
          child: Row(
            children: [
              if (part != null) ...[
                Container(
                  width: _dot,
                  height: _dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        VoicePartColors.of(part, theme.brightness).background,
                  ),
                ),
                const SizedBox(width: CantaeSpacing.space2),
              ],
              Expanded(
                child: Text(
                  label,
                  style: CantaeTypography.body.copyWith(
                    // onDanger, not dangerSolid: AA on surface in both themes.
                    color: destructive ? colors.onDanger : colors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space2),
              Container(
                width: _ring,
                height: _ring,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? mark : colors.textDisabled,
                    width: selected ? _ringOn : _border,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
