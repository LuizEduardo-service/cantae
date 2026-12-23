import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/session/ids.dart';
import '../../../domain/session/participant_session.dart' show MemberRole;
import '../../../domain/session/room_entry_rules.dart';
import '../../providers/join_room_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/code_input.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/room_tile.dart';
import '../../widgets/segmented_control.dart';
import '../room/display_name_sheet.dart';

/// Entrar em sala (UI_SPEC §6.8, ROOM-01, ROOM-22..38, ROOM-55..58).
class RoomJoinScreen extends ConsumerStatefulWidget {
  const RoomJoinScreen({super.key, this.initialRoom});

  /// The id of a room tapped on the Ensaiar tab, chosen once it is found.
  final String? initialRoom;

  @override
  ConsumerState<RoomJoinScreen> createState() => _RoomJoinScreenState();
}

class _RoomJoinScreenState extends ConsumerState<RoomJoinScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  bool _named = false;

  /// The cap `CantaeScaffold` puts on page titles (32 × 1.375 = 44).
  static const double _titleMaxScale = 1.375;
  final _cardKey = GlobalKey();

  /// Whether the card was brought above the keyboard since it opened.
  bool _cardShownOverKeyboard = false;

  JoinRoomNotifier get _notifier => ref.read(joinRoomProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askName());
  }

  @override
  void dispose() {
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _askName() async {
    final name = await DisplayNameSheet.ensure(context, ref);
    if (!mounted) return;
    if (name == null) {
      context.pop();
      return;
    }
    setState(() => _named = true);
    final room = widget.initialRoom;
    await _notifier.start(
        displayName: name, select: room == null ? null : RoomId(room));
  }

  void _selectRoom(RoomTileView room) {
    _notifier.selectRoom(room.id);
    _codeFocus.requestFocus();
  }

  void _typeAgain() {
    _notifier.dismissOutcome();
    _code.clear();
    _codeFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(joinRoomProvider, (previous, next) {
      if (next.outcome == JoinOutcome.joined &&
          previous?.outcome != JoinOutcome.joined) {
        context.goNamed('room-member');
      }
      if (_code.text != next.code) _code.text = next.code;
    });
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final state = ref.watch(joinRoomProvider);
    final awaiting = state.phase == JoinPhase.awaiting;
    final selected = state.selectedRoom;
    // With the keyboard open, the footer hides and the code card scrolls
    // into view, so the field and "Entrar" sit above it (ABA-09).
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (!keyboardOpen) {
      _cardShownOverKeyboard = false;
    } else if (_named && !_cardShownOverKeyboard) {
      _cardShownOverKeyboard = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final card = _cardKey.currentContext;
        if (card == null || !card.mounted) return;
        Scrollable.ensureVisible(card,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });
    }

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        // Opened from the Ensaiar tab, where it goes back to (§6.8).
        label: context.l10n.rehearseTitle,
        onTap: () => context.pop(),
      ),
      body: !_named
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(top: CantaeSpacing.space4),
              children: [
                // The title scrolls with the card: fixed, it would leave no
                // room for the code field and "Entrar" at 320 dp and 200 %
                // or above the keyboard. Same cap as CantaeScaffold's title.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: _titleMaxScale,
                  child: Semantics(
                    header: true,
                    child: Text(
                      context.l10n.roomJoinTitle,
                      style: CantaeTypography.titlePage
                          .copyWith(color: colors.text),
                    ),
                  ),
                ),
                const SizedBox(height: CantaeSpacing.space4),
                _CodeCard(
                  key: _cardKey,
                  controller: _code,
                  focusNode: _codeFocus,
                  state: state,
                  hint: selected == null
                      ? context.l10n.roomJoinHint
                      : context.l10n.roomJoinHintMaster(selected.masterName),
                  onChanged: _notifier.setCode,
                  onSubmit: _notifier.submitCode,
                ),
                const SizedBox(height: CantaeSpacing.space4),
                _PhaseBanner(
                  state: state,
                  isIos: defaultTargetPlatform == TargetPlatform.iOS,
                  onSearchAgain: _notifier.searchAgain,
                  onCancel: _notifier.cancelRequest,
                  onDismiss: _notifier.dismissOutcome,
                  onRetry: _notifier.retry,
                  onTypeAgain: _typeAgain,
                  onOpenSettings: _notifier.openSettings,
                ),
                const SizedBox(height: CantaeSpacing.space4),
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    context.l10n.roomsOnWifi,
                    style:
                        CantaeTypography.caption.copyWith(color: colors.text2),
                  ),
                ),
                const SizedBox(height: CantaeSpacing.space2),
                for (final room in state.rooms)
                  Padding(
                    padding:
                        const EdgeInsets.only(bottom: CantaeSpacing.space2),
                    child: RoomTile(
                      masterName: room.masterName,
                      songName: room.songName,
                      selected: awaiting
                          ? state.target?.id == room.id
                          : state.selected == room.id,
                      onTap: awaiting ? null : () => _selectRoom(room),
                    ),
                  ),
              ],
            ),
      footer: !_named || keyboardOpen
          ? null
          : _RoleChoice(
              role: state.memberRole,
              onChanged: awaiting ? null : _notifier.setMemberRole,
            ),
    );
  }
}

/// "Entrar como" (VIS-01, VIS-02, VIS-04): fixed while a request waits.
class _RoleChoice extends StatelessWidget {
  const _RoleChoice({required this.role, required this.onChanged});

