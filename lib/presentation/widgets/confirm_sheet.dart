import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';

/// Bottom sheet for irreversible/destructive confirmations, per
/// `docs/design/COMPONENTS.md`'s `ConfirmSheet`. `steps: 2` requires
/// [ConfirmSheet.show]'s `typedConfirmation` and gates the final action
/// behind a case-insensitive match (`UI_GUIDELINES.md` §11), or an exact
/// one with `caseSensitive`. A one-step sheet may also ask for the word.
/// The field is labelled "Digite <palavra>"; the sheet scrolls and stays
/// above the keyboard.
class ConfirmSheet {
  const ConfirmSheet._();

  /// Opens the sheet. Resolves to `true` only if the user reaches and
  /// confirms the final (destructive) step; `false` on any cancel/dismiss.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String safeLabel,
    required String destructiveLabel,
    int steps = 1,
    String? typedConfirmation,
    bool caseSensitive = false,
  }) async {
    assert(steps == 1 || steps == 2,
        'ConfirmSheet supports 1 or 2 steps'); // l10n-ignore
    assert(
      steps != 2 || typedConfirmation != null,
      'steps: 2 requires typedConfirmation', // l10n-ignore
    );

    final colors = Theme.of(context).extension<CantaeColors>()!;
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: colors.scrim,
      builder: (context) => _ConfirmSheetBody(
        title: title,
        message: message,
        safeLabel: safeLabel,
        destructiveLabel: destructiveLabel,
        steps: steps,
        typedConfirmation: typedConfirmation,
        caseSensitive: caseSensitive,
      ),
    );
    return result ?? false;
  }
}

class _ConfirmSheetBody extends StatefulWidget {
  const _ConfirmSheetBody({
    required this.title,
    required this.message,
    required this.safeLabel,
    required this.destructiveLabel,
    required this.steps,
    required this.typedConfirmation,
    required this.caseSensitive,
  });

  final String title;
  final String message;
  final String safeLabel;
  final String destructiveLabel;
  final int steps;
  final String? typedConfirmation;
  final bool caseSensitive;

  @override
  State<_ConfirmSheetBody> createState() => _ConfirmSheetBodyState();
}

class _ConfirmSheetBodyState extends State<_ConfirmSheetBody> {
  int _step = 1;
  String _typedText = '';

  bool get _onFinalStep => _step == widget.steps;

  bool get _finalActionEnabled {
    if (!_onFinalStep) return true;
    final expected = widget.typedConfirmation;
    if (expected == null) return true;
    if (widget.caseSensitive) return _typedText == expected;
    return _typedText.toLowerCase() == expected.toLowerCase();
  }

  void _onDestructiveTap() {
    if (_onFinalStep) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(CantaeRadii.radiusSheet),
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(CantaeSpacing.space5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // UI_SPEC: títulos até 1,6×; past it "confirmação" does not
                // fit 320 dp at 200 % (DESIGN_SYSTEM §3, tetos de escala).
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: CantaeTypography.titleMaxScale,
                  child: Text(
                    widget.title,
                    style: CantaeTypography.titleSheet.copyWith(
                      color: colors.text,
                    ),
                  ),
                ),
                const SizedBox(height: CantaeSpacing.space2),
                Text(
                  widget.message,
                  style: CantaeTypography.body.copyWith(color: colors.textBody),
                ),
                if (_onFinalStep && widget.typedConfirmation != null) ...[
                  const SizedBox(height: CantaeSpacing.space4),
                  TextField(
                    autofocus: true,
                    onChanged: (value) => setState(() => _typedText = value),
                    style: CantaeTypography.body.copyWith(color: colors.text),
                    decoration: InputDecoration(
                      labelText: context.l10n
                          .confirmTypeHint(widget.typedConfirmation!),
                      labelStyle:
                          CantaeTypography.body.copyWith(color: colors.text2),
                      filled: true,
                      fillColor: colors.fillField,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          CantaeRadii.radiusMd,
                        ),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: CantaeSpacing.space5),
                DestructiveButton(
                  label: widget.destructiveLabel,
                  variant: DestructiveButtonVariant.solid,
                  onPressed: _finalActionEnabled ? _onDestructiveTap : null,
                ),
                const SizedBox(height: CantaeSpacing.space2),
                SecondaryButton(
                  label: widget.safeLabel,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
