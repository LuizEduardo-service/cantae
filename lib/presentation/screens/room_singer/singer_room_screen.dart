import 'dart:async';
import 'dart:math' as math;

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
import '../../widgets/lyric_view.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/playback_progress.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/toast.dart';
import '../room_master/master_room_screen.dart'
    show
        RoomLayout,
        RoomListeningPanel,
        RoomLyrics,
        RoomPanelPart,
        RoomSilenceButton;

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

  final _footer = ScrollController();
  final _fixed = ScrollController();

  /// Measured: the naipe options fit one line, but open they make even the
  /// fixed rows scroll, so only the choice and "Trocar" show (M1 allows the
  /// second tap only then; options that stack collapse on their own).
  /// Measured again whenever what shapes the footer changes.
  bool _collapseNaipe = false;
  Object? _footerShape;

  /// Measured: with the controls fixed, the lyrics area is under its
  /// minimum, so the progress drops its times (user decision 2026-12-23).
  bool _barOnly = false;
  final _middle = GlobalKey();

  /// Measured: one whole mix, which the scrolling footer gets before the
  /// lyrics; and whether even that leaves no room, so the mix joins the
  /// fixed rows (round 4, controls, then the mix, then the lyrics).
  final _mix = GlobalKey();
  double? _mixHeight;
  bool _mixFixed = false;

  /// Measured: the regular footer scrolls, so a control is out of view;
  /// the compact layout turns on, where the controls win (RLS-05, RLS-06).
  bool _footerOverflow = false;

  /// Compact by size and scale, or measured.
  bool _compact(BuildContext context) => _isCompact(context) || _footerOverflow;

  void _measureFooter(SingerRoomState state) {
    final shape = (
      MediaQuery.sizeOf(context),
      MediaQuery.textScalerOf(context).scale(1),
      state.listening.naipe != null,
      state.showClickRow,
      state.offline,
      state.primaryLabel,
    );
    if (shape != _footerShape) {
      _footerShape = shape;
      _collapseNaipe = false;
      _barOnly = false;
      _mixHeight = null;
      _mixFixed = false;
      _footerOverflow = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _footerOverflow ||
          _isCompact(context) ||
          state.load != MemberLoad.ready ||
          state.rejoinFailed ||
          !_footer.hasClients ||
          _footer.position.maxScrollExtent <= 0) {
        return;
      }
      // The compact panel is measured again from scratch.
      setState(() {
        _footerOverflow = true;
        _collapseNaipe = false;
        _barOnly = false;
        _mixHeight = null;
        _mixFixed = false;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final mix = _mix.currentContext?.size?.height;
      if (_mixHeight == null && mix != null) {
        setState(() => _mixHeight = mix);
      } else if (_mixHeight != null &&
          !_mixFixed &&
          _footer.hasClients &&
          _footer.position.viewportDimension < _mixHeight! - 0.5 &&
          _compact(context)) {
        setState(() => _mixFixed = true);
      }
    });
    if (!_barOnly && state.load == MemberLoad.ready) {
      final minimum =
          _lyricsMinimum(context, state, compact: _compact(context));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final height = _middle.currentContext?.size?.height;
        if (!mounted || _barOnly || height == null) return;
        if (height < minimum - 0.5) setState(() => _barOnly = true);
      });
    }
    if (_collapseNaipe || state.listening.naipe == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_fixed.hasClients || _collapseNaipe) return;
      if (_fixed.position.maxScrollExtent > 0) {
        setState(() => _collapseNaipe = true);
      }
    });
  }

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
    _footer.dispose();
    _fixed.dispose();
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
    _measureFooter(state);
    // Compact: the naipe choice and "Silenciar" stay fixed and get their
    // height first; the lyrics give way to them (user decision 2026-12-23).
    final split = _compact(context) &&
        state.load == MemberLoad.ready &&
        !state.rejoinFailed;
    Widget footer(RoomPanelPart part) => _Footer(
          state: state,
          notifier: _notifier,
          collapseNaipe: _collapseNaipe,
          part: part,
          mixFixed: _mixFixed,
          mixKey: _mix,
          onLeave: _leaveAfterFailure,
          onAskAgain: () => _leaveTo('room-join'),
        );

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
        // NavPill fills the width it gets; here it takes only its label's, so
        // the status shares the top line.
        topLeft: IntrinsicWidth(
          child: NavPill(
            variant: NavPillVariant.exit,
            label: context.l10n.leave,
            onTap: state.inRoom ? _confirmLeave : null,
          ),
        ),
        topRight: state.inRoom
            ? StatusPill(
                label: state.statusLabel,
                variant: _pillOf(state.connection),
              )
            : null,
        body: state.inRoom
            ? _MeasuredCompact(
                on: _footerOverflow,
                child: RoomLayout(
                  top: _Header(
                    state: state,
                    notifier: _notifier,
                    barOnly: _barOnly,
                  ),
                  middle: KeyedSubtree(
                    key: _middle,
                    child: _Body(state: state, notifier: _notifier),
                  ),
                  // The lyrics area keeps a whole current line of two lines (one
                  // past 130 %); below that the footer gives way and scrolls
                  // (SAL-09, SAL-10).
                  minMiddle: _lyricsMinimum(context, state,
                      compact: _compact(context)),
                  footerController: _footer,
                  // Without a naipe, the choice is the next step (REH-29; user
                  // decision 2026-12-23). On a short phone the naipe already
                  // sits at the footer's end, in view first.
                  footerFromTop: state.load == MemberLoad.ready &&
                      state.listening.naipe == null &&
                      !_compact(context),
                  footer: footer(
                      split ? RoomPanelPart.scrolling : RoomPanelPart.all),
                  footerFixed: split ? footer(RoomPanelPart.fixed) : null,
                  minFooter: (_mixHeight ?? 0) + CantaeSpacing.space3,
                  fixedController: _fixed,
                ),
              )
            : const SizedBox.shrink(),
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

