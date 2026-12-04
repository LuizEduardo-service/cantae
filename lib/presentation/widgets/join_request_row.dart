import 'package:flutter/material.dart';

import '../../domain/session/participant_session.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';

/// A pending request on the master's screen (COMPONENTS.md
/// `JoinRequestRow`): the name, "Recusar" and "Aprovar". With the room
/// full, "Aprovar" is off and the row says why (ROOM-11, ROOM-14, ROOM-54).
/// Under the name, the role asked for; a Cantor request also offers
/// "Aprovar como visitante" (VIS-08..10).
class JoinRequestRow extends StatelessWidget {
  const JoinRequestRow({
    super.key,
    required this.name,
    required this.onReject,
    required this.onApprove,
    this.memberRole = MemberRole.singer,
    this.onApproveAsVisitor,
    this.roomFull = false,
  });

  final String name;
  final VoidCallback onReject;
  final VoidCallback onApprove;
  final MemberRole memberRole;

  /// Shown only for a Cantor request; a Visitante request is approved as
  /// Visitante by "Aprovar" (VIS-10).
  final VoidCallback? onApproveAsVisitor;
  final bool roomFull;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final asVisitor =
        memberRole == MemberRole.singer ? onApproveAsVisitor : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CantaeTypography.listTitle.copyWith(color: colors.text),
            ),
          ),
          Semantics(
            container: true,
            child: Text(
              memberRole == MemberRole.visitor
                  ? 'quer entrar como Visitante'
                  : 'quer entrar como Cantor',
              style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space2),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  child: TonalButton(
                    label: 'Recusar',
                    semanticLabel: 'Recusar $name',
                    onPressed: onReject,
                  ),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space2),
              Expanded(
                child: Semantics(
                  container: true,
                  child: TonalButton(
                    label: 'Aprovar',
                    semanticLabel: 'Aprovar $name',
                    positive: true,
                    onPressed: roomFull ? null : onApprove,
                  ),
                ),
              ),
            ],
          ),
          if (asVisitor != null) ...[
            const SizedBox(height: CantaeSpacing.space2),
            Semantics(
              container: true,
              child: TonalButton(
                label: 'Aprovar como visitante',
                semanticLabel: 'Aprovar $name como visitante',
                onPressed: roomFull ? null : asVisitor,
              ),
            ),
          ],
          if (roomFull) ...[
            const SizedBox(height: CantaeSpacing.space1),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                'Sala cheia: 8 de 8.',
                style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
