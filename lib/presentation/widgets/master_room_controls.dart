import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';

/// The Sala do Mestre controls row (COMPONENTS.md `MasterRoomControls`):
/// the loop and the metronome, two `TonalButton`s side by side, with why a
/// button is off written above the row (CTL-01, CTL-04, CTL-14, CTL-17).
class MasterRoomControls extends StatelessWidget {
  const MasterRoomControls({
    super.key,
    required this.loopLabel,
    required this.metronomeLabel,
    this.loopPositive = false,
    this.onLoop,
    this.loopBlockedReason,
    this.metronomeOn = false,
    this.onMetronome,
    this.metronomeBlockedReason,
  });

  /// "Marcar início do loop", "Marcar fim do loop" or "Desligar loop".
  final String loopLabel;

  /// "Desligar loop" shows positive while the loop is on.
  final bool loopPositive;

  /// Null turns the loop button off.
  final VoidCallback? onLoop;
  final String? loopBlockedReason;

  /// "Metrônomo ♩ 72" (the BPM in Geist Mono) or "Metrônomo".
  final String metronomeLabel;

  /// Positive and read as on while the room metronome plays.
  final bool metronomeOn;

  /// Null turns the metronome button off.
  final VoidCallback? onMetronome;
  final String? metronomeBlockedReason;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final reasons = [
      if (loopBlockedReason != null) loopBlockedReason!,
      if (metronomeBlockedReason != null) metronomeBlockedReason!,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final reason in reasons) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              reason,
              textAlign: TextAlign.center,
              style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space2),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TonalButton(
                label: loopLabel,
                positive: loopPositive,
                onPressed: onLoop,
              ),
            ),
            const SizedBox(width: CantaeSpacing.space3),
            Expanded(
              child: Semantics(
                toggled: metronomeOn,
                child: TonalButton(
                  label: metronomeLabel,
                  positive: metronomeOn,
                  monoNumbers: true,
                  onPressed: onMetronome,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
