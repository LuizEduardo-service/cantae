import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'naipe_labels.dart';
import 'segmented_control.dart';
import 'voice_part_badge.dart';

/// The naipe a person sings in a room (COMPONENTS.md `NaipeSelector`): a
/// [SegmentedControl] with only the song's naipes and none chosen until the
/// person picks one (REH-29/30). The names show when they all fit; on a
/// narrow screen or a large font each segment shows its letter and the
/// screen reader still says the full name.
class NaipeSelector extends StatelessWidget {
  const NaipeSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// Horizontal room a name needs inside its segment.
  static const double _segmentPadding = CantaeSpacing.space2 * 2;

  /// The [SegmentedControl] track padding, on both sides.
  static const double _trackPadding = SegmentedControl.trackPadding * 2;

  final List<NaipeKey> options;
  final NaipeKey? selected;
  final ValueChanged<NaipeKey> onChanged;

  static String nameOf(AppLocalizations l10n, NaipeKey key) =>
      naipeKeyName(l10n, key);

  /// The badge letter (S, Mz, C, T, Br, B) or the custom naipe's initial
  /// (NAI-04).
  static String _letterOf(AppLocalizations l10n, NaipeKey key) =>
      key.customName == null
          ? '${VoicePartBadge.letterOf(voicePartForNaipe(key.naipe))}'
              '${key.division ?? ''}'
          : nameOf(l10n, key).trim().characters.first.toUpperCase();

  bool _namesFit(BuildContext context, double width) {
    if (options.isEmpty) return true;
    final segment = (width - _trackPadding) / options.length - _segmentPadding;
    final scaler = MediaQuery.textScalerOf(context);
    for (final key in options) {
      final painter = TextPainter(
        text: TextSpan(
            text: nameOf(context.l10n, key), style: CantaeTypography.label),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= segment;
      painter.dispose();
      if (!fits) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final names = _namesFit(context, constraints.maxWidth);
        return SegmentedControl<NaipeKey?>(
          options: [
            for (final key in options)
              SegmentedOption(
                label: names
                    ? nameOf(context.l10n, key)
                    : _letterOf(context.l10n, key),
                value: key,
                semanticLabel: names ? null : nameOf(context.l10n, key),
              ),
          ],
          selected: selected,
          onChanged: (key) {
            if (key != null) onChanged(key);
          },
        );
      },
    );
  }
}
