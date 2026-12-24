import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/rehearsal_room/rehearsal_host.dart';
import '../../../domain/audio/lyric_cursor.dart';
import '../../../domain/entities/lyric_line.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/rehearsal_room/room_mix_plan.dart';
import '../../../domain/session/participant_session.dart' show MemberRole;
import '../../../l10n/l10n.dart';
import '../../providers/active_room_notifier.dart';
import '../../providers/master_room_notifier.dart';
import '../../providers/room_exit_notice.dart';
import '../../providers/room_listening.dart';
import '../../providers/room_now_playing_bridge.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/join_request_row.dart';
import '../../widgets/lyric_view.dart';
import '../../widgets/master_room_controls.dart';
import '../../widgets/mix_slider.dart';
import '../../widgets/mix_track_row.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/naipe_selector.dart';
import '../../widgets/participant_row.dart';
import '../../widgets/pass_master_sheet.dart';
import '../../widgets/playback_progress.dart';
import '../../widgets/room_person_row.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/toast.dart';
import '../room_create/room_create_screen.dart' show HostSectionLabel;
import '../room_create/song_choice_sheet.dart';

/// Sala do Mestre (UI_SPEC §6.9): the song and who is ready, the people or
/// the lyrics, the master's own naipe and mix, "Encerrar" and the one
/// primary action for the whole room. Only the header, the lyrics and the
/// summary follow the position; the rest rebuilds on discrete changes.
class MasterRoomScreen extends ConsumerStatefulWidget {
  const MasterRoomScreen({super.key});

  @override
  ConsumerState<MasterRoomScreen> createState() => _MasterRoomScreenState();
}

class _MasterRoomScreenState extends ConsumerState<MasterRoomScreen> {
  StreamSubscription<String>? _toasts;

  MasterRoomNotifier get _notifier => ref.read(masterRoomProvider.notifier);

  @override
  void initState() {
    super.initState();
    _toasts = _notifier.toasts.listen((message) {
      if (mounted) Toast.show(context, message);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!ref.read(masterRoomProvider).inRoom) {
        context.goNamed('library');
        return;
      }
      // "Você agora é o Mestre." after a handover, once (CTL-37).
      final notice = ref.read(roomRoleNoticeProvider);
      if (notice != null) {
        ref.read(roomRoleNoticeProvider.notifier).state = null;
        Toast.show(context, notice);
      }
    });
  }

  /// Out of the room: after "Passar mestre" this phone stays in it as a
  /// singer (CTL-36); otherwise the room is over.
  void _onLeft() {
    final room = ref.read(activeRoomProvider);
    context.goNamed(
      room != null && room.role == RoomRole.member ? 'room-member' : 'library',
    );
  }

  /// "Passar mestre": pick a person, confirm, pass (CTL-31..33).
  Future<void> _passMaster() async {
    final state = ref.read(masterRoomProvider);
    final chosen = await PassMasterSheet.show<RehearsalPerson>(
      context,
      people: [
        for (final p in state.passMasterCandidates)
          PassMasterChoice(value: p, name: p.name, naipe: p.naipe),
      ],
      emptyText: state.passMasterEmptyText ?? '',
    );
    if (chosen == null || !mounted) return;
    final l10n = context.l10n;
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.masterRoomPassTitle(chosen.name),
      message: l10n.masterRoomPassMessage(chosen.name),
      safeLabel: l10n.masterRoomKeepMaster,
      destructiveLabel: l10n.passMaster,
    );
    if (!confirmed || !mounted) return;
    await _notifier.passMasterTo(chosen.id);
  }

  @override
  void dispose() {
    unawaited(_toasts?.cancel());
    super.dispose();
  }

  /// "Encerrar" and system back (REH-53/54).
  Future<void> _end() async {
    final l10n = context.l10n;
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.masterRoomEndTitle,
      message: l10n.masterRoomEndMessage,
      safeLabel: l10n.stayInRoom,
      destructiveLabel: l10n.masterRoomEndConfirm,
    );
    if (!confirmed || !mounted) return;
    await _notifier.end();
    if (mounted) context.goNamed('library');
  }

  /// "Escolher música" / "Trocar música" (REH-11/12).
  Future<void> _chooseSong(String? currentId) async {
    final choice = await SongChoiceSheet.show(context, currentId: currentId);
    if (choice != null) await _notifier.chooseSong(choice.song);
  }

  void _openRequests() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Theme.of(context).extension<CantaeColors>()!.scrim,
        builder: (_) => const _RequestsSheet(),
      );

  @override
  Widget build(BuildContext context) {
    ref.watch(roomNowPlayingBridgeProvider);
    ref.listen<bool>(masterRoomProvider.select((s) => s.inRoom), (was, now) {
      if (was == true && !now) _onLeft();
    });
    final state = ref.watch(masterRoomProvider);
    final view = state.view;
    final requests = state.requests.length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && state.inRoom) _end();
      },
      child: CantaeScaffold(
        // "Encerrar" far from the primary action (Fitts, §6.9).
        topLeft: IntrinsicWidth(
          child: DestructiveButton(
            label: context.l10n.masterRoomEnd,
            onPressed: state.inRoom ? _end : null,
          ),
        ),
        topRight: _RoomTitle(code: state.code ?? ''),
        body: RoomLayout(
          // Fixed below the top line; with a large font on a short phone it
          // scrolls inside itself (SAL-11).
          top: (requests == 0 || !state.inRoom || view == null) &&
                  state.closingSoonText == null
              ? null
              : _TopBlock(
                  requests: state.inRoom && view != null ? requests : 0,
                  onRequests: _openRequests,
                  closingSoon: state.closingSoonText,
                  onKeepOpen: _notifier.keepOpen,
                ),
          // Two rows of the people list stay in view (SAL-04).
          minMiddle: 2 * CantaeSpacing.minTouchTarget,
          middle: !state.inRoom || view == null
              ? const SizedBox.shrink()
              : _Body(
                  state: state,
                  view: view,
                  notifier: _notifier,
                  onChooseSong: () => _chooseSong(view.song?.id),
                  onPassMaster: _passMaster,
                ),
          footer: _Footer(
              state: state, notifier: _notifier, part: _FooterPart.scrolling),
          // The primary and "Silenciar" get their height first: never cut
          // (RLS-08). The scrolling part keeps a draggable height, so loop,
          // metronome and "Trecho recusado" stay reachable (RLS-10).
          // One touch target plus the footer's top padding.
          minFooter: CantaeSpacing.minTouchTarget + CantaeSpacing.space3,
          footerFixed: _Footer(
              state: state, notifier: _notifier, part: _FooterPart.fixed),
        ),
      ),
    );
  }
}

