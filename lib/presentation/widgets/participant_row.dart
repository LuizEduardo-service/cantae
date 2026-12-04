import 'package:flutter/material.dart';

import '../../domain/entities/naipe.dart';
import '../../domain/rehearsal_room/room_access_rules.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';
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
  })  : visitor = false,
        audio = AudioAccess.granted,
        onGrantAudio = null,
        onRefuseAudio = null;

  /// A Visitante (VIS-13, VIS-31): the "V" badge and "Visitante · sem
  /// áudio / pediu áudio" while it has no audio, the load state once it
  /// has. With "pediu áudio", "Recusar" and "Liberar áudio" below.
  const ParticipantRow.visitor({
    super.key,
    required this.name,
    required this.state,
    required this.audio,
    this.latencyMs,
    this.weak = false,
    this.onGrantAudio,
    this.onRefuseAudio,
  })  : role = 'Visitante',
        visitor = true,
        naipe = null;

  final String name;
  final String role;
  final ParticipantState state;
  final NaipeKey? naipe;
  final int? latencyMs;
  final bool weak;
  final bool visitor;
  final AudioAccess audio;
  final VoidCallback? onGrantAudio;
  final VoidCallback? onRefuseAudio;

  bool get _asked =>
      state != ParticipantState.offline && audio == AudioAccess.requested;

  // A Visitante playing a song it already had is ready without a grant
  // (VIS-47).
  String get _word => switch (state) {
        ParticipantState.offline => 'sem rede',
        ParticipantState.ready => 'pronto',
        _ when audio == AudioAccess.none => 'sem áudio',
        _ when audio == AudioAccess.requested => 'pediu áudio',
        ParticipantState.loading => 'carregando',
        ParticipantState.failed => 'falha ao carregar',
      };

  String get _semanticsLabel {
    final key = naipe;
    return [
      name,
      if (key != null) key.customName ?? naipeDisplayName(key.naipe),
      role,
      _word,
      if (latencyMs != null) '$latencyMs ms',
      if (weak) 'conexão fraca',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final stateColor = switch (state) {
      ParticipantState.ready => colors.accent,
      _ when audio != AudioAccess.granted => colors.text2,
      ParticipantState.failed => colors.warningInline,
      ParticipantState.loading || ParticipantState.offline => colors.text2,
    };
    final latency = latencyMs;

    final row = Semantics(
      container: true,
      label: _semanticsLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(minHeight: CantaeSpacing.minTouchTarget),
        child: Row(
          children: [
            visitor
                ? const VoicePartBadge(variant: VoicePartBadgeVariant.visitor)
                : PersonNaipeBadge(naipe: naipe),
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
                          text: _word,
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
    if (!_asked) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        const SizedBox(height: CantaeSpacing.space2),
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                child: TonalButton(
                  label: 'Recusar',
                  semanticLabel: 'Recusar áudio para $name',
                  onPressed: onRefuseAudio,
                ),
              ),
            ),
            const SizedBox(width: CantaeSpacing.space2),
            Expanded(
              child: Semantics(
                container: true,
                child: TonalButton(
                  label: 'Liberar áudio',
                  semanticLabel: 'Liberar áudio para $name',
                  positive: true,
                  onPressed: onGrantAudio,
                ),
              ),
            ),
          ],
        ),
      ],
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
