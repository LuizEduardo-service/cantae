import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// `docs/design/COMPONENTS.md`'s `InlineBanner`: card with raio 16, padding
/// 14–16, title 17/700, body 15, optional tonal action in the banner's own
/// text color.
enum InlineBannerVariant { info, success, warning, error }

class InlineBanner extends StatelessWidget {
  const InlineBanner({
    super.key,
    required this.variant,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final InlineBannerVariant variant;
  final String title;

  /// Optional: some warnings are only a title ("A sala fecha em 5 min sem
  /// atividade").
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A second action beside the first ("Retomar corte" · "Descartar").
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final (background, onColor) = switch (variant) {
      InlineBannerVariant.info => (colors.surface, colors.text),
      InlineBannerVariant.success => (colors.accentSoft, colors.onAccentSoft),
      InlineBannerVariant.warning => (colors.warningBg, colors.onWarning),
      InlineBannerVariant.error => (colors.dangerBg, colors.onDanger),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CantaeSpacing.space4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              style: CantaeTypography.listTitle.copyWith(color: onColor)),
          if (message != null) ...[
            const SizedBox(height: CantaeSpacing.space1),
            Text(message!,
                style: CantaeTypography.bodySmall.copyWith(color: onColor)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: CantaeSpacing.space3),
            Wrap(
              spacing: CantaeSpacing.space5,
              children: [
                _action(actionLabel!, onAction!, onColor),
                if (secondaryActionLabel != null && onSecondaryAction != null)
                  _action(secondaryActionLabel!, onSecondaryAction!, onColor),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _action(String label, VoidCallback onTap, Color color) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          // The text line alone is 21 dp tall: the tap area grows to the
          // 44 dp minimum, the text stays on the left.
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: CantaeSpacing.minTouchTarget,
              minHeight: CantaeSpacing.minTouchTarget,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: CantaeTypography.label.copyWith(color: color),
              ),
            ),
          ),
        ),
      );
}
