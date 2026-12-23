import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/rehearsal_room/rehearsal_member.dart';
import '../../../l10n/l10n.dart';
import '../../providers/room_exit_notice.dart';
import '../../providers/room_now_playing_bridge.dart';
import '../../providers/singer_room_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/playback_progress.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/toast.dart';
import '../room_master/master_room_screen.dart'
    show RoomFixedPanel, RoomListeningPanel, RoomLyrics;

/// Tela do Cantor (UI_SPEC §6.10 / §6.10b): the song as the room plays it,
/// the singer's naipe, the lyrics, "minha voz × coro" and "Silenciar"; with
/// no network, the audio goes on and "Reconectar agora" is the one primary
/// action. Only the progress and the lyrics follow the position.
class SingerRoomScreen extends ConsumerStatefulWidget {
  const SingerRoomScreen({super.key});

  @override
  ConsumerState<SingerRoomScreen> createState() => _SingerRoomScreenState();
}

class _SingerRoomScreenState extends ConsumerState<SingerRoomScreen> {
  StreamSubscription<String>? _toasts;

  /// Leaving on purpose navigates by itself.
  bool _leaving = false;

  SingerRoomNotifier get _notifier => ref.read(singerRoomProvider.notifier);

  @override
  void initState() {
    super.initState();
    _toasts = _notifier.toasts.listen((message) {
      // Out of the room, the Biblioteca tells what happened.
      if (mounted && ref.read(singerRoomProvider).inRoom) {
        Toast.show(context, message);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!ref.read(singerRoomProvider).inRoom) {
        context.goNamed('library');
        return;
      }
      // "Pedro agora é o Mestre." on the old master, once (CTL-37).
      final notice = ref.read(roomRoleNoticeProvider);
      if (notice != null) {
        ref.read(roomRoleNoticeProvider.notifier).state = null;
        Toast.show(context, notice);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_toasts?.cancel());
    super.dispose();
  }

  /// "Sair" and system back (REH-56).
  Future<void> _confirmLeave() async {
    final l10n = context.l10n;
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.leaveRoomTitle,
      message: l10n.singerRoomLeaveMessage,
      safeLabel: l10n.stayInRoom,
      destructiveLabel: l10n.leaveRoom,
    );
    if (confirmed) await _leaveTo('library');
  }

  /// "Sair" after the return failed: the room is already gone (REH-50).
  Future<void> _leaveAfterFailure() async {
    ref.read(roomExitNoticeProvider.notifier).state =
        ref.read(singerRoomProvider).rejoinFailedText;
    await _leaveTo('library');
  }

  Future<void> _leaveTo(String route) async {
    _leaving = true;
    await _notifier.leave();
    if (mounted) context.goNamed(route);
  }

  void _onRoomChange(SingerRoomState? previous, SingerRoomState next) {
    // This phone took the room: the master room says so (CTL-36/37).
    if (next.goToMaster && previous?.goToMaster != true) {
      context.goNamed('room-host');
      return;
    }
    final wasIn = previous?.inRoom;
    if (wasIn != true || next.inRoom || _leaving) return;
    if (next.ended) {
      ref.read(roomExitNoticeProvider.notifier).state = next.endedText;
    }
    context.goNamed('library');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(roomNowPlayingBridgeProvider);
    ref.listen<SingerRoomState>(
      singerRoomProvider,
      (previous, next) => _onRoomChange(previous, next),
    );
    final state = ref.watch(singerRoomProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !state.inRoom) return;
        if (state.rejoinFailed) {
          _leaveAfterFailure();
        } else {
          _confirmLeave();
        }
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
        footer: state.inRoom
            ? RoomFixedPanel(
                // Naipe, mix and "Silenciar" stay whole at 320×640 and 130 %
                // even with the metronome row or "Reconectar agora" (SAL-10);
                // the lyrics area gives way.
                maxScreenShare: 0.7,
                child: _Footer(
                  state: state,
                  notifier: _notifier,
                  onLeave: _leaveAfterFailure,
                  onAskAgain: () => _leaveTo('room-join'),
                ),
              )
            : null,
      ),
    );
  }
}

StatusPillVariant _pillOf(MemberConnection connection) => switch (connection) {
      MemberConnection.synced ||
      MemberConnection.ended =>
        StatusPillVariant.synced,
      MemberConnection.weak => StatusPillVariant.weak,
      MemberConnection.offline ||
      MemberConnection.rejoinFailed =>
        StatusPillVariant.offline,
    };

/// Below this height the lyrics and the footer use smaller gaps (UI_SPEC
/// §6.10 "Telas baixas"); not a size of any element.
const double _compactHeight = 700;

bool _isCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).height < _compactHeight;

/// The header above, then the banners and the lyrics: the only area that
/// scrolls (SAL-07).
class _Body extends StatelessWidget {
  const _Body({required this.state, required this.notifier});

