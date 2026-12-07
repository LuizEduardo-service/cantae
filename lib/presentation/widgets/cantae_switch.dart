import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// A labelled switch (COMPONENTS.md `CantaeSwitch`): a 52 × 32 track in
/// `accent` (on) or `switchOff` (off) with a white thumb, in a row at least
/// 44 dp high. The whole row toggles; screen readers hear the label and the
/// on/off state as one item.
class CantaeSwitch extends StatelessWidget {
  const CantaeSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  static const Key trackKey = ValueKey('cantae-switch-track');
  static const Key thumbKey = ValueKey('cantae-switch-thumb');

  static const double _trackWidth = 52;
  static const double _trackHeight = 32;
  static const double _thumb = 26;
  static const double _inset = (_trackHeight - _thumb) / 2;

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    void toggle() => onChanged(!value);

    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      onTap: toggle,
      child: GestureDetector(
        onTap: toggle,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CantaeSpacing.minTouchTarget,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CantaeTypography.body.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space3),
              AnimatedContainer(
                key: trackKey,
                duration: duration,
                curve: Curves.easeOut,
                width: _trackWidth,
                height: _trackHeight,
                padding: const EdgeInsets.all(_inset),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: value ? colors.accent : colors.switchOff,
                  borderRadius: BorderRadius.circular(
                    CantaeRadii.radiusPill(_trackHeight),
                  ),
                ),
                child: Container(
                  key: thumbKey,
                  width: _thumb,
                  height: _thumb,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    // DESIGN_SYSTEM §6: the thumb's one allowed shadow.
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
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