/// Fixed below the top line, out of the footer scroll: the 25-min warning
/// with "Manter aberta", then the requests button (SAL-01, CTL-28, RLS-09). With a
/// large font on a short phone it scrolls inside itself (SAL-11).
class _TopBlock extends StatelessWidget {
  const _TopBlock({
    required this.requests,
    required this.onRequests,
    required this.closingSoon,
    required this.onKeepOpen,
  });

  final int requests;
  final VoidCallback onRequests;
  final String? closingSoon;
  final VoidCallback onKeepOpen;

  @override
  Widget build(BuildContext context) {
    final closingSoon = this.closingSoon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // The warning first: when the block scrolls, the requests button
      // goes out of view before it (RLS-09).
      children: [
        if (closingSoon != null) ...[
          const SizedBox(height: CantaeSpacing.space3),
          Semantics(
            liveRegion: true,
            child: InlineBanner(
              variant: InlineBannerVariant.warning,
              title: closingSoon,
            ),
          ),
          const SizedBox(height: CantaeSpacing.space2),
          // A tonal button, not the banner's text action: 44 dp to tap
          // (CTL-28).
          TonalButton(
            label: context.l10n.masterRoomKeepOpen,
            onPressed: onKeepOpen,
          ),
        ],
        if (requests > 0) ...[
          const SizedBox(height: CantaeSpacing.space3),
          Semantics(
            liveRegion: true,
            child: TonalButton(
              label: context.l10n.masterRoomRequests(requests),
              onPressed: onRequests,
            ),
          ),
        ],
      ],
    );
  }
}

