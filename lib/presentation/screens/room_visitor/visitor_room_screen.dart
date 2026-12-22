import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../data/rehearsal_room/rehearsal_member.dart';
import '../../providers/room_exit_notice.dart';
import '../../providers/room_now_playing_bridge.dart';
import '../../providers/visitor_room_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/toast.dart';
import '../room_master/master_room_screen.dart' show RoomLyrics;

/// Tela do Visitante (UI_SPEC §6.11): the song, the room state and the
/// lyrics, the audio card, and why there are no controls. Only the header
/// time and the lyrics follow the position.
class VisitorRoomScreen extends ConsumerStatefulWidget {
  const VisitorRoomScreen({super.key});

  @override
  ConsumerState<VisitorRoomScreen> createState() => _VisitorRoomScreenState();
}

class _VisitorRoomScreenState extends ConsumerState<VisitorRoomScreen> {
  StreamSubscription<String>? _toasts;

  /// Leaving on purpose navigates by itself.
  bool _leaving = false;

  VisitorRoomNotifier get _notifier => ref.read(visitorRoomProvider.notifier);

  @override
  void initState() {
    super.initState();
    _toasts = _notifier.toasts.listen((message) {
      // Out of the room, the Biblioteca tells what happened.
      if (mounted && ref.read(visitorRoomProvider).inRoom) {
        Toast.show(context, message);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(visitorRoomProvider).inRoom) {
        context.goNamed('library');
      }
    });
  }

  @override
  void dispose() {
    unawaited(_toasts?.cancel());
    super.dispose();
  }

  /// "Sair" and system back (VIS-26).
  Future<void> _confirmLeave() async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: context.l10n.leaveRoomTitle,
      message: context.l10n.visitorLeaveBody,
      safeLabel: context.l10n.stayInRoom,
      destructiveLabel: context.l10n.leaveRoom,
    );
    if (!confirmed) return;
    _leaving = true;
    await _notifier.leave();
    if (mounted) context.goNamed('library');
  }

  /// The room ended on its own: the Biblioteca says why (VIS-27).
  void _onRoomChange(VisitorRoomState? previous, VisitorRoomState next) {
    if (previous?.inRoom != true || next.inRoom || _leaving) return;
    if (next.exitNotice != null) {
      ref.read(roomExitNoticeProvider.notifier).state = next.exitNotice;
    }
    context.goNamed('library');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(roomNowPlayingBridgeProvider);
    ref.listen<VisitorRoomState>(visitorRoomProvider, _onRoomChange);
    final state = ref.watch(visitorRoomProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && state.inRoom) _confirmLeave();
      },
      child: CantaeScaffold(
        topLeft: NavPill(
          variant: NavPillVariant.exit,
          label: context.l10n.leave,
          onTap: state.inRoom ? _confirmLeave : null,
        ),
        topRight: state.inRoom
            ? StatusPill(
                label: state.statusLabel,
                variant: _pillOf(state.connection),
              )
            : null,
        body: state.inRoom
            ? _Body(state: state, notifier: _notifier)
            : const SizedBox.shrink(),
        footer: state.inRoom ? const _Footer() : null,
      ),
    );
  }
}

StatusPillVariant _pillOf(MemberConnection connection) => switch (connection) {
      MemberConnection.synced ||
      MemberConnection.ended =>
        StatusPillVariant.neutral,
      MemberConnection.weak => StatusPillVariant.weak,
      MemberConnection.offline ||
      MemberConnection.rejoinFailed =>
        StatusPillVariant.offline,
    };

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.notifier});

  final VisitorRoomState state;
  final VisitorRoomNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final loop = state.loopCaption;
    final noLyrics = state.noLyricsText;

    return ListView(
      padding: const EdgeInsets.only(
        top: CantaeSpacing.space4,
        bottom: CantaeSpacing.space4,
      ),
      children: [
        Semantics(
          header: true,
          child: Text(
            state.title,
            style: CantaeTypography.titlePage.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        _HeaderLine(state: state, position: notifier.position),
        if (loop != null) ...[
          const SizedBox(height: CantaeSpacing.space1),
          MonoNumbersText(
            loop,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
        const SizedBox(height: CantaeSpacing.space4),
        _AudioCard(state: state, notifier: notifier),
        if (state.songName != null) ...[
          const SizedBox(height: CantaeSpacing.space5),
          if (noLyrics != null)
            Text(
              noLyrics,
              style: CantaeTypography.body.copyWith(color: colors.text2),
            )
          else
            // No own naipe: no "Próxima é sua" (VIS-22).
            RoomLyrics(
              lines: state.timedLyrics,
              naipe: null,
              position: notifier.position,
            ),
        ],
      ],
    );
  }
}

/// "Sala de Marina · tocando 0:52" (VIS-19/20), a live region.
class _HeaderLine extends StatelessWidget {
  const _HeaderLine({required this.state, required this.position});

  final VisitorRoomState state;
  final ValueListenable<int> position;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Semantics(
      liveRegion: true,
      child: ValueListenableBuilder<int>(
        valueListenable: position,
        builder: (context, ms, _) => MonoNumbersText(
          state.headerLine(ms),
          style: CantaeTypography.body.copyWith(color: colors.text2),
        ),
      ),
    );
  }
}

/// The audio card (VIS-28..37, VIS-48). "Pedir áudio" is the screen's one
/// primary action; the other card actions are tonal.
class _AudioCard extends StatelessWidget {
  const _AudioCard({required this.state, required this.notifier});

  final VisitorRoomState state;
  final VisitorRoomNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final Widget card = switch (state.card) {
      VisitorCard.noAudio => _plain(
          colors,
          state.cardTitle,
          PrimaryButton(
            label: context.l10n.requestAudio,
            onPressed: notifier.requestAudio,
          ),
        ),
      VisitorCard.requested => _plain(
          colors,
          state.cardTitle,
          TonalButton(
            label: context.l10n.cancelRequest,
            onPressed: notifier.cancelAudioRequest,
          ),
        ),
      VisitorCard.granted => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InlineBanner(
              variant: InlineBannerVariant.success,
              title: state.cardTitle,
              message: state.loadingText ?? state.ownSongText,
            ),
            const SizedBox(height: CantaeSpacing.space2),
            Semantics(
              toggled: state.listening.silenced,
              child: TonalButton(
                label: state.listening.silenced
                    ? context.l10n.audioBack
                    : context.l10n.silence,
                positive: state.listening.silenced,
                onPressed: notifier.toggleSilence,
              ),
            ),
          ],
        ),
      VisitorCard.failed => InlineBanner(
          variant: InlineBannerVariant.error,
          title: state.cardTitle,
          message: context.l10n.checkWifiAndSpace,
          actionLabel: context.l10n.tryAgain,
          onAction: notifier.retryLoad,
        ),
    };
    return Semantics(container: true, liveRegion: true, child: card);
  }

  Widget _plain(CantaeColors colors, String title, Widget action) => Container(
        padding: const EdgeInsets.all(CantaeSpacing.space4),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: CantaeTypography.listTitle.copyWith(color: colors.text),
            ),
            const SizedBox(height: CantaeSpacing.space3),
            action,
          ],
        ),
      );
}

/// Why there are no controls (VIS-24, VIS-25).
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Text(
      context.l10n.visitorFooter,
      textAlign: TextAlign.center,
      style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
    );
  }
}