  final MemberRole role;
  final ValueChanged<MemberRole>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    // At 320 dp and 200 % the label, the stacked segments and the Visitante
    // sentence are taller than the room left under the top row: the footer
    // stops at a share of the screen and scrolls, segments first (ABA-09).
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * _maxHeightShare,
      ),
      child: SingleChildScrollView(child: _content(colors, context.l10n)),
    );
  }

  static const double _maxHeightShare = 0.5;

  Widget _content(CantaeColors colors, AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.roomJoinAs,
          style: CantaeTypography.caption.copyWith(color: colors.text2),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        SegmentedControl<MemberRole>(
          options: [
            SegmentedOption(
                label: l10n.roomJoinSinger, value: MemberRole.singer),
            SegmentedOption(label: l10n.roleVisitor, value: MemberRole.visitor),
          ],
          selected: role,
          onChanged: onChanged,
        ),
        if (role == MemberRole.visitor) ...[
          const SizedBox(height: CantaeSpacing.space2),
          Text(
            l10n.roomJoinVisitorNote,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.state,
    required this.hint,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final JoinRoomState state;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final awaiting = state.phase == JoinPhase.awaiting;
    return Container(
      padding: const EdgeInsets.all(CantaeSpacing.space4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hint,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          CodeInput(
            controller: controller,
            focusNode: focusNode,
            enabled: !awaiting,
            hasError: state.phase == JoinPhase.codeNotFound,
            onChanged: onChanged,
            onSubmitted: (_) => onSubmit(),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          PrimaryButton(
            label: context.l10n.roomJoinEnter,
            onPressed: state.canSubmit ? onSubmit : null,
          ),
        ],
      ),
    );
  }
}

/// One banner per phase, each with its action (ROOM-24..37, ROOM-57).
class _PhaseBanner extends StatelessWidget {
  const _PhaseBanner({
    required this.state,
    required this.isIos,
    required this.onSearchAgain,
    required this.onCancel,
    required this.onDismiss,
    required this.onRetry,
    required this.onTypeAgain,
    required this.onOpenSettings,
  });

  final JoinRoomState state;
  final bool isIos;
  final VoidCallback onSearchAgain;
  final VoidCallback onCancel;
  final VoidCallback onDismiss;
  final VoidCallback onRetry;
  final VoidCallback onTypeAgain;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final master = state.target?.masterName ?? l10n.roomJoinTheMaster;
    Widget banner(
      InlineBannerVariant variant,
      String title,
      String message,
      String action,
      VoidCallback onAction,
    ) =>
        Semantics(
          container: true,
          liveRegion: true,
          child: InlineBanner(
            variant: variant,
            title: title,
            message: message,
            actionLabel: action,
            onAction: onAction,
          ),
        );

    switch (state.phase) {
      case JoinPhase.searching:
        if (state.rooms.isNotEmpty) return const SizedBox.shrink();
        return Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            l10n.roomJoinSearching,
            style: CantaeTypography.body.copyWith(color: colors.text2),
          ),
        );
      case JoinPhase.noneFound:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            banner(
              InlineBannerVariant.warning,
              l10n.noRoomsTitle,
              isIos ? l10n.noRoomsMessageIos : l10n.noRoomsMessage,
              l10n.searchAgain,
              onSearchAgain,
            ),
            if (isIos) ...[
              const SizedBox(height: CantaeSpacing.space2),
              TonalButton(label: l10n.openSettings, onPressed: onOpenSettings),
            ],
          ],
        );
      case JoinPhase.awaiting:
        return banner(
          InlineBannerVariant.info,
          l10n.roomJoinAwaitingTitle(master),
          l10n.roomJoinAwaitingMessage,
          l10n.cancelRequest,
          onCancel,
        );
      case JoinPhase.codeNotFound:
        return banner(
          InlineBannerVariant.error,
          l10n.roomJoinCodeNotFoundTitle,
          l10n.roomJoinCodeNotFoundMessage,
          l10n.roomJoinTypeAgain,
          onTypeAgain,
        );
      case JoinPhase.permissionDenied:
        return banner(
          InlineBannerVariant.error,
          l10n.noLocalNetworkTitle,
          l10n.noLocalNetworkMessage,
          l10n.openSettings,
          onOpenSettings,
        );
      case JoinPhase.outcome:
        return switch (state.outcome) {
          JoinOutcome.rejected => banner(
              InlineBannerVariant.error,
              l10n.roomJoinRejectedTitle,
              l10n.roomJoinRejectedMessage(master),
              l10n.roomJoinOtherRoom,
              onDismiss,
            ),
          JoinOutcome.roomFull => banner(
              InlineBannerVariant.warning,
              l10n.roomJoinFullTitle,
              l10n.roomJoinFullMessage,
              l10n.roomJoinOtherRoom,
              onDismiss,
            ),
          JoinOutcome.protocolMismatch => banner(
              InlineBannerVariant.error,
              l10n.roomJoinVersionTitle,
              l10n.roomJoinVersionMessage,
              l10n.roomJoinOtherRoom,
              onDismiss,
            ),
          JoinOutcome.expired => banner(
              InlineBannerVariant.warning,
              l10n.roomJoinExpiredTitle,
              l10n.roomJoinExpiredMessage,
              l10n.tryAgain,
              onRetry,
            ),
          JoinOutcome.connectionLost => banner(
              InlineBannerVariant.error,
              l10n.roomJoinLostTitle,
              l10n.roomJoinLostMessage,
              l10n.tryAgain,
              onRetry,
            ),
          // The same room now answers from the new master (CTL-41).
          JoinOutcome.masterChanged => banner(
              InlineBannerVariant.warning,
              l10n.roomJoinMasterChangedTitle,
              l10n.roomJoinMasterChangedMessage,
              l10n.roomJoinAskAgain,
              onRetry,
            ),
          _ => const SizedBox.shrink(),
        };
    }
  }
}