/// "Sala 4827", the code in Geist Mono.
class _RoomTitle extends StatelessWidget {
  const _RoomTitle({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Semantics(
      header: true,
      child: MonoNumbersText(
        context.l10n.masterRoomCode(code),
        style: CantaeTypography.listTitle.copyWith(color: colors.text),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.view,
    required this.notifier,
    required this.onChooseSong,
    required this.onPassMaster,
  });

  final MasterRoomState state;
  final RehearsalHostView view;
  final MasterRoomNotifier notifier;
  final VoidCallback onChooseSong;
  final VoidCallback onPassMaster;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final song = view.song;
    final weak = state.weakBanner;
    final clickFailed = state.clickFailedText;
    final listening = song != null && view.localReady;
    final chooseSong = state.canChangeSong ? onChooseSong : null;

    return ListView(
      padding: const EdgeInsets.only(
        top: CantaeSpacing.space4,
        bottom: CantaeSpacing.space4,
      ),
      children: [
        Semantics(
          header: true,
          child: Text(
            song?.name ?? l10n.masterRoomChooseSongTitle,
            style: CantaeTypography.titlePage.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        if (song != null)
          _Summary(state: state, position: notifier.position)
        else ...[
          const SizedBox(height: CantaeSpacing.space3),
          TonalButton(label: l10n.masterRoomChooseSong, onPressed: chooseSong),
        ],
        if (song != null && view.state.hasLoop) ...[
          const SizedBox(height: CantaeSpacing.space3),
          _LoopProgress(state: state, position: notifier.position),
        ],
        if (song != null && view.localLoadFailed) ...[
          const SizedBox(height: CantaeSpacing.space4),
          InlineBanner(
            variant: InlineBannerVariant.error,
            title: l10n.masterRoomTrackFailed,
            message: l10n.masterRoomChooseOther,
            actionLabel: l10n.masterRoomChangeSong,
            onAction: chooseSong,
          ),
        ] else if (song != null && state.canChangeSong) ...[
          const SizedBox(height: CantaeSpacing.space3),
          TonalButton(
              label: l10n.masterRoomChangeSong, onPressed: onChooseSong),
        ],
        if (clickFailed != null) ...[
          const SizedBox(height: CantaeSpacing.space4),
          Semantics(
            liveRegion: true,
            child: InlineBanner(
              variant: InlineBannerVariant.error,
              title: l10n.metronomeOff,
              message: clickFailed,
            ),
          ),
        ],
        if (weak != null) ...[
          const SizedBox(height: CantaeSpacing.space4),
          Semantics(
            liveRegion: true,
            child: InlineBanner(
              variant: InlineBannerVariant.warning,
              title: l10n.connectionWeakTitle,
              message: weak,
            ),
          ),
        ],
        const SizedBox(height: CantaeSpacing.space5),
        if (song == null)
          _People(state: state, notifier: notifier, onPassMaster: onPassMaster)
        else ...[
          SegmentedControl<MasterTab>(
            options: [
              SegmentedOption(
                  label: l10n.masterRoomPeople, value: MasterTab.people),
              SegmentedOption(label: l10n.lyricsTitle, value: MasterTab.lyrics),
            ],
            selected: state.tab,
            onChanged: notifier.selectTab,
          ),
          const SizedBox(height: CantaeSpacing.space4),
          if (state.tab == MasterTab.people)
            _People(
                state: state, notifier: notifier, onPassMaster: onPassMaster)
          else
            RoomLyrics(
              lines: [
                for (final line in song.lyrics)
                  if (line.onsetMs != null) line,
              ],
              naipe: state.listening.naipe,
              position: notifier.position,
            ),
        ],
        if (listening) ...[
          const SizedBox(height: CantaeSpacing.space6),
          RoomListeningPanel(
            options: state.naipeOptions,
            listening: state.listening,
            onNaipe: notifier.chooseNaipe,
            onMix: notifier.setMix,
            onSilence: notifier.toggleSilence,
            // "Silenciar" is in the fixed footer (DEC-1).
            showSilence: false,
            showClickRow: state.showClickRow,
            onClickVolume: notifier.setClickVolume,
            onClickMuted: notifier.toggleClickMuted,
          ),
        ],
      ],
    );
  }
}

/// The room loop's section on the bar, "Repetindo trecho 0:41–1:12"
/// (CTL-08); read only, it follows the position like the summary.
class _LoopProgress extends StatelessWidget {
  const _LoopProgress({required this.state, required this.position});

  final MasterRoomState state;
  final ValueListenable<int> position;

  @override
  Widget build(BuildContext context) {
    final loop = state.view!.state;
    return ValueListenableBuilder<int>(
      valueListenable: position,
      builder: (context, ms, _) => PlaybackProgress(
        positionMs: ms,
        durationMs: state.durationMs,
        loopStartMs: loop.loopStartMs,
        loopEndMs: loop.loopEndMs,
        caption: state.loop.caption,
      ),
    );
  }
}

/// "4 de 5 prontos · Pedro ainda carregando" / "Tocando · 0:52 de 2:58":
/// the only text that follows the position (REH-07/21/23).
class _Summary extends StatelessWidget {
  const _Summary({required this.state, required this.position});

  final MasterRoomState state;
  final ValueListenable<int> position;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return ValueListenableBuilder<int>(
      valueListenable: position,
      builder: (context, ms, _) => MonoNumbersText(
        state.summaryAt(ms),
        style: CantaeTypography.body.copyWith(color: colors.text2),
      ),
    );
  }
}

ParticipantState _participantState(PersonStatus status) => switch (status) {
      PersonStatus.loading => ParticipantState.loading,
      PersonStatus.ready => ParticipantState.ready,
      PersonStatus.failed => ParticipantState.failed,
      PersonStatus.offline => ParticipantState.offline,
    };

String _roleName(AppLocalizations l10n, MemberRole role) =>
    role == MemberRole.visitor ? l10n.roleVisitor : l10n.masterRoomRoleSinger;

/// "Pessoas": the master and every person, with naipe, state and latency
/// (REH-07/08/09/34/42/51). Without a song there is no state to show yet.
class _People extends StatelessWidget {
  const _People({
    required this.state,
    required this.notifier,
    required this.onPassMaster,
  });

  final MasterRoomState state;
  final MasterRoomNotifier notifier;
  final VoidCallback onPassMaster;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final view = state.view!;
    // "Passar mestre" at the top of "Pessoas" (CTL-31), off while passing
    // (CTL-38).
    final passMaster = [
      TonalButton(
        label: l10n.passMaster,
        onPressed: state.canPassMaster ? onPassMaster : null,
      ),
      const SizedBox(height: CantaeSpacing.space3),
    ];
    if (view.song == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...passMaster,
          HostSectionLabel(l10n.masterRoomInRoom(view.people.length)),
          RoomPersonRow(
            name: l10n.masterRoomYou,
            role: l10n.masterRoomRoleMaster,
          ),
          for (final person in view.people)
            RoomPersonRow(
              name: person.name,
              role: _roleName(l10n, person.role),
            ),
        ],
      );
    }
    final self = view.localLoadFailed
        ? ParticipantState.failed
        : view.localReady
            ? ParticipantState.ready
            : ParticipantState.loading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...passMaster,
        ParticipantRow(
          name: l10n.masterRoomYou,
          role: l10n.masterRoomRoleMaster,
          state: self,
          naipe: state.listening.naipe,
        ),
        for (final person in view.people)
          if (person.role == MemberRole.visitor)
            ParticipantRow.visitor(
              key: ValueKey(person.id.value),
              name: person.name,
              state: _participantState(person.status),
              audio: person.audio,
              latencyMs: person.latencyMs,
              weak: person.weak,
              onGrantAudio: () => notifier.grantAudio(person.id),
              onRefuseAudio: () => notifier.refuseAudio(person.id),
            )
          else
            ParticipantRow(
              key: ValueKey(person.id.value),
              name: person.name,
              role: l10n.masterRoomRoleSinger,
              state: _participantState(person.status),
              naipe: person.naipe,
              latencyMs: person.latencyMs,
              weak: person.weak,
            ),
        if (view.people.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: CantaeSpacing.space3),
            child: Text(
              l10n.masterRoomNoRequests,
              style: CantaeTypography.body.copyWith(color: colors.text2),
            ),
          ),
      ],
    );
  }
}

