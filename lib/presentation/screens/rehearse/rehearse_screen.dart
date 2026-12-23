import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';

/// The Ensaiar tab (UI_SPEC §6.2c, NAV-08..10): the rooms on this Wi‑Fi and
/// the way into one: "Entrar com código" or "Criar sala".
class RehearseScreen extends StatelessWidget {
  const RehearseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    return CantaeScaffold(
      title: l10n.rehearseTitle,
      body: ListView(
        padding: const EdgeInsets.only(top: CantaeSpacing.space3),
        children: [
          Text(
            l10n.rehearseIntro,
            style: CantaeTypography.body.copyWith(color: colors.text2),
          ),
          const SizedBox(height: CantaeSpacing.space5),
          Semantics(
            container: true,
            header: true,
            child: Text(
              l10n.roomsOnWifi,
              style: CantaeTypography.caption.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          Text(
            l10n.rehearseRoomHint,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: l10n.joinWithCode,
              onPressed: () => context.goNamed('room-join'),
            ),
          ),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: PrimaryButton(
              label: l10n.createRoom,
              onPressed: () => context.goNamed('room-create'),
            ),
          ),
        ],
      ),
    );
  }
}
