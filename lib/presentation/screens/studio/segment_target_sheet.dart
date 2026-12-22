import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/custom_naipe.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/studio/studio_draft.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/naipe_labels.dart';

/// "Destino do trecho" (STU-14): the standard naipes, the song's custom
/// naipes and "Playback" as radios, with [current] selected. A naipe in
/// `dividedNaipes` is offered as its two divisions instead (DIV-17).
abstract final class SegmentTargetSheet {
  /// Null when the sheet was closed without a choice.
  static Future<SegmentTarget?> show(
    BuildContext context, {
    required SegmentTarget? current,
    required List<CustomNaipe> customNaipes,
    Set<Naipe> dividedNaipes = const {},
  }) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return showModalBottomSheet<SegmentTarget>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: colors.scrim,
      builder: (context) {
        Widget tile(String label, SegmentTarget target, {Naipe? naipe}) =>
            Padding(
              padding: const EdgeInsets.only(bottom: CantaeSpacing.space2),
              child: ChoiceTile(
                label: label,
                voicePart: naipe == null ? null : voicePartForNaipe(naipe),
                selected: target == current,
                onChanged: (_) => Navigator.of(context).pop(target),
              ),
            );
        return DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(CantaeRadii.radiusSheet),
            ),
          ),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.8,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(CantaeSpacing.space5),
                children: [
                  Text(
                    context.l10n.segmentTargetTitle,
                    style: CantaeTypography.titleSheet
                        .copyWith(color: colors.text),
                  ),
                  const SizedBox(height: CantaeSpacing.space3),
                  for (final n in standardNaipes)
                    for (final d in dividedNaipes.contains(n)
                        ? const [1, 2]
                        : const [null])
                      tile(naipeLabel(context.l10n, n, division: d),
                          SegmentTarget.naipe(n, division: d),
                          naipe: n),
                  for (final c in customNaipes)
                    tile(c.name, SegmentTarget.custom(c.id)),
                  tile(context.l10n.trackPlayback,
                      const SegmentTarget.playback()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