/// The song lyrics at the room position, with "Próxima é sua" for [naipe]
/// (REH-37/38/39); "Letra" in the Sala do Mestre and the Tela do Cantor.
class RoomLyrics extends StatelessWidget {
  const RoomLyrics({
    super.key,
    required this.lines,
    required this.naipe,
    required this.position,
    this.keepCurrentInView = false,
    this.compact = false,
  });

  final List<LyricLine> lines;
  final NaipeKey? naipe;
  final ValueListenable<int> position;

  /// The Tela do Cantor keeps the current line in view (SAL-09).
  final bool keepCurrentInView;

  /// A tighter current-line card on a short phone.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    if (lines.isEmpty) {
      return Text(
        context.l10n.noSyncedLyrics,
        style: CantaeTypography.body.copyWith(color: colors.text2),
      );
    }
    final key = naipe;
    final Naipe? part =
        key == null || key.naipe == Naipe.custom ? null : key.naipe;
    return ValueListenableBuilder<int>(
      valueListenable: position,
      builder: (context, ms, _) => LyricView(
        lines: lines,
        cursor: LyricCursor.at(lines, ms),
        userVoicePart: part,
        keepCurrentInView: keepCurrentInView,
        compact: compact,
      ),
    );
  }
}

/// The person's own naipe, "minha voz × coro" and "Silenciar", in the
/// Sala do Mestre (D4) and on the Tela do Cantor (REH-29..36).
class RoomListeningPanel extends StatelessWidget {
  const RoomListeningPanel({
    super.key,
    required this.options,
    required this.listening,
    required this.onNaipe,
    required this.onMix,
    required this.onSilence,
    this.showNaipe = true,
    this.showSilence = true,
    this.compact = false,
    this.collapseNaipe = false,
    this.part = RoomPanelPart.all,
    this.mixFixed = false,
    this.mixKey,
    this.showClickRow = false,
    this.onClickVolume,
    this.onClickMuted,
  });

