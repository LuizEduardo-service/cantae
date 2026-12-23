import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../providers/join_room_notifier.dart';
import '../../providers/room_browser_notifier.dart';
import '../../providers/room_providers.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/room_tile.dart';
import '../../widgets/status_pill.dart';

/// The Ensaiar tab (UI_SPEC §6.2c, NAV-08..13): the rooms on this Wi‑Fi and
/// the way into one: "Entrar com código" or "Criar sala". The search runs
/// only while the tab shows: the tab's [TickerMode] is off when another tab
/// or a screen covers it.
class RehearseScreen extends ConsumerStatefulWidget {
  const RehearseScreen({super.key});

  @override
  ConsumerState<RehearseScreen> createState() => _RehearseScreenState();
}

class _RehearseScreenState extends ConsumerState<RehearseScreen> {
  ValueListenable<TickerModeData>? _visible;

  RoomBrowserNotifier get _browser => ref.read(roomBrowserProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Keeps the auto-dispose browser alive before the first build watches it,
    // so the search started below is the one the screen shows.
    ref.listenManual(roomBrowserProvider, (_, __) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.getValuesNotifier(context);
    if (identical(visible, _visible)) return;
    _visible?.removeListener(_onVisibility);
    _visible = visible..addListener(_onVisibility);
    _onVisibility();
  }

  void _onVisibility() {
    if (_visible!.value.enabled) {
      _browser.start();
    } else {
      _browser.stop();
    }
  }

  @override
  void dispose() {
    _visible?.removeListener(_onVisibility);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final state = ref.watch(roomBrowserProvider);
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
          Wrap(
            spacing: CantaeSpacing.space2,
            runSpacing: CantaeSpacing.space2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                container: true,
                header: true,
                child: Text(
                  l10n.roomsOnWifi,
                  style: CantaeTypography.caption.copyWith(color: colors.text2),
                ),
              ),
              if (state.phase == JoinPhase.searching)
                StatusPill(label: l10n.searchingRooms),
            ],
          ),
          const SizedBox(height: CantaeSpacing.space3),
          for (final room in state.rooms)
            Padding(
              padding: const EdgeInsets.only(bottom: CantaeSpacing.space2),
              child: RoomTile(
                masterName: room.masterName,
                songName: room.songName,
                onTap: () => context.goNamed('room-join',
                    queryParameters: {'room': room.id.value}),
              ),
            ),
          if (state.phase != JoinPhase.searching) ...[
            _Problem(phase: state.phase, onSearchAgain: _browser.start),
            const SizedBox(height: CantaeSpacing.space3),
          ],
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

/// "Nenhuma sala neste Wi‑Fi" or "Sem acesso à rede local", as in Entrar em
/// sala (UI_SPEC §6.8).
class _Problem extends ConsumerWidget {
  const _Problem({required this.phase, required this.onSearchAgain});

  final JoinPhase phase;
  final VoidCallback onSearchAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    void openSettings() => ref.read(systemSettingsProvider).openAppSettings();
    if (phase == JoinPhase.permissionDenied) {
      return InlineBanner(
        variant: InlineBannerVariant.error,
        title: l10n.noLocalNetworkTitle,
        message: l10n.noLocalNetworkMessage,
        actionLabel: l10n.openSettings,
        onAction: openSettings,
      );
    }
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    return InlineBanner(
      variant: InlineBannerVariant.warning,
      title: l10n.noRoomsTitle,
      message: isIos ? l10n.noRoomsMessageIos : l10n.noRoomsMessage,
      actionLabel: l10n.searchAgain,
      onAction: onSearchAgain,
      secondaryActionLabel: isIos ? l10n.openSettings : null,
      onSecondaryAction: isIos ? openSettings : null,
    );
  }
}
