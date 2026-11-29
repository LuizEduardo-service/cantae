import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/rehearsal_room/rehearsal_host.dart';
import '../../../domain/audio/lyric_cursor.dart';
import '../../../domain/entities/lyric_line.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/rehearsal_room/room_mix_plan.dart';
import '../../providers/master_room_notifier.dart';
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
import '../../widgets/mix_slider.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/naipe_selector.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/participant_row.dart';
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
      if (mounted && !ref.read(masterRoomProvider).inRoom) {
        context.goNamed('library');
      }
    });
  }

  @override
  void dispose() {
    unawaited(_toasts?.cancel());
    super.dispose();
  }

  /// "Encerrar" and system back (REH-53/54).
  Future<void> _end() async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: 'Encerrar a sala?',
      message: 'Todos saem e o áudio para.',
      safeLabel: 'Continuar na sala',
      destructiveLabel: 'Encerrar sala',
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
      if (was == true && !now) context.goNamed('library');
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
        topLeft: _RoomTitle(code: state.code ?? ''),
        topRight: requests == 0
            ? null
            : NavPill(
                variant: NavPillVariant.action,
                label: requests == 1
                    ? '1 pedido para entrar'
                    : '$requests pedidos para entrar',
                onTap: _openRequests,
              ),
        body: !state.inRoom || view == null
            ? const SizedBox.shrink()
            : _Body(
                state: state,
                view: view,
                notifier: _notifier,
                onChooseSong: () => _chooseSong(view.song?.id),
              ),
        footer: _Footer(state: state, notifier: _notifier, onEnd: _end),
      ),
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
        'Sala $code',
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
  });

  final MasterRoomState state;
  final RehearsalHostView view;
  final MasterRoomNotifier notifier;
  final VoidCallback onChooseSong;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final song = view.song;
    final weak = state.weakBanner;
    final listening = song != null && view.localReady;

    return ListView(
      padding: const EdgeInsets.only(
        top: CantaeSpacing.space4,
        bottom: CantaeSpacing.space4,
      ),
      children: [
        Semantics(
          header: true,
          child: Text(
            song?.name ?? 'Escolha a música do ensaio',
            style: CantaeTypography.titlePage.copyWith(color: colors.text),
          ),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        if (song != null)
          _Summary(state: state, position: notifier.position)
        else ...[
          const SizedBox(height: CantaeSpacing.space3),
          TonalButton(label: 'Escolher música', onPressed: onChooseSong),
        ],
        if (song != null && view.localLoadFailed) ...[
          const SizedBox(height: CantaeSpacing.space4),
          InlineBanner(
            variant: InlineBannerVariant.error,
            title: 'Uma faixa desta música não abre neste aparelho.',
            message: 'Escolha outra música para o ensaio.',
            actionLabel: 'Trocar música',
            onAction: onChooseSong,
          ),
        ] else if (song != null && state.canChangeSong) ...[
          const SizedBox(height: CantaeSpacing.space3),
          TonalButton(label: 'Trocar música', onPressed: onChooseSong),
        ],
        if (weak != null) ...[
          const SizedBox(height: CantaeSpacing.space4),
          Semantics(
            liveRegion: true,
            child: InlineBanner(
              variant: InlineBannerVariant.warning,
              title: 'Conexão fraca',
              message: weak,
            ),
          ),
        ],
        const SizedBox(height: CantaeSpacing.space5),
        if (song == null)
          _People(state: state)
        else ...[
          SegmentedControl<MasterTab>(
            options: const [
              SegmentedOption(label: 'Pessoas', value: MasterTab.people),
              SegmentedOption(label: 'Letra', value: MasterTab.lyrics),
            ],
            selected: state.tab,
            onChanged: notifier.selectTab,
          ),
          const SizedBox(height: CantaeSpacing.space4),
          if (state.tab == MasterTab.people)
            _People(state: state)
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
          ),
        ],
      ],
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

/// "Pessoas": the master and every person, with naipe, state and latency
/// (REH-07/08/09/34/42/51). Without a song there is no state to show yet.
class _People extends StatelessWidget {
  const _People({required this.state});

  final MasterRoomState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final view = state.view!;
    if (view.song == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HostSectionLabel('Na sala · ${view.people.length} de 8'),
          const RoomPersonRow(name: 'Você', role: 'Mestre'),
          for (final person in view.people)
            RoomPersonRow(name: person.name, role: 'Cantor'),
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
        ParticipantRow(
          name: 'Você',
          role: 'Mestre',
          state: self,
          naipe: state.listening.naipe,
        ),
        for (final person in view.people)
          ParticipantRow(
            key: ValueKey(person.id.value),
            name: person.name,
            role: 'Cantor',
            state: _participantState(person.status),
            naipe: person.naipe,
            latencyMs: person.latencyMs,
            weak: person.weak,
          ),
        if (view.people.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: CantaeSpacing.space3),
            child: Text(
              'Ninguém pediu para entrar ainda',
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
  });

  final List<LyricLine> lines;
  final NaipeKey? naipe;
  final ValueListenable<int> position;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    if (lines.isEmpty) {
      return Text(
        'Esta música não tem letra sincronizada.',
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
  });

  final List<NaipeKey> options;
  final RoomListeningState listening;
  final ValueChanged<NaipeKey> onNaipe;
  final ValueChanged<double> onMix;
  final VoidCallback onSilence;

  /// The Tela do Cantor shows the naipe above the lyrics instead.
  final bool showNaipe;

  @override
  Widget build(BuildContext context) {
    final silenced = listening.silenced;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showNaipe) ...[
          RoomNaipePicker(
            options: options,
            selected: listening.naipe,
            onChanged: onNaipe,
          ),
          const SizedBox(height: CantaeSpacing.space4),
        ],
        MixSlider(mix: listening.mix, onChanged: onMix),
        const SizedBox(height: CantaeSpacing.space3),
        Semantics(
          toggled: silenced,
          child: TonalButton(
            label: silenced ? 'Voltar o áudio' : 'Silenciar',
            positive: silenced,
            onPressed: onSilence,
          ),
        ),
      ],
    );
  }
}

