import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';
import 'toast.dart';

/// The room code on Criar sala (COMPONENTS.md `RoomCodeDisplay`): label,
/// the code in `monoLarge`, "Copiar" and one instruction line.
class RoomCodeDisplay extends StatelessWidget {
  const RoomCodeDisplay({
    super.key,
    required this.code,
    this.instruction,
  });

  final String code;

  /// Defaults to the "Mostre este código…" line.
  final String? instruction;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (context.mounted) Toast.show(context, context.l10n.roomCodeCopied);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Container(
      padding: const EdgeInsets.all(CantaeSpacing.space5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: context.l10n.roomCodeSpoken(code.split('').join(' ')),
            excludeSemantics: true,
            child: Column(
              children: [
                Text(
                  context.l10n.roomCodeLabel,
                  style: CantaeTypography.caption.copyWith(color: colors.text2),
                ),
                const SizedBox(height: CantaeSpacing.space2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    code,
                    style:
                        CantaeTypography.monoLarge.copyWith(color: colors.text),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          TonalButton(
            label: context.l10n.copy,
            onPressed: () => _copy(context),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          Text(
            instruction ?? context.l10n.roomCodeInstruction,
            textAlign: TextAlign.center,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }
}