  final List<NaipeKey> options;
  final RoomListeningState listening;
  final ValueChanged<NaipeKey> onNaipe;
  final ValueChanged<double> onMix;
  final VoidCallback onSilence;

  /// Without it, the panel shows no "Seu naipe".
  final bool showNaipe;

  /// The Sala do Mestre puts "Silenciar" in its fixed footer instead.
  final bool showSilence;

  /// A short phone (Tela do Cantor, UI_SPEC §6.10): smaller gaps, no "Seu
  /// naipe" label, and "Silenciar" at the end of the metronome row when it
  /// shows.
  final bool compact;

  /// See [NaipeSelector.collapsed].
  final bool collapseNaipe;

  /// In compact mode, the rows that may scroll (the mix, the metronome row
  /// past 130 %) or the ones that stay fixed (the naipe, "Silenciar").
  final RoomPanelPart part;

  /// In compact mode, the mix joins the fixed rows: the screen has no room
  /// for a whole mix above them, and a mix in a 0 dp scroll is unreachable.
  final bool mixFixed;

  /// Lets the screen measure the mix.
  final Key? mixKey;

  /// The room metronome is on: the "Metrônomo" row with this phone's click
  /// volume and M (CTL-18).
  final bool showClickRow;
  final ValueChanged<double>? onClickVolume;
  final VoidCallback? onClickMuted;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? CantaeSpacing.space2 : CantaeSpacing.space3;
    final clickRow = MixTrackRow(
      naipe: null,
      label: context.l10n.metronome,
      volume: listening.clickVolume,
      muted: listening.clickMuted,
      solo: false,
      showSolo: false,
      onVolumeChanged: onClickVolume ?? (_) {},
      onMuteToggled: onClickMuted ?? () {},
      onSoloToggled: () {},
    );
    final silence =
        RoomSilenceButton(silenced: listening.silenced, onPressed: onSilence);
    // A short phone: "Silenciar" ends the metronome row instead of taking a
    // line of its own. Past 130 % the two no longer share a 320 dp line.
    final silenceInline = showSilence &&
        showClickRow &&
        compact &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    Widget withSilence(Widget row) => Row(
          children: [
            Expanded(child: row),
            const SizedBox(width: CantaeSpacing.space2),
            IntrinsicWidth(child: silence),
          ],
        );
    final naipe = RoomNaipePicker(
      options: options,
      selected: listening.naipe,
      onChanged: onNaipe,
      compact: compact,
      collapseChoice: collapseNaipe,
    );
    final mix = MixSlider(key: mixKey, mix: listening.mix, onChanged: onMix);
    // A short phone: the mix (and the metronome row past 130 %) first, then
    // the naipe next to "Silenciar" and the primary, so a footer that
    // scrolls (last rows in view) hides the mix before the naipe choice.
    final scrolling = [
      if (!mixFixed) mix,
      if (showClickRow && !silenceInline) ...[
        if (!mixFixed) SizedBox(height: gap),
        clickRow,
      ],
    ];
    final fixed = [
      if (mixFixed) ...[mix, SizedBox(height: gap)],
      if (showNaipe) naipe,
      if (showClickRow && silenceInline) ...[
        if (showNaipe) SizedBox(height: gap),
        withSilence(clickRow),
      ] else if (showSilence) ...[
        if (showNaipe) SizedBox(height: gap),
        silence,
      ],
    ];
    if (compact && part != RoomPanelPart.all) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: part == RoomPanelPart.scrolling ? scrolling : fixed,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) ...[
          mix,
          if (showClickRow && !silenceInline) ...[
            SizedBox(height: gap),
            clickRow,
          ],
          if (showNaipe) ...[SizedBox(height: gap), naipe],
        ] else ...[
          if (showNaipe) ...[
            naipe,
            const SizedBox(height: CantaeSpacing.space4),
          ],
          mix,
        ],
        if (showClickRow && (silenceInline || !compact)) ...[
          SizedBox(height: gap),
          if (silenceInline) withSilence(clickRow) else clickRow,
        ],
        if (showSilence && !silenceInline) ...[
          SizedBox(height: gap),
          silence,
        ],
      ],
    );
  }
}