/// "Seu naipe" with only the song's naipes and "Escolha seu naipe" until
/// one is chosen (REH-29/30).
class RoomNaipePicker extends StatelessWidget {
  const RoomNaipePicker({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<NaipeKey> options;
  final NaipeKey? selected;
  final ValueChanged<NaipeKey> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HostSectionLabel('Seu naipe'),
        NaipeSelector(
          options: options,
          selected: selected,
          onChanged: onChanged,
        ),
        if (selected == null) ...[
          const SizedBox(height: CantaeSpacing.space2),
          Semantics(
            liveRegion: true,
            child: Text(
              'Escolha seu naipe',
              style: CantaeTypography.body.copyWith(color: colors.text2),
            ),
          ),
        ],
      ],
    );
  }
}

/// "Encerrar" and the one primary action, with why it is off.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.state,
    required this.notifier,
    required this.onEnd,
  });

  final MasterRoomState state;
  final MasterRoomNotifier notifier;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    // Without a song the title already says to pick one.
    final reason = state.song == null ? null : state.actionBlockedReason;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        Row(
          children: [
            Expanded(
              child: DestructiveButton(
                label: 'Encerrar',
                onPressed: state.inRoom ? onEnd : null,
              ),
            ),
            const SizedBox(width: CantaeSpacing.space2),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: state.actionLabel,
                onPressed: state.inRoom && state.actionEnabled
                    ? notifier.primary
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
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
                'Pedidos para entrar',
                style: CantaeTypography.titleSheet.copyWith(color: colors.text),
              ),
            ),
            const SizedBox(height: CantaeSpacing.space4),
            if (state.requests.isEmpty)
              Text(
                'Ninguém pediu para entrar ainda',
                style: CantaeTypography.body.copyWith(color: colors.text2),
              ),
            for (final person in state.requests)
              JoinRequestRow(
                key: ValueKey(person.id.value),
                name: person.name,
                roomFull: state.roomFull,
                onApprove: () => notifier.approve(person.id),
                onReject: () => notifier.reject(person.id),
              ),
          ],
        ),
      ),
    );
  }
}
