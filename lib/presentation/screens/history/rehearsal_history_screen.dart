import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/rehearsal_log.dart';
import '../../formatting/rehearsal_format.dart';
import '../../providers/rehearsal_history_notifier.dart';
import '../../routing/open_solo_player.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/toast.dart';

/// "Ensaios" — `UI_SPEC.md` §6.16: one song's rehearsals on this device.
class RehearsalHistoryScreen extends ConsumerWidget {
  const RehearsalHistoryScreen({super.key, required this.songId});

  final String songId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(rehearsalHistoryProvider(songId));
    final notifier = ref.read(rehearsalHistoryProvider(songId).notifier);
    void back() =>
        context.goNamed('song-detail', pathParameters: {'id': songId});

    switch (state.status) {
      case RehearsalHistoryStatus.loading:
        return _Shell(
            label: context.l10n.back, onBack: back, body: const _Loading());
      case RehearsalHistoryStatus.notFound:
        return _Shell(
          label: context.l10n.library,
          onBack: () => context.goNamed('library'),
          body: EmptyState(
            icon: Icons.search_off,
            title: context.l10n.songNotFoundTitle,
            message: context.l10n.songNotFoundBody,
            primaryLabel: context.l10n.backToLibrary,
            onPrimary: () => context.goNamed('library'),
          ),
        );
      case RehearsalHistoryStatus.error:
        return _Shell(
          label: context.l10n.back,
          onBack: back,
          body: Center(
            child: InlineBanner(
              variant: InlineBannerVariant.error,
              title: context.l10n.historyLoadErrorTitle,
              message: context.l10n.historyLoadErrorBody,
              actionLabel: context.l10n.tryAgain,
              onAction: notifier.retry,
            ),
          ),
        );
      case RehearsalHistoryStatus.ready:
        return _Ready(
          songId: songId,
          state: state,
          notifier: notifier,
          onBack: back,
        );
    }
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.label, required this.onBack, required this.body});

  final String label;
  final VoidCallback onBack;
  final Widget body;

  @override
  Widget build(BuildContext context) => CantaeScaffold(
        topLeft: NavPill(
          variant: NavPillVariant.back,
          label: label,
          onTap: onBack,
        ),
        body: body,
      );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Center(child: CircularProgressIndicator(color: colors.accent));
  }
}

class _Ready extends StatelessWidget {
  const _Ready({
    required this.songId,
    required this.state,
    required this.notifier,
    required this.onBack,
  });

  final String songId;
  final RehearsalHistoryState state;
  final RehearsalHistoryNotifier notifier;
  final VoidCallback onBack;

  Future<void> _confirmDelete(BuildContext context, {required bool all}) async {
    final t = context.l10n;
    final confirmed = await ConfirmSheet.show(
      context,
      title: all ? t.historyDeleteAllTitle : t.historyDeleteSongTitle,
      message: all
          ? t.historyDeleteAllBody
          : t.historyDeleteSongBody(state.songName),
      safeLabel: t.cancel,
      destructiveLabel:
          all ? t.historyDeleteAllAction : t.historyDeleteSongAction,
    );
    if (!confirmed) return;
    final deleted =
        all ? await notifier.deleteAll() : await notifier.deleteForSong();
    if (deleted && context.mounted) Toast.show(context, t.historyDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final hasLogs = state.logs.isNotEmpty;
    final deleteError = state.deleteError;
    final t = context.l10n;

    final header = <Widget>[
      const SizedBox(height: CantaeSpacing.space4),
      Text(
        t.rehearsalsHeading,
        style: CantaeTypography.titlePage.copyWith(color: colors.text),
      ),
      const SizedBox(height: CantaeSpacing.space1),
      Text(
        t.historySubtitle,
        style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
      ),
      const SizedBox(height: CantaeSpacing.space5),
      if (deleteError != null) ...[
        InlineBanner(
          variant: InlineBannerVariant.error,
          title: t.historyDeleteErrorTitle,
          message: deleteError,
        ),
        const SizedBox(height: CantaeSpacing.space4),
      ],
    ];

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: state.songName,
        onTap: onBack,
      ),
      body: hasLogs
          ? ListView.builder(
              itemCount: header.length + 2 + state.logs.length,
              itemBuilder: (context, index) {
                if (index < header.length) return header[index];
                final i = index - header.length;
                if (i == 0) return _Summary(state: state);
                if (i == 1) {
                  return const SizedBox(height: CantaeSpacing.space4);
                }
                return _RehearsalRow(log: state.logs[i - 2]);
              },
            )
          : ListView(
              children: [
                ...header,
                Consumer(
                  builder: (context, ref, _) => EmptyState(
                    icon: Icons.history,
                    title: t.historyEmptyTitle,
                    message: t.historyEmptyBody,
                    primaryLabel: t.rehearseNow,
                    onPrimary: () => openSoloPlayer(context, ref, songId),
                  ),
                ),
              ],
            ),
      footer: hasLogs
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DestructiveButton(
                  label: t.deleteFromSong,
                  onPressed: state.deleting
                      ? null
                      : () => _confirmDelete(context, all: false),
                ),
                const SizedBox(height: CantaeSpacing.space2),
                SecondaryButton(
                  label: t.deleteAll,
                  onPressed: state.deleting
                      ? null
                      : () => _confirmDelete(context, all: true),
                ),
              ],
            )
          : null,
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final RehearsalHistoryState state;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: StatTile(
                value: '${state.count}',
                caption: context.l10n.historyStatRehearsals),
          ),
          const SizedBox(width: CantaeSpacing.space2),
          Expanded(
            child: StatTile(
              value: formatDuration(state.totalDurationMs),
              caption: context.l10n.historyStatTime,
            ),
          ),
          const SizedBox(width: CantaeSpacing.space2),
          Expanded(
            child: StatTile(
                value: '${state.totalLoops}',
                caption: context.l10n.historyStatLoops),
          ),
        ],
      );
}

class _RehearsalRow extends StatelessWidget {
  const _RehearsalRow({required this.log});

  final RehearsalLog log;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final meta = CantaeTypography.bodySmall.copyWith(color: colors.text2);

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formatRehearsalDate(log.startedAt),
              style: CantaeTypography.listTitle.copyWith(color: colors.text),
            ),
            const SizedBox(height: CantaeSpacing.space1),
            Text.rich(
              TextSpan(
                style: meta,
                children: [
                  TextSpan(text: '${context.l10n.soloSubtitle} · '),
                  TextSpan(
                    text: formatDuration(log.durationMs),
                    style: CantaeTypography.mono.copyWith(color: colors.text2),
                  ),
                  TextSpan(text: ' · ${context.l10n.loopCount(log.loopCount)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
