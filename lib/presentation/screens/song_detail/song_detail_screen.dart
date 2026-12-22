import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/core/failures.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/entities/song_track.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/entities/song_origin.dart';
import '../../providers/library_providers.dart';
import '../../providers/rehearsal_providers.dart';
import '../../providers/song_detail_providers.dart';
import '../../providers/song_export_notifier.dart';
import '../../providers/song_repository_provider.dart';
import '../../providers/studio_notifier.dart';
import '../../providers/studio_providers.dart';
import '../../providers/track_upload_providers.dart';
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
import '../../widgets/toast.dart';
import '../../widgets/voice_part_badge.dart';
import '../../widgets/naipe_labels.dart';

const List<Naipe> _standardNaipes = [
  Naipe.soprano,
  Naipe.contralto,
  Naipe.tenor,
  Naipe.bass,
];

/// Hub for one música — `UI_SPEC.md` §6.3. All states/modes live in this one
/// file (same precedent as `library-screen`'s `LibraryScreen`).
class SongDetailScreen extends ConsumerStatefulWidget {
  const SongDetailScreen({super.key, required this.songId});

  final String songId;

  @override
  ConsumerState<SongDetailScreen> createState() => _SongDetailScreenState();
}

class _SongDetailScreenState extends ConsumerState<SongDetailScreen> {
  String? _deleteError;

  Future<void> _handleDelete(BuildContext context, Song song) async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: context.l10n.deleteSongTitle,
      message: context.l10n.cannotBeUndone,
      safeLabel: context.l10n.cancel,
      destructiveLabel: context.l10n.deletePermanently,
    );
    if (!confirmed) return;

    final repository = ref.read(songRepositoryProvider);
    final result = await repository.delete(song.id);
    if (result.isFailure) {
      setState(() => _deleteError = context.l10n.deleteSongFailed);
      return;
    }
    // The rows cascade with the song; the draft folder does not (STU-54).
    await ref.read(studioDraftRepositoryProvider).discard(song.id);
    await ref.read(libraryFileReleaserProvider).release([
      for (final track in song.tracks) track.filePath,
      if (song.playbackTrack case final playback?) playback.filePath,
    ]);
    ref.invalidate(songsProvider);
    if (context.mounted) context.goNamed('library');
  }

  @override
  Widget build(BuildContext context) {
    final songAsync = ref.watch(songByIdProvider(widget.songId));

    return songAsync.when(
      loading: () => const _StateScaffold(body: _LoadingBody()),
      error: (_, __) => _StateScaffold(
        body: _ErrorBody(
          onRetry: () => ref.invalidate(songByIdProvider(widget.songId)),
        ),
      ),
      data: (result) => result.when(
        success: (song) => _HubScaffold(
          song: song,
          deleteError: _deleteError,
          onDelete: () => _handleDelete(context, song),
        ),
        failure: (failure) => _StateScaffold(
          body: failure is NotFoundFailure
              ? const _NotFoundBody()
              : _ErrorBody(
                  onRetry: () =>
                      ref.invalidate(songByIdProvider(widget.songId)),
                ),
        ),
      ),
    );
  }
}

/// Shared shell for the non-populated states (carregando / não encontrada /
/// erro): just a back `NavPill` and the body — no naipes, no rodapé.
class _StateScaffold extends StatelessWidget {
  const _StateScaffold({required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: context.l10n.library,
        onTap: () => context.goNamed('library'),
      ),
      body: body,
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(color: colors.accent),
      ),
    );
  }
}

class _NotFoundBody extends StatelessWidget {
  const _NotFoundBody();

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.search_off,
      title: context.l10n.songNotFoundTitle,
      message: context.l10n.songNotFoundBody,
      primaryLabel: context.l10n.backToLibrary,
      onPrimary: () => context.goNamed('library'),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: InlineBanner(
        variant: InlineBannerVariant.error,
        title: context.l10n.songOpenFailedTitle,
        message: context.l10n.songOpenFailedBody,
        actionLabel: context.l10n.tryAgain,
        onAction: onRetry,
      ),
    );
  }
}

/// The populated hub — header, naipes, "Preparar" (hidden for `received`),
/// rodapé, and the exclusão flow.
class _HubScaffold extends StatelessWidget {
  const _HubScaffold({
    required this.song,
    required this.deleteError,
    required this.onDelete,
  });

  final Song song;
  final String? deleteError;
  final VoidCallback onDelete;

