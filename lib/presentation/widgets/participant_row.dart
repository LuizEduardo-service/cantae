import 'package:flutter/material.dart';

import '../../domain/entities/naipe.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'naipe_labels.dart';
import 'voice_part_badge.dart';

/// Where a person in the room is with the song.
enum ParticipantState { loading, ready, failed, offline }

/// A person in the master room (COMPONENTS.md `ParticipantRow`): naipe badge
/// (neutral without a naipe), name, "papel · estado" and the latency in
/// mono on the right, in `warningInline` 600 when the connection is weak.
/// One item for the screen reader.
class ParticipantRow extends StatelessWidget {
  const ParticipantRow({
    super.key,
    required this.name,
    required this.role,
    required this.state,
    this.naipe,
    this.latencyMs,
    this.weak = false,
  });

  final String name;
  final String role;
  final ParticipantState state;
  final NaipeKey? naipe;
  final int? latencyMs;
  final bool weak;

  static String _word(ParticipantState state) => switch (state) {
        ParticipantState.loading => 'carregando',
        ParticipantState.ready => 'pronto',
        ParticipantState.failed => 'falha ao carregar',
        ParticipantState.offline => 'sem rede',
      };

  String get _semanticsLabel {
    final key = naipe;
    return [
      name,
      if (key != null) key.customName ?? naipeDisplayName(key.naipe),
      role,
      _word(state),
      if (latencyMs != null) '$latencyMs ms',
      if (weak) 'conexão fraca',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final stateColor = switch (state) {
      ParticipantState.ready => colors.accent,
      ParticipantState.failed => colors.warningInline,
      ParticipantState.loading || ParticipantState.offline => colors.text2,
    };
    final latency = latencyMs;

    return Semantics(
      container: true,
      label: _semanticsLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(minHeight: CantaeSpacing.minTouchTarget),
        child: Row(
          children: [
            PersonNaipeBadge(naipe: naipe),
            const SizedBox(width: CantaeSpacing.space3),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        CantaeTypography.listTitle.copyWith(color: colors.text),
                  ),
                  Text.rich(
                    TextSpan(
                      style: CantaeTypography.bodySmall
                          .copyWith(color: colors.text2),
                      children: [
                        TextSpan(text: '$role · '),
                        TextSpan(
                          text: _word(state),
                          style: TextStyle(color: stateColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (latency != null) ...[
              const SizedBox(width: CantaeSpacing.space3),
              Text(
                '$latency ms',
                style: weak
                    ? CantaeTypography.mono.copyWith(
                        color: colors.warningInline,
                        fontWeight: FontWeight.w600,
                      )
                    : CantaeTypography.mono.copyWith(color: colors.text2),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A person's chosen naipe, neutral (dashed) without one; also used by
/// the "Passar mestre" sheet.
class PersonNaipeBadge extends StatelessWidget {
  const PersonNaipeBadge({super.key, required this.naipe});

  final NaipeKey? naipe;

  @override
  Widget build(BuildContext context) {
    final key = naipe;
    final custom = key?.customName;
    if (key == null) {
      return const VoicePartBadge(
        variant: VoicePartBadgeVariant.missing,
        part: VoicePart.semFaixa,
      );
    }
    if (key.naipe == Naipe.custom && custom != null) {
      return VoicePartBadge(
        variant: VoicePartBadgeVariant.custom,
        glyph: custom.trim().characters.first.toUpperCase(),
      );
    }
    return NaipeBadge(naipe: key.naipe);
  }
}
