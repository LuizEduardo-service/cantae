import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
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
  })  : role = null,
        visitor = true,
        naipe = null;

  final String name;

  /// The role shown; `null` reads "Visitante".
  final String? role;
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
  String _word(AppLocalizations l10n) => switch (state) {
        ParticipantState.offline => l10n.participantOffline,
        ParticipantState.ready => l10n.participantReady,
        _ when audio == AudioAccess.none => l10n.participantNoAudio,
        _ when audio == AudioAccess.requested => l10n.participantAskedAudio,
        ParticipantState.loading => l10n.participantLoading,
        ParticipantState.failed => l10n.participantFailed,
      };

  String _semanticsLabel(AppLocalizations l10n) {
    final key = naipe;
    final latency = latencyMs;
    return [
      name,
      if (key != null) key.customName ?? naipeDisplayName(l10n, key.naipe),
      role ?? l10n.roleVisitor,
      _word(l10n),
      if (latency != null) l10n.latencyMs(latency),
      if (weak) l10n.connectionWeak,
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
      label: _semanticsLabel(context.l10n),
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
                        TextSpan(
                            text: '${role ?? context.l10n.roleVisitor} · '),
                        TextSpan(
                          text: _word(context.l10n),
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
                context.l10n.latencyMs(latency),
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
                  label: context.l10n.reject,
                  semanticLabel: context.l10n.refuseAudioFor(name),
                  onPressed: onRefuseAudio,
                ),
              ),
            ),
            const SizedBox(width: CantaeSpacing.space2),
            Expanded(
              child: Semantics(
                container: true,
                child: TonalButton(
                  label: context.l10n.grantAudio,
                  semanticLabel: context.l10n.grantAudioFor(name),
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
