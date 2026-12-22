import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/custom_naipe.dart';
import '../../../domain/studio/studio_draft.dart';
import '../../../domain/studio/time_code.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/segment_row.dart';

/// The extraction result (STU-41..46): created tracks and failed segments
/// with target and duration, the source choice while it is open and at
/// least one track was created, "Nenhuma faixa foi criada." with "Tentar de
/// novo" otherwise, and "Alinhar entradas" as the only primary action.
class StudioResultView extends StatelessWidget {
  const StudioResultView({
    super.key,
    required this.created,
    required this.failed,
    required this.customNaipes,
    required this.sourceKept,
    required this.onAlign,
    required this.onDeleteSource,
    required this.onKeepSource,
    required this.onRetry,
  });

  final List<StudioSegment> created;
  final List<StudioSegment> failed;
  final List<CustomNaipe> customNaipes;

  /// Null until "Apagar arquivo-fonte" or "Guardar para recortar depois".
  final bool? sourceKept;
  final VoidCallback onAlign;
  final VoidCallback onDeleteSource;
  final VoidCallback onKeepSource;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    TextStyle heading() =>
        CantaeTypography.caption.copyWith(color: colors.text2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              const SizedBox(height: CantaeSpacing.space4),
              if (created.isEmpty) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.l10n.noTrackCreated,
                    style:
                        CantaeTypography.listTitle.copyWith(color: colors.text),
                  ),
                ),
                const SizedBox(height: CantaeSpacing.space3),
                SecondaryButton(
                  label: context.l10n.tryAgain,
                  onPressed: onRetry,
                ),
              ] else ...[
                Text(context.l10n.tracksCreated, style: heading()),
                const SizedBox(height: CantaeSpacing.space2),
                for (final s in created) _Row(s, customNaipes),
              ],
              if (failed.isNotEmpty) ...[
                const SizedBox(height: CantaeSpacing.space6),
                Text(context.l10n.segmentsFailed, style: heading()),
                const SizedBox(height: CantaeSpacing.space2),
                for (final s in failed) _Row(s, customNaipes),
              ],
              if (created.isNotEmpty && sourceKept == null) ...[
                const SizedBox(height: CantaeSpacing.space6),
                Text(
                  context.l10n.sourceFileQuestion,
                  style:
                      CantaeTypography.listTitle.copyWith(color: colors.text),
                ),
                const SizedBox(height: CantaeSpacing.space3),
                SecondaryButton(
                  label: context.l10n.keepSourceForLater,
                  onPressed: onKeepSource,
                ),
                const SizedBox(height: CantaeSpacing.space2),
                DestructiveButton(
                  label: context.l10n.deleteSourceFile,
                  onPressed: onDeleteSource,
                ),
              ],
              const SizedBox(height: CantaeSpacing.space4),
            ],
          ),
        ),
        PrimaryButton(label: context.l10n.alignEntries, onPressed: onAlign),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.segment, this.customNaipes);

  final StudioSegment segment;
  final List<CustomNaipe> customNaipes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final target =
        describeSegmentTarget(context.l10n, segment.target, customNaipes);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space2),
      child: Row(
        children: [
          SegmentTargetBadge(
            target: segment.target,
            customNaipes: customNaipes,
          ),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: Text(
              target.name,
              style: CantaeTypography.body.copyWith(color: colors.text),
            ),
          ),
          Text(
            TimeCode.format(segment.endMs - segment.startMs),
            style: CantaeTypography.mono.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }
}