/// Compact mode: a short phone, or any phone past 130 %, where the text
/// takes the room a short screen lacks.
bool _isCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).height < CantaeSpacing.compactScreenHeight ||
    _largeText(context) ||
    _MeasuredCompact.of(context);

/// Tells the widgets below the screen's state that the footer measured too
/// tall for the regular layout (RLS-05, RLS-06).
class _MeasuredCompact extends InheritedWidget {
  const _MeasuredCompact({required this.on, required super.child});

  final bool on;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MeasuredCompact>()?.on ??
      false;

  @override
  bool updateShouldNotify(_MeasuredCompact oldWidget) => oldWidget.on != on;
}

bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.3;

/// Past 130 %: the song name and the master line scroll with the lyrics;
/// only the progress stays fixed above them (SAL-09).
bool _titleScrolls(BuildContext context) => _largeText(context);

/// The lyrics area keeps the current-line card whole for the song's
/// tallest line, measured at the lyrics width and the text scale (SAL-09).
double _lyricsMinimum(BuildContext context, SingerRoomState state,
    {required bool compact}) {
  final width = math.min(
          MediaQuery.sizeOf(context).width, CantaeSpacing.maxContentWidth) -
      2 * CantaeSpacing.space5;
  final lines = [
    for (final line in state.timedLyrics)
      LyricView.linesOf(context, line.text, width: width, compact: compact),
  ];
  return LyricView.currentLineHeight(
    context,
    lines: lines.isEmpty ? 1 : lines.reduce(math.max),
    compact: compact,
  );
}

/// The song name, the master line and the progress, fixed above the lyrics
/// (SAL-07).
class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.notifier,
    required this.barOnly,
  });

  final SingerRoomState state;
  final SingerRoomNotifier notifier;

  /// No room for the times: only the bar (user decision 2026-12-23).
  final bool barOnly;

  @override
  Widget build(BuildContext context) {
    final gap =
        _isCompact(context) ? CantaeSpacing.space2 : CantaeSpacing.space4;
    final titleScrolls = _titleScrolls(context);
    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!titleScrolls) _TitleLines(state: state),
          if (state.load == MemberLoad.ready) ...[
            if (!titleScrolls) SizedBox(height: gap),
            _Progress(
              state: state,
              position: notifier.position,
              showTimes: !barOnly,
            ),
          ],
        ],
      ),
    );
  }
}

