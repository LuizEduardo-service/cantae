import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/session/ids.dart';
import '../../../domain/session/participant_session.dart' show MemberRole;
import '../../../l10n/l10n.dart';
import '../../providers/host_room_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/join_request_row.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/room_code_display.dart';
import '../../widgets/room_person_row.dart';
import '../../widgets/status_pill.dart';
import '../room/display_name_sheet.dart';
import 'song_choice_sheet.dart';

/// Criar sala (UI_SPEC §6.7, ROOM-01, ROOM-05..21).
class RoomCreateScreen extends ConsumerStatefulWidget {
  const RoomCreateScreen({super.key, this.songId});

  /// Song preselected when coming from the Detalhe (ROOM-07).
  final String? songId;

  @override
  ConsumerState<RoomCreateScreen> createState() => _RoomCreateScreenState();
}

class _RoomCreateScreenState extends ConsumerState<RoomCreateScreen> {
  bool _named = false;

  HostRoomNotifier get _notifier => ref.read(hostRoomProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askName());
  }

  Future<void> _askName() async {
    final name = await DisplayNameSheet.ensure(context, ref, asMaster: true);
    if (!mounted) return;
    if (name == null) {
      context.pop();
      return;
    }
    setState(() => _named = true);
    await _notifier.start(masterName: name, songId: widget.songId);
  }

  /// Cancelar / system back (ROOM-18, ROOM-19).
  Future<void> _leave() async {
    final state = ref.read(hostRoomProvider);
    if (state.status == HostRoomStatus.ready && state.people.hasPeople) {
      final confirmed = await ConfirmSheet.show(
        context,
        title: context.l10n.roomCreateEndTitle,
        message: context.l10n.roomCreateEndMessage,
        safeLabel: context.l10n.stayInRoom,
        destructiveLabel: context.l10n.roomCreateEnd,
      );
      if (!confirmed) return;
    }
    await _notifier.end();
    // Back to whoever opened it: the Ensaiar tab or the Detalhe (NAV-17).
    if (mounted) context.pop();
  }

  Future<void> _chooseSong(String? currentId) async {
    final choice = await SongChoiceSheet.show(context, currentId: currentId);
    if (choice != null) await _notifier.chooseSong(choice.song);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(hostRoomProvider);
    final ready = _named && state.status == HostRoomStatus.ready;

    final Widget body = switch (state.status) {
      _ when !_named => const SizedBox.shrink(),
      HostRoomStatus.generating => const _Generating(),
      HostRoomStatus.permissionDenied => Center(
          child: InlineBanner(
            variant: InlineBannerVariant.error,
            title: context.l10n.noLocalNetworkTitle,
            message: context.l10n.noLocalNetworkMessage,
            actionLabel: context.l10n.openSettings,
            onAction: _notifier.openSettings,
          ),
        ),
      HostRoomStatus.failed => Center(
          child: InlineBanner(
            variant: InlineBannerVariant.error,
            title: context.l10n.roomCreateFailedTitle,
            message: context.l10n.roomCreateFailedMessage,
            actionLabel: context.l10n.tryAgain,
            onAction: _notifier.retry,
          ),
        ),
      HostRoomStatus.ready => _Room(
          state: state,
          onChooseSong: () => _chooseSong(state.songId),
          onApprove: _notifier.approve,
          onApproveAsVisitor: (id) => _notifier.approve(id, asVisitor: true),
          onReject: _notifier.reject,
        ),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: CantaeScaffold(
        topLeft: NavPill(
          variant: NavPillVariant.cancel,
          label: context.l10n.cancel,
          onTap: _leave,
        ),
        topRight: ready
            ? StatusPill(
                label: context.l10n.roomCreateVisible,
                variant: StatusPillVariant.synced,
              )
            : null,
        body: body,
        footer: PrimaryButton(
          label: context.l10n.roomCreateStart,
          onPressed: ready ? () => context.goNamed('room-host') : null,
        ),
      ),
    );
  }
}

class _Generating extends StatelessWidget {
  const _Generating();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: CantaeSpacing.space4),
            Text(
              context.l10n.roomCreateGenerating,
              style: CantaeTypography.body.copyWith(color: colors.text2),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ready room: code, song, requests and people (ROOM-05..16).
class _Room extends StatelessWidget {
  const _Room({
    required this.state,
    required this.onChooseSong,
    required this.onApprove,
    required this.onApproveAsVisitor,
    required this.onReject,
  });

  final HostRoomState state;
  final VoidCallback onChooseSong;
  final void Function(ParticipantId id) onApprove;
  final void Function(ParticipantId id) onApproveAsVisitor;
  final void Function(ParticipantId id) onReject;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final people = state.people;
    final song = state.songName;
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.only(top: CantaeSpacing.space4),
      children: [
        RoomCodeDisplay(code: state.code ?? ''),
        const SizedBox(height: CantaeSpacing.space6),
        HostSectionLabel(l10n.roomCreateSongSection),
        Text(
          song ?? l10n.roomCreateNoSong,
          style: CantaeTypography.body
              .copyWith(color: song == null ? colors.text2 : colors.text),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        TonalButton(
          label:
              song == null ? l10n.roomCreateChooseSong : l10n.roomCreateChange,
          semanticLabel: song == null
              ? l10n.roomCreateChooseSong
              : l10n.roomCreateChangeSong,
          onPressed: onChooseSong,
        ),
        const SizedBox(height: CantaeSpacing.space6),
        HostPeopleSections(
          people: people,
          onApprove: onApprove,
          onApproveAsVisitor: onApproveAsVisitor,
          onReject: onReject,
        ),
      ],
    );
  }
}

/// "Pedindo para entrar · N" and "Na sala · N de 8" on Criar sala
/// (ROOM-10..16).
class HostPeopleSections extends StatelessWidget {
  const HostPeopleSections({
    super.key,
    required this.people,
    required this.onApprove,
    required this.onApproveAsVisitor,
    required this.onReject,
  });

  final HostPeople people;
  final void Function(ParticipantId id) onApprove;

  /// "Aprovar como visitante", offered for a Cantor request (VIS-09).
  final void Function(ParticipantId id) onApproveAsVisitor;
  final void Function(ParticipantId id) onReject;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (people.pending.isNotEmpty) ...[
          HostSectionLabel(l10n.roomCreateAsking(people.pending.length)),
          for (final person in people.pending)
            JoinRequestRow(
              name: person.name,
              memberRole: person.memberRole,
              roomFull: people.isFull,
              onApprove: () => onApprove(person.id),
              onApproveAsVisitor: () => onApproveAsVisitor(person.id),
              onReject: () => onReject(person.id),
            ),
          const SizedBox(height: CantaeSpacing.space6),
        ] else if (people.members.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: CantaeSpacing.space6),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                l10n.roomCreateNobodyAsked,
                style: CantaeTypography.body.copyWith(color: colors.text2),
              ),
            ),
          ),
        HostSectionLabel(l10n.roomCreateInRoom(people.members.length)),
        RoomPersonRow(name: l10n.roomCreateYou, role: l10n.roomCreateMaster),
        for (final person in people.members)
          RoomPersonRow(
            name: person.name,
            role: person.memberRole == MemberRole.visitor
                ? l10n.roleVisitor
                : l10n.roomCreateSinger,
          ),
      ],
    );
  }
}

class HostSectionLabel extends StatelessWidget {
  const HostSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: CantaeSpacing.space2),
      child: Semantics(
        container: true,
        header: true,
        child: Text(
          text,
          style: CantaeTypography.caption.copyWith(color: colors.text2),
        ),
      ),
    );
  }
}