  Set<Naipe> get _coveredNaipes =>
      song.tracks.where((t) => !t.isPlayback).map((t) => t.naipe).toSet();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final covered = _coveredNaipes;
    final isReadOnly = song.origin == SongOrigin.received;

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: context.l10n.library,
        onTap: () => context.goNamed('library'),
      ),
      topRight: _ExportPill(song: song),
      body: ListView(
        children: [
          const SizedBox(height: CantaeSpacing.space4),
          Text(
            song.name,
            style: CantaeTypography.titlePage.copyWith(color: colors.text),
          ),
          const SizedBox(height: CantaeSpacing.space1),
          Text(
            '${song.author} · '
            '${isReadOnly ? context.l10n.songOriginReceived : context.l10n.songOriginCreated}'
            '${song.isComplete ? '' : context.l10n.songIncompleteSuffix}',
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
          _DraftBanner(songId: song.id),
          const SizedBox(height: CantaeSpacing.space6),
          _SectionLabel(context.l10n.naipesHeading),
          const SizedBox(height: CantaeSpacing.space2),
          for (final naipe in _standardNaipes)
            _NaipeRow(
              naipe: naipe,
              hasTrack: covered.contains(naipe),
              showUploadAction: !isReadOnly,
              onUpload: () => context.goNamed(
                'track-upload',
                pathParameters: {'id': song.id},
                queryParameters: {'naipe': naipe.name},
              ),
            ),
          // Custom naipes (UPL-16): name + neutral badge with the initial.
          for (final track in song.tracks.where((t) => t.customNaipe != null))
            _CustomNaipeRow(track: track),
          if (!isReadOnly) ...[
            const SizedBox(height: CantaeSpacing.space6),
            _SectionLabel(context.l10n.prepareHeading),
            const SizedBox(height: CantaeSpacing.space2),
            _PreparaRow(
              label: context.l10n.cutInStudio,
              onTap: () => context.goNamed(
                'studio',
                pathParameters: {'id': song.id},
              ),
            ),
            _PreparaRow(
              label: context.l10n.alignEntries,
              onTap: () => context.goNamed(
                'track-align',
                pathParameters: {'id': song.id},
              ),
            ),
            _PreparaRow(
              label: song.lyrics.isEmpty
                  ? context.l10n.syncLyricsNone
                  : context.l10n.syncLyricsLines(song.lyrics.length),
              onTap: () => context.goNamed(
                'lyrics-editor',
                pathParameters: {'id': song.id},
              ),
            ),
            _HistoryRow(songId: song.id),
          ],
          // PRD UX §6.16: history is for every role, so a received song
          // keeps it even though "Preparar" is hidden.
          if (isReadOnly) ...[
            const SizedBox(height: CantaeSpacing.space6),
            _SectionLabel(context.l10n.rehearsalsHeading),
            const SizedBox(height: CantaeSpacing.space2),
            _HistoryRow(songId: song.id),
          ],
          const SizedBox(height: CantaeSpacing.space6),
          if (deleteError != null) ...[
            InlineBanner(
              variant: InlineBannerVariant.error,
              title: context.l10n.deleteFailedTitle,
              message: deleteError,
            ),
            const SizedBox(height: CantaeSpacing.space3),
          ],
          DestructiveButton(
            label: context.l10n.deleteFromSong,
            onPressed: onDelete,
          ),
          const SizedBox(height: CantaeSpacing.space4),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: Consumer(
              builder: (context, ref, _) => SecondaryButton(
                label: context.l10n.rehearseAlone,
                onPressed: () => openSoloPlayer(context, ref, song.id),
              ),
            ),
          ),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: PrimaryButton(
              label: context.l10n.rehearseGroup,
              onPressed: () => context.goNamed(
                'room-create',
                queryParameters: {'songId': song.id},
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Exportar" (PKG-01..04, PKG-08): builds the pack and opens the share
/// sheet. While the pack is prepared it reads "Preparando pacote…",
/// disabled, as a live region; a song without tracks or a failed pack says
/// so in a toast.
class _ExportPill extends ConsumerStatefulWidget {
  const _ExportPill({required this.song});

  final Song song;

  @override
  ConsumerState<_ExportPill> createState() => _ExportPillState();
}

class _ExportPillState extends ConsumerState<_ExportPill> {
  StreamSubscription<SongExportEvent>? _events;

  @override
  void initState() {
    super.initState();
    _events = ref
        .read(songExportProvider(widget.song.id).notifier)
        .events
        .listen(_onEvent);
  }

  void _onEvent(SongExportEvent event) {
    final message = switch (event) {
      SongExportEvent.noTracks => context.l10n.exportNeedsTrack,
      SongExportEvent.failed => context.l10n.exportFailed,
      SongExportEvent.dismissed || SongExportEvent.done => null,
    };
    if (message != null && mounted) Toast.show(context, message);
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preparing = ref.watch(songExportProvider(widget.song.id)) ==
        SongExportStatus.preparing;
    return Semantics(
      liveRegion: preparing,
      child: NavPill(
        variant: NavPillVariant.action,
        label: preparing ? context.l10n.exportPreparing : context.l10n.export,
        onTap: preparing
            ? null
            : () => ref
                .read(songExportProvider(widget.song.id).notifier)
                .export(widget.song),
      ),
    );
  }
}

/// "Você tem um corte em andamento." while the song has a Studio draft
/// (STU-51, STU-52): "Retomar corte" opens the Studio, "Descartar" asks
/// first.
class _DraftBanner extends ConsumerWidget {
  const _DraftBanner({required this.songId});

  final String songId;

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: context.l10n.discardCutTitle,
      message: context.l10n.discardCutBody,
      safeLabel: context.l10n.cancel,
      destructiveLabel: context.l10n.discard,
    );
    if (!confirmed) return;
    await ref.read(studioDraftRepositoryProvider).discard(songId);
    ref.invalidate(studioDraftExistsProvider(songId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasDraft =
        ref.watch(studioDraftExistsProvider(songId)).valueOrNull ?? false;
    if (!hasDraft) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: CantaeSpacing.space4),
      child: InlineBanner(
        variant: InlineBannerVariant.warning,
        title: context.l10n.cutInProgress,
        actionLabel: context.l10n.resumeCut,
        onAction: () =>
            context.goNamed('studio', pathParameters: {'id': songId}),
        secondaryActionLabel: context.l10n.discard,
        onSecondaryAction: () => unawaited(_discard(context, ref)),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Text(
      label,
      style: CantaeTypography.caption.copyWith(color: colors.text2),
    );
  }
}

class _NaipeRow extends StatelessWidget {
  const _NaipeRow({
    required this.naipe,
    required this.hasTrack,
    required this.showUploadAction,
    required this.onUpload,
  });

  final Naipe naipe;
  final bool hasTrack;
  final bool showUploadAction;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space2),
      child: Row(
        children: [
          VoicePartBadge(
            variant: hasTrack
                ? VoicePartBadgeVariant.filled
                : VoicePartBadgeVariant.missing,
            part: voicePartForNaipe(naipe),
          ),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: Text(
              naipeDisplayName(context.l10n, naipe),
              style: CantaeTypography.body.copyWith(color: colors.text),
            ),
          ),
          if (!hasTrack && showUploadAction)
            Semantics(
              container: true,
              button: true,
              label: context.l10n.uploadTrackOf(
                naipeDisplayName(context.l10n, naipe),
              ),
              child: InkWell(
                onTap: onUpload,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: CantaeSpacing.minTouchTarget,
                    minHeight: CantaeSpacing.minTouchTarget,
                  ),
                  child: Align(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: ExcludeSemantics(
                      child: Text(
                        context.l10n.uploadTrack,
                        style: CantaeTypography.label
                            .copyWith(color: colors.accent),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomNaipeRow extends StatelessWidget {
  const _CustomNaipeRow({required this.track});

  final SongTrack track;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space2),
      child: Row(
        children: [
          NaipeBadge(naipe: track.naipe, customNaipe: track.customNaipe),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: Text(
              trackDisplayName(context.l10n, track),
              style: CantaeTypography.body.copyWith(color: colors.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Ensaios anteriores (N)" (rehearsal-history HIST-08).
class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({required this.songId});

  final String songId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(rehearsalLogsProvider(songId)).valueOrNull?.when(
          success: (logs) => logs.length,
          failure: (_) => 0,
        );
    return _PreparaRow(
      label: count == null || count == 0
          ? context.l10n.pastRehearsals
          : context.l10n.pastRehearsalsCount(count),
      onTap: () => context.goNamed(
        'song-history',
        pathParameters: {'id': songId},
      ),
    );
  }
}

class _PreparaRow extends StatelessWidget {
  const _PreparaRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CantaeTypography.body.copyWith(color: colors.text),
                ),
              ),
              Icon(Icons.chevron_right, color: colors.text2),
            ],
          ),
        ),
      ),
    );
  }
}