/// The song name and "Mestre: Marina".
class _TitleLines extends StatelessWidget {
  const _TitleLines({required this.state});

  final SingerRoomState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          // Smaller than the current lyric line (SAL-08); on a short phone
          // a list title, so a long name keeps to one line and the lyrics
          // keep their room (SAL-09).
          child: Text(
            state.songName ?? context.l10n.roomOf(state.masterName),
            style: (_isCompact(context)
                    ? CantaeTypography.listTitle
                    : CantaeTypography.titleRoom)
                .copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        Text(
          state.masterLine,
          style: CantaeTypography.body.copyWith(color: colors.text2),
        ),
      ],
    );
  }
}

/// The banners and the lyrics: the only area that scrolls (SAL-07).
class _Body extends StatelessWidget {
  const _Body({required this.state, required this.notifier});

  final SingerRoomState state;
  final SingerRoomNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final ready = state.load == MemberLoad.ready;
    final gap =
        _isCompact(context) ? CantaeSpacing.space2 : CantaeSpacing.space4;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: gap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_titleScrolls(context)) ...[
            _TitleLines(state: state),
            SizedBox(height: gap),
          ],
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
      compact: _isCompact(context),
    );
  }
}

/// The room position, read only (REH-27), with the room loop's section
/// and "Repetindo trecho 0:41–1:12 · Mestre: Marina" (CTL-08).
class _Progress extends StatelessWidget {
  const _Progress({
    required this.state,
    required this.position,
    required this.showTimes,
  });

  final SingerRoomState state;
  final ValueListenable<int> position;
  final bool showTimes;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: position,
        builder: (context, ms, _) => PlaybackProgress(
          positionMs: ms,
          durationMs: state.durationMs,
          loopStartMs: state.loopStartMs,
          loopEndMs: state.loopEndMs,
          caption: state.loopCaption,
          showTimes: showTimes,
          // Past 130 % the times and the bar no longer share a 320 dp line.
          compact: _isCompact(context) &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3,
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
    required this.collapseNaipe,
    required this.part,
    required this.mixFixed,
    required this.mixKey,
  });

  final SingerRoomState state;
  final SingerRoomNotifier notifier;
  final VoidCallback onLeave;
  final VoidCallback onAskAgain;
  final bool collapseNaipe;
  final RoomPanelPart part;
  final bool mixFixed;
  final Key mixKey;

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
    // A short phone: "Silenciar" beside "Reconectar agora", one row less.
    final silenceBesidePrimary =
        ready && primary != null && _isCompact(context);
    final primaryButton = primary == null
        ? null
        : PrimaryButton(
            label: primary,
            minHeight: CantaeSpacing.roomActionHeight,
            onPressed: notifier.reconnectNow,
          );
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
            showSilence: !silenceBesidePrimary,
            compact: _isCompact(context),
            collapseNaipe: collapseNaipe,
            part: part,
            mixFixed: mixFixed,
            mixKey: mixKey,
            showClickRow: state.showClickRow,
            onClickVolume: notifier.setClickVolume,
            onClickMuted: notifier.toggleClickMuted,
          ),
        if (primaryButton != null && part != RoomPanelPart.scrolling) ...[
          if (ready) const SizedBox(height: CantaeSpacing.space3),
          if (silenceBesidePrimary)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: RoomSilenceButton(
                      silenced: state.listening.silenced,
                      onPressed: notifier.toggleSilence,
                    ),
                  ),
                  const SizedBox(width: CantaeSpacing.space3),
                  // The primary is the widest button.
                  Expanded(flex: 2, child: primaryButton),
                ],
              ),
            )
          else
            primaryButton,
        ],
      ],
    );
  }
}