  final SingerRoomState state;
  final SingerRoomNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final ready = state.load == MemberLoad.ready;
    final gap =
        _isCompact(context) ? CantaeSpacing.space2 : CantaeSpacing.space4;

    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fixed above the lyrics; with a large font on a short phone it
          // scrolls inside itself (SAL-11).
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: gap),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    // Smaller than the current lyric line (SAL-08).
                    child: Text(
                      state.songName ?? context.l10n.roomOf(state.masterName),
                      style: CantaeTypography.titleRoom
                          .copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(height: CantaeSpacing.space1),
                  Text(
                    state.masterLine,
                    style: CantaeTypography.body.copyWith(color: colors.text2),
                  ),
                  if (ready) ...[
                    SizedBox(height: gap),
                    _Progress(state: state, position: notifier.position),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(vertical: gap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.rejoinFailed) ...[
                    Semantics(
                      liveRegion: true,
                      child: InlineBanner(
                        variant: InlineBannerVariant.error,
                        title: state.rejoinFailedText,
                        message: context.l10n.singerRoomRejoinHint,
                      ),
                    ),
                    SizedBox(height: gap),
                  ],
                  if (state.offline) ...[
                    _OfflineCard(state: state),
                    SizedBox(height: gap),
                  ],
                  if (state.clickFailedText != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: InlineBanner(
                        variant: InlineBannerVariant.error,
                        title: context.l10n.metronomeOff,
                        message: state.clickFailedText,
                      ),
                    ),
                    SizedBox(height: gap),
                  ],
                  _song(context, ready),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _song(BuildContext context, bool ready) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final waiting = state.waitingText;
    final failed = state.loadFailedText;
    if (waiting != null) {
      return Semantics(
        liveRegion: true,
        child: Text(
          waiting,
          style: CantaeTypography.body.copyWith(color: colors.textBody),
        ),
      );
    }
    if (failed != null) {
      return InlineBanner(
        variant: InlineBannerVariant.error,
        title: failed,
        message: context.l10n.checkWifiAndSpace,
        actionLabel: context.l10n.tryAgain,
        onAction: notifier.retryLoad,
      );
    }
    if (!ready) {
      return Semantics(
        liveRegion: true,
        child: Text(
          context.l10n.songLoading,
          style: CantaeTypography.body.copyWith(color: colors.text2),
        ),
      );
    }
    final noLyrics = state.noLyricsText;
    if (noLyrics != null) {
      return Text(
        noLyrics,
        style: CantaeTypography.body.copyWith(color: colors.text2),
      );
    }
    return RoomLyrics(
      lines: state.timedLyrics,
      naipe: state.listening.naipe,
      position: notifier.position,
      keepCurrentInView: true,
    );
  }
}

/// The room position, read only (REH-27), with the room loop's section
/// and "Repetindo trecho 0:41–1:12 · Mestre: Marina" (CTL-08).
class _Progress extends StatelessWidget {
  const _Progress({required this.state, required this.position});

  final SingerRoomState state;
  final ValueListenable<int> position;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: position,
        builder: (context, ms, _) => PlaybackProgress(
          positionMs: ms,
          durationMs: state.durationMs,
          loopStartMs: state.loopStartMs,
          loopEndMs: state.loopEndMs,
          caption: state.loopCaption,
        ),
      );
}

/// §6.10b: the audio goes on and the phone tries to return (REH-45/46/68).
class _OfflineCard extends StatelessWidget {
  const _OfflineCard({required this.state});

  final SingerRoomState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(CantaeSpacing.space4),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.offlineTitle,
              style: CantaeTypography.listTitle.copyWith(color: colors.text),
            ),
            const SizedBox(height: CantaeSpacing.space1),
            Text(
              state.offlineBody,
              style: CantaeTypography.body.copyWith(color: colors.textBody),
            ),
            const SizedBox(height: CantaeSpacing.space2),
            MonoNumbersText(
              state.attemptLine,
              style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
            ),
          ],
        ),
      ),
    );
  }
}

/// The fixed footer under the thumb (SAL-06): "Seu naipe", the mix, the
/// metronome row and "Silenciar"; "Reconectar agora" with no network, "Sair"
/// and "Pedir para entrar de novo" after the return failed.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.notifier,
    required this.onLeave,
    required this.onAskAgain,
  });

  final SingerRoomState state;
  final SingerRoomNotifier notifier;
  final VoidCallback onLeave;
  final VoidCallback onAskAgain;

  @override
  Widget build(BuildContext context) {
    if (state.rejoinFailed) {
      return Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: context.l10n.leave,
              onPressed: onLeave,
            ),
          ),
          const SizedBox(width: CantaeSpacing.space2),
          Expanded(
            flex: 2,
            child: PrimaryButton(
              label: context.l10n.singerRoomAskAgain,
              onPressed: onAskAgain,
            ),
          ),
        ],
      );
    }
    final primary = state.primaryLabel;
    final ready = state.load == MemberLoad.ready;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ready)
          RoomListeningPanel(
            options: state.naipeOptions,
            listening: state.listening,
            onNaipe: notifier.chooseNaipe,
            onMix: notifier.setMix,
            onSilence: notifier.toggleSilence,
            compact: _isCompact(context),
            showClickRow: state.showClickRow,
            onClickVolume: notifier.setClickVolume,
            onClickMuted: notifier.toggleClickMuted,
          ),
        if (primary != null) ...[
          if (ready) const SizedBox(height: CantaeSpacing.space3),
          PrimaryButton(label: primary, onPressed: notifier.reconnectNow),
        ],
      ],
    );
  }
}