/// Which rows a compact [RoomListeningPanel] builds.
enum RoomPanelPart { all, scrolling, fixed }

/// "Silenciar" / "Voltar o áudio", a toggle read as on while silenced
/// (REH-36).
class RoomSilenceButton extends StatelessWidget {
  const RoomSilenceButton({
    super.key,
    required this.silenced,
    required this.onPressed,
  });

  final bool silenced;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: silenced,
        child: TonalButton(
          label: silenced ? context.l10n.audioBack : context.l10n.silence,
          icon: silenced ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          minHeight: CantaeSpacing.roomActionHeight,
          positive: silenced,
          onPressed: onPressed,
        ),
      );
}

/// A room screen's body (UI_SPEC "Regras de layout comuns"): an optional
/// [top] block fixed below the top line, the [middle] that scrolls, and the
/// fixed [footer] in the thumb zone. The top takes at most half the height;
/// the footer takes what is left after the top and [minMiddle], and past
/// that scrolls inside itself, its last row (the primary action) in view
/// first unless [footerFromTop]. The middle gets the rest, never less than [minMiddle] while the
/// screen holds it. Goes in `CantaeScaffold.body`, with no scaffold footer:
/// the footer keeps the scaffold's footer spacing.
class RoomLayout extends StatefulWidget {
  const RoomLayout({
    super.key,
    this.top,
    required this.middle,
    required this.footer,
    required this.minMiddle,
    this.footerFromTop = false,
    this.footerController,
    this.footerFixed,
    this.minFooter = 0,
    this.fixedController,
  });

  final Widget? top;
  final Widget middle;
  final Widget footer;
  final double minMiddle;

  /// Rows below [footer] that never scroll and get their height first,
  /// even below [minMiddle]: the controls that must stay at one tap (the
  /// Cantor's naipe choice and "Silenciar", user decision 2026-12-23).
  final Widget? footerFixed;

  /// With [footerFixed], the scrolling footer's height before [minMiddle],
  /// so it can be dragged: the Cantor's whole mix (controls, then the mix,
  /// then the lyrics); one touch target for the Mestre.
  final double minFooter;

  /// Lets the screen see whether even [footerFixed] scrolls.
  final ScrollController? fixedController;

  /// A footer that scrolls shows its first rows instead of its last: the
  /// Cantor who has not chosen a naipe sees the options first.
  final bool footerFromTop;

  /// Lets the screen see whether the footer scrolls.
  final ScrollController? footerController;

  @override
  State<RoomLayout> createState() => _RoomLayoutState();
}

class _RoomLayoutState extends State<RoomLayout> {
  final _ownFooter = ScrollController();

