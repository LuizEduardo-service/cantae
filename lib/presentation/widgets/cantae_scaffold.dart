import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// Base screen shell: top row (left/right slots), optional title on its own
/// line, scrollable body, optional fixed footer. Shrinks above the keyboard
/// and centers at `maxContentWidth`. See `docs/design/COMPONENTS.md`'s
/// `CantaeScaffold`.
class CantaeScaffold extends StatelessWidget {
  const CantaeScaffold({
    super.key,
    this.topLeft,
    this.topRight,
    this.title,
    required this.body,
    this.footer,
  });

  /// Display tokens may have a ceiling (UI_GUIDELINES §2.1): 32 × 1.375 = 44.
  static const double _titleMaxScale = 1.375;

  /// Widget shown at the left of the top row (e.g. a back `NavPill`).
  final Widget? topLeft;

  /// Widget shown at the right of the top row (e.g. an action `NavPill`).
  final Widget? topRight;

  /// Screen title in `titlePage`, on its own line below the top row.
  final String? title;

  /// The screen's main (scrollable) content.
  final Widget body;

  /// Optional fixed footer, rendered below the body with its own padding.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    const side = EdgeInsets.symmetric(horizontal: CantaeSpacing.space5);

    return Scaffold(
      backgroundColor: colors.bg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: CantaeSpacing.maxContentWidth,
            ),
            child: SizedBox.expand(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (topLeft != null || topRight != null)
                    Padding(
                      padding: side.copyWith(top: CantaeSpacing.space3),
                      child: _TopRow(left: topLeft, right: topRight),
                    ),
                  if (title != null)
                    Padding(
                      padding: side.copyWith(top: CantaeSpacing.space3),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: _titleMaxScale,
                        child: Semantics(
                          header: true,
                          child: Text(
                            title!,
                            style: CantaeTypography.titlePage
                                .copyWith(color: colors.text),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Padding(padding: side, child: body),
                  ),
                  if (footer != null)
                    Padding(
                      padding: side.copyWith(
                        top: CantaeSpacing.space3,
                        bottom: CantaeSpacing.safeBottom,
                      ),
                      child: footer,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Left and right keep their natural width, one at each end; when both do
/// not fit (large font, narrow phone), the right side moves to its own line
/// instead of squeezing either (UI_GUIDELINES §2.1).
class _TopRow extends StatelessWidget {
  const _TopRow({this.left, this.right});

  final Widget? left;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    if (left == null) {
      return Align(alignment: AlignmentDirectional.centerEnd, child: right);
    }
    if (right == null) {
      return Align(alignment: AlignmentDirectional.centerStart, child: left);
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: CantaeSpacing.space2,
      runSpacing: CantaeSpacing.space2,
      children: [left!, right!],
    );
  }
}
