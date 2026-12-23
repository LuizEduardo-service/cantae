import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'mono_numbers_text.dart';

/// Pill buttons sharing one file — cohesive, differing only in color/role.
/// Each has a minimum height and grows when its label wraps with a large
/// font. See `docs/design/COMPONENTS.md`'s `PrimaryButton`.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    this.minHeight = _height,
  });

  static const double _height = 54;

  final String label;
  final VoidCallback? onPressed;

  /// Shown before the label; the screen reader reads only the label.
  final IconData? icon;

  /// At least this tall (56 dp in a room footer).
  final double minHeight;

  /// Shows an indicator alongside the label and blocks further taps.
  final bool loading;

  bool get _disabled => onPressed == null || loading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = CantaeRadii.radiusPill(minHeight);
    final isPlainDisabled = onPressed == null && !loading;
    final background = isPlainDisabled ? colors.fillField : colors.accent;
    final foreground = isPlainDisabled ? colors.text2 : colors.onAccent;

    return Semantics(
      button: true,
      enabled: !_disabled,
      label: label,
      // The label is read once: the visible Text does not merge into it.
      excludeSemantics: true,
      onTap: _disabled ? null : onPressed,
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: _disabled ? null : onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: _PillContent(
              minHeight: minHeight,
              child: loading
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: foreground,
                          ),
                        ),
                        const SizedBox(width: CantaeSpacing.space2),
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: CantaeTypography.label.copyWith(
                              color: foreground,
                            ),
                          ),
                        ),
                      ],
                    )
                  : _IconLabel(
                      icon: icon,
                      color: foreground,
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: CantaeTypography.label.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// See `docs/design/COMPONENTS.md`'s `SecondaryButton`.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, this.onPressed});

  static const double _height = 54;

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = CantaeRadii.radiusPill(_height);

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: colors.fillSecondary,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: _PillContent(
              minHeight: _height,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: CantaeTypography.label.copyWith(color: colors.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary action inside a card or beside a primary button (e.g. the
/// loop actions in Modo solo). Neutral (`fillOnSurface`) or [positive]
/// (`accentSoft`), at least `minTouchTarget` tall. See `COMPONENTS.md`'s
/// `TonalButton`.
class TonalButton extends StatelessWidget {
  const TonalButton({
    super.key,
    required this.label,
    this.onPressed,
    this.positive = false,
    this.semanticLabel,
    this.monoNumbers = false,
    this.icon,
    this.minHeight = _height,
  });

  static const double _height = CantaeSpacing.minTouchTarget;

  /// Shown before the label; the screen reader reads only the label.
  final IconData? icon;

  /// At least this tall (56 dp in a room footer).
  final double minHeight;

  final String label;
  final VoidCallback? onPressed;
  final bool positive;

  /// Read instead of [label] when the visible text needs context, e.g.
  /// "Aprovar Marina" for a button showing "Aprovar".
  final String? semanticLabel;

  /// Sets the label's numbers in Geist Mono ("Metrônomo ♩ 72").
  final bool monoNumbers;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = CantaeRadii.radiusPill(minHeight);
    final enabled = onPressed != null;
    final Color fill;
    final Color textColor;
    if (!enabled) {
      fill = colors.fillField;
      textColor = colors.textDisabled;
    } else if (positive) {
      fill = colors.accentSoft;
      textColor = colors.onAccentSoft;
    } else {
      fill = colors.fillOnSurface;
      textColor = colors.text;
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onPressed,
      // At least minTouchTarget; a label that wraps with a large font grows the
      // button instead of spilling out of it.
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: _PillContent(
              minHeight: minHeight,
              child: _IconLabel(
                icon: icon,
                color: textColor,
                child: monoNumbers
                    ? MonoNumbersText(
                        label,
                        textAlign: TextAlign.center,
                        style:
                            CantaeTypography.label.copyWith(color: textColor),
                      )
                    : Text(
                        label,
                        textAlign: TextAlign.center,
                        style:
                            CantaeTypography.label.copyWith(color: textColor),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `tonal` starts a destructive flow (e.g. "Apagar desta música"); `solid`
/// confirms it (e.g. "Apagar definitivamente"). See `COMPONENTS.md`'s
/// `DestructiveButton`.
enum DestructiveButtonVariant { tonal, solid }

/// See `docs/design/COMPONENTS.md`'s `DestructiveButton`.
class DestructiveButton extends StatelessWidget {
  const DestructiveButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = DestructiveButtonVariant.tonal,
  });

  static const double _height = 54;

  final String label;
  final VoidCallback? onPressed;
  final DestructiveButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = CantaeRadii.radiusPill(_height);
    final isDisabled = onPressed == null;
    final background = isDisabled
        ? colors.fillField
        : (variant == DestructiveButtonVariant.tonal
            ? colors.dangerBg
            : colors.dangerSolid);
    final foreground = isDisabled
        ? colors.text2
        : (variant == DestructiveButtonVariant.tonal
            ? colors.onDanger
            : Colors.white);

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: _PillContent(
              minHeight: _height,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: CantaeTypography.label.copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The label, after [icon] when there is one. The button's own semantics
/// already exclude both, so the icon is never read.
class _IconLabel extends StatelessWidget {
  const _IconLabel(
      {required this.icon, required this.color, required this.child});

  final IconData? icon;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    if (icon == null) return child;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: CantaeSpacing.buttonIcon, color: color),
        const SizedBox(width: CantaeSpacing.space2),
        Flexible(child: child),
      ],
    );
  }
}

/// Centered pill content with a minimum height; a label that wraps grows the
/// pill instead of being cut.
class _PillContent extends StatelessWidget {
  const _PillContent({required this.minHeight, required this.child});

  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CantaeSpacing.space3,
          vertical: CantaeSpacing.space1,
        ),
        child: Center(heightFactor: 1, child: child),
      ),
    );
  }
}