  @override
  void dispose() {
    _ownFooter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = widget.top;
    final fixed = widget.footerFixed;
    final footer = widget.footerController ?? _ownFooter;
    return CustomMultiChildLayout(
      delegate: _RoomLayoutDelegate(widget.minMiddle, widget.minFooter),
      children: [
        if (top != null)
          LayoutId(
            id: _RoomSlot.top,
            child: SingleChildScrollView(child: top),
          ),
        LayoutId(id: _RoomSlot.middle, child: widget.middle),
        LayoutId(
          id: _RoomSlot.footer,
          child: Padding(
            padding: EdgeInsets.only(
              top: CantaeSpacing.space3,
              bottom: fixed == null ? CantaeSpacing.safeBottom : 0,
            ),
            // A footer that scrolls says so (no thumb when it fits).
            child: Scrollbar(
              controller: footer,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: footer,
                reverse: !widget.footerFromTop,
                child: widget.footer,
              ),
            ),
          ),
        ),
        if (fixed != null)
          LayoutId(
            id: _RoomSlot.fixed,
            child: Padding(
              padding: const EdgeInsets.only(
                top: CantaeSpacing.space2,
                bottom: CantaeSpacing.safeBottom,
              ),
              // Only if even the fixed rows outgrow the screen (fake test
              // font, extreme scales) do they scroll.
              child: SingleChildScrollView(
                controller: widget.fixedController,
                reverse: true,
                child: fixed,
              ),
            ),
          ),
      ],
    );
  }
}

enum _RoomSlot { top, middle, footer, fixed }

class _RoomLayoutDelegate extends MultiChildLayoutDelegate {
  _RoomLayoutDelegate(this.minMiddle, this.minFooter);

  final double minMiddle;
  final double minFooter;

  @override
  void performLayout(Size size) {
    var topHeight = 0.0;
    if (hasChild(_RoomSlot.top)) {
      topHeight = layoutChild(
        _RoomSlot.top,
        BoxConstraints(maxWidth: size.width, maxHeight: size.height / 2)
            .tighten(width: size.width),
      ).height;
      positionChild(_RoomSlot.top, Offset.zero);
    }
    var fixedHeight = 0.0;
    if (hasChild(_RoomSlot.fixed)) {
      fixedHeight = layoutChild(
        _RoomSlot.fixed,
        BoxConstraints(maxHeight: math.max(0.0, size.height - topHeight))
            .tighten(width: size.width),
      ).height;
      positionChild(_RoomSlot.fixed, Offset(0, size.height - fixedHeight));
    }
    final rest = math.max(0.0, size.height - topHeight - fixedHeight);
    final footerMax = math
        .max(
          rest - minMiddle,
          hasChild(_RoomSlot.fixed) ? math.min(minFooter, rest) : 0.0,
        )
        .clamp(0.0, size.height);
    final footerHeight = layoutChild(
      _RoomSlot.footer,
      BoxConstraints(maxHeight: footerMax).tighten(width: size.width),
    ).height;
    positionChild(
        _RoomSlot.footer, Offset(0, size.height - fixedHeight - footerHeight));
    final middleHeight = (size.height - topHeight - fixedHeight - footerHeight)
        .clamp(0.0, size.height);
    layoutChild(
        _RoomSlot.middle, BoxConstraints.tight(Size(size.width, middleHeight)));
    positionChild(_RoomSlot.middle, Offset(0, topHeight));
  }

  @override
  bool shouldRelayout(_RoomLayoutDelegate oldDelegate) =>
      oldDelegate.minMiddle != minMiddle || oldDelegate.minFooter != minFooter;
}

/// "Seu naipe" with only the song's naipes and "Escolha seu naipe" until
/// one is chosen (REH-29/30).
class RoomNaipePicker extends StatelessWidget {
  const RoomNaipePicker({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    this.collapseChoice = false,
  });

  final List<NaipeKey> options;
  final NaipeKey? selected;
  final ValueChanged<NaipeKey> onChanged;

  /// A short phone: no "Seu naipe" label.
  final bool compact;

  /// See [NaipeSelector.collapsed].
  final bool collapseChoice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) HostSectionLabel(context.l10n.masterRoomYourNaipe),
        NaipeSelector(
          options: options,
          selected: selected,
          onChanged: onChanged,
          collapsed: collapseChoice,
        ),
        if (selected == null) ...[
          const SizedBox(height: CantaeSpacing.space2),
          Semantics(
            liveRegion: true,
            child: Text(
              context.l10n.singerRoomChooseNaipe,
              style: CantaeTypography.body.copyWith(color: colors.text2),
            ),
          ),
        ],
      ],
    );
  }
}

/// Which rows a [_Footer] builds: the refused banner and the room
/// controls scroll; "Silenciar" and the primary stay fixed (RLS-08).
enum _FooterPart { scrolling, fixed }

/// The footer (SAL-02): the warnings, the room controls, "Silenciar" and
/// the one primary action, with why it is off.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.notifier,
    required this.part,
  });

  final MasterRoomState state;
  final MasterRoomNotifier notifier;
  final _FooterPart part;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    // Without a song the title already says to pick one; passing the room
    // still says so (CTL-38).
    final reason = state.song == null && !state.handingOver
        ? null
        : state.actionBlockedReason;
    final refused = state.loopRefusedText;
    final loop = state.loop;
    final listening = state.song != null && (state.view?.localReady ?? false);
    final compact =
        MediaQuery.sizeOf(context).height < CantaeSpacing.compactScreenHeight;
    final silence = RoomSilenceButton(
      silenced: state.listening.silenced,
      onPressed: notifier.toggleSilence,
    );
    final primary = PrimaryButton(
      label: state.actionLabel,
      icon: state.action == MasterAction.pause
          ? Icons.pause_rounded
          : Icons.play_arrow_rounded,
      minHeight: CantaeSpacing.roomActionHeight,
      onPressed: state.inRoom && state.actionEnabled ? notifier.primary : null,
    );
    if (part == _FooterPart.scrolling) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (refused != null) ...[
            _RefusedBanner(message: refused),
            const SizedBox(height: CantaeSpacing.space3),
          ],
          if (state.song != null) ...[
            MasterRoomControls(
              loopLabel: loop.label,
              loopPositive: loop.positive,
              onLoop: loop.enabled ? notifier.loopAction : null,
              loopBlockedReason: loop.blockedReason,
              metronomeLabel: state.metronomeLabel,
              metronomeOn: state.metronomeOn,
              onMetronome:
                  state.metronomeEnabled ? notifier.toggleMetronome : null,
              metronomeBlockedReason: state.metronomeBlockedReason,
            ),
          ],
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (listening && !compact) ...[
          silence,
          const SizedBox(height: CantaeSpacing.space3),
        ],
        if (reason != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              reason,
              textAlign: TextAlign.center,
              style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space2),
        ],
        if (listening && compact)
          // A short phone: "Silenciar" beside the primary, one row less
          // (SAL-04).
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: silence),
                const SizedBox(width: CantaeSpacing.space3),
                // The primary is the widest button.
                Expanded(flex: 2, child: primary),
              ],
            ),
          )
        else
          primary,
      ],
    );
  }
}

/// "Trecho recusado", brought into the footer's view when it appears: the
/// footer scroll shows its end first, and the banner sits at its start
/// (RLS-12).
class _RefusedBanner extends StatefulWidget {
  const _RefusedBanner({required this.message});

  final String message;

  @override
  State<_RefusedBanner> createState() => _RefusedBannerState();
}

class _RefusedBannerState extends State<_RefusedBanner> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: InlineBanner(
          variant: InlineBannerVariant.error,
          title: context.l10n.loopRefused,
          message: widget.message,
        ),
      );
}

/// "Pedidos para entrar": approve or refuse, live while open.
class _RequestsSheet extends ConsumerWidget {
  const _RequestsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final state = ref.watch(masterRoomProvider);
    final notifier = ref.read(masterRoomProvider.notifier);
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(CantaeRadii.radiusSheet),
          ),
        ),
        padding: const EdgeInsets.all(CantaeSpacing.space5),
        child: ListView(
          shrinkWrap: true,
          children: [
            Semantics(
              header: true,
              child: Text(
                context.l10n.masterRoomRequestsTitle,
                style: CantaeTypography.titleSheet.copyWith(color: colors.text),
              ),
            ),
            const SizedBox(height: CantaeSpacing.space4),
            if (state.requests.isEmpty)
              Text(
                context.l10n.masterRoomNoRequests,
                style: CantaeTypography.body.copyWith(color: colors.text2),
              ),
            for (final person in state.requests)
              JoinRequestRow(
                key: ValueKey(person.id.value),
                name: person.name,
                memberRole: person.memberRole,
                roomFull: state.roomFull,
                onApprove: () => notifier.approve(person.id),
                onApproveAsVisitor: () =>
                    notifier.approve(person.id, asVisitor: true),
                onReject: () => notifier.reject(person.id),
              ),
          ],
        ),
      ),
    );
  }
}
