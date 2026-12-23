import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/entities/song.dart';
import '../../../domain/entities/song_origin.dart';
import '../../providers/library_providers.dart';
import '../../providers/profile_notifier.dart';
import '../../providers/room_exit_notice.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/search_field.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/song_row.dart';
import '../../widgets/toast.dart';
import '../profile/profile_photo_avatar.dart';

/// The Biblioteca (library) screen — the app's home screen. Covers all 5
/// states from `spec.md`'s P1 story: loading, populated, empty,
/// filtered-empty, error. See `docs/design/UI_SPEC.md` §6.2/§6.2b.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(songsProvider);

    return _RoomExitNoticeToast(
        child: CantaeScaffold(
      title: 'Biblioteca',
      topRight: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NavPill(
            variant: NavPillVariant.action,
            label: 'Importar',
            onTap: () => context.goNamed('package-import'),
          ),
          const SizedBox(width: CantaeSpacing.space2),
          _AvatarButton(onTap: () => context.goNamed('profile')),
        ],
      ),
      body: songsAsync.when(
        loading: () => const _LoadingBody(),
        error: (error, stackTrace) =>
            _ErrorBody(onRetry: () => ref.invalidate(songsProvider)),
        data: (songs) {
          if (songs.isEmpty) {
            return _EmptyBody(
              onCreateSong: () => context.goNamed('song-create'),
              onOpenPackage: () => context.goNamed('package-import'),
              onJoinRoom: () => context.goNamed('room-join'),
            );
          }
          return const _PopulatedBody();
        },
      ),
      footer: songsAsync.maybeWhen(
        data: (songs) => songs.isEmpty ? null : _buildFooter(context),
        orElse: () => _buildFooter(context),
      ),
    ));
  }

  Widget _buildFooter(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SecondaryButton(
            label: 'Entrar em sala',
            onPressed: () => context.goNamed('room-join'),
          ),
        ),
        const SizedBox(width: CantaeSpacing.space3),
        Expanded(
          child: PrimaryButton(
            label: 'Criar sala',
            onPressed: () => context.goNamed('room-create'),
          ),
        ),
      ],
    );
  }
}

/// Says why the person is back here after a room closed on its own ("O
/// Mestre encerrou a sala.", "Não deu para voltar à sala."), once: the
/// closing room screen could not show it (REH-50, REH-55).
class _RoomExitNoticeToast extends ConsumerStatefulWidget {
  const _RoomExitNoticeToast({required this.child});

  final Widget child;

  @override
  ConsumerState<_RoomExitNoticeToast> createState() =>
      _RoomExitNoticeToastState();
}

class _RoomExitNoticeToastState extends ConsumerState<_RoomExitNoticeToast> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  void _show() {
    if (!mounted) return;
    final notice = ref.read(roomExitNoticeProvider);
    if (notice == null) return;
    ref.read(roomExitNoticeProvider.notifier).state = null;
    Toast.show(context, notice);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(roomExitNoticeProvider, (_, next) {
      if (next != null) _show();
    });
    return widget.child;
  }
}

/// The profile's photo or initial (PRF-12); opens Perfil.
class _AvatarButton extends ConsumerWidget {
  const _AvatarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    return Semantics(
      button: true,
      label: 'Perfil',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: ProfilePhotoAvatar(
            name: profile?.displayName,
            photoFile: profile?.photoFile,
          ),
        ),
      ),
    );
  }
}

void _noop(String _) {}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SearchField(enabled: false, onChanged: _noop),
        const SizedBox(height: CantaeSpacing.space4),
        Expanded(
          child: ListView.separated(
            itemCount: 5,
            separatorBuilder: (_, __) =>
                const SizedBox(height: CantaeSpacing.space2),
            itemBuilder: (context, index) => const _SkeletonRow(),
          ),
        ),
      ],
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: colors.fillMuted,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusSm),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: CantaeSpacing.space4),
        child: InlineBanner(
          variant: InlineBannerVariant.error,
          title: 'Não foi possível carregar sua biblioteca',
          message: 'Verifique o armazenamento do aparelho e tente de novo.',
          actionLabel: 'Tentar de novo',
          onAction: onRetry,
        ),
      ),
    );
  }
}

class _EmptyBody extends StatelessWidget {
  const _EmptyBody({
    required this.onCreateSong,
    required this.onOpenPackage,
    required this.onJoinRoom,
  });

  final VoidCallback onCreateSong;
  final VoidCallback onOpenPackage;
  final VoidCallback onJoinRoom;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    // Centered when it fits; scrolls when the bar and a large font leave too
    // little height.
    return CustomScrollView(slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Column(
          children: [
            Expanded(
              child: EmptyState(
                icon: Icons.library_music_outlined,
                title: 'Nenhuma música ainda',
                message:
                    'Cadastre sua primeira música ou importe um pacote .cantae '
                    'para começar.',
                primaryLabel: 'Cadastrar primeira música',
                onPrimary: onCreateSong,
                secondaryLabel: 'Abrir pacote .cantae',
                onSecondary: onOpenPackage,
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(CantaeSpacing.space4),
              margin: const EdgeInsets.only(bottom: CantaeSpacing.space4),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tem ensaio rolando por perto?',
                    style: CantaeTypography.bodySmall.copyWith(
                      color: colors.textBody,
                    ),
                  ),
                  const SizedBox(height: CantaeSpacing.space3),
                  SecondaryButton(
                      label: 'Entrar em sala', onPressed: onJoinRoom),
                ],
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}

class _PopulatedBody extends ConsumerStatefulWidget {
  const _PopulatedBody();

  @override
  ConsumerState<_PopulatedBody> createState() => _PopulatedBodyState();
}

class _PopulatedBodyState extends ConsumerState<_PopulatedBody> {
  late final TextEditingController _search =
      TextEditingController(text: ref.read(searchQueryProvider));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final query = ref.watch(searchQueryProvider);
    final origin = ref.watch(originFilterProvider);
    final sortOrder = ref.watch(sortOrderProvider);
    final visible = ref.watch(visibleSongsProvider).value ?? const <Song>[];
    final highlightedId = ref.watch(highlightedSongIdProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          controller: _search,
          onChanged: (value) =>
              ref.read(searchQueryProvider.notifier).state = value,
        ),
        const SizedBox(height: CantaeSpacing.space3),
        SegmentedControl<SongOrigin?>(
          options: const [
            SegmentedOption(label: 'Todas', value: null),
            SegmentedOption(label: 'Criadas', value: SongOrigin.created),
            SegmentedOption(label: 'Recebidas', value: SongOrigin.received),
          ],
          selected: origin,
          onChanged: (value) =>
              ref.read(originFilterProvider.notifier).state = value,
        ),
        const SizedBox(height: CantaeSpacing.space3),
        Row(
          children: [
            Text(
              '${visible.length} músicas',
              style: CantaeTypography.caption.copyWith(color: colors.text2),
            ),
            const SizedBox(width: CantaeSpacing.space3),
            Expanded(
              child: SegmentedControl<LibrarySortOrder>(
                options: const [
                  SegmentedOption(
                    label: 'Nome (A-Z)',
                    value: LibrarySortOrder.name,
                  ),
                  SegmentedOption(
                    label: 'Último ensaio',
                    value: LibrarySortOrder.lastRehearsed,
                  ),
                ],
                selected: sortOrder,
                onChanged: (value) =>
                    ref.read(sortOrderProvider.notifier).state = value,
              ),
            ),
          ],
        ),
        const SizedBox(height: CantaeSpacing.space3),
        Expanded(
          child: visible.isEmpty
              ? _FilteredEmptyBody(
                  query: query,
                  onClear: () {
                    _search.clear();
                    ref.read(searchQueryProvider.notifier).state = '';
                    ref.read(originFilterProvider.notifier).state = null;
                  },
                )
              : ListView.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: colors.divider),
                  itemBuilder: (context, index) {
                    final song = visible[index];
                    return SongRow(
                      song: song,
                      highlighted: song.id == highlightedId,
                      onTap: () => context.goNamed(
                        'song-detail',
                        pathParameters: {'id': song.id},
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FilteredEmptyBody extends StatelessWidget {
  const _FilteredEmptyBody({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    // SPEC_DEVIATION: spec.md's AC only defines the exact copy for the
    // search-query case ("Nada encontrado para "{query}""). The
    // origin-filter-only case (e.g. "Recebidas" with no received songs) has
    // no defined copy — a spec-precision gap — so it falls back to the same
    // message without the quoted query.
    final message =
        query.isEmpty ? 'Nada encontrado' : 'Nada encontrado para "$query"';

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            style: CantaeTypography.body.copyWith(color: colors.textBody),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          Semantics(
            button: true,
            label: 'Limpar busca',
            child: InkWell(
              onTap: onClear,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: CantaeSpacing.minTouchTarget,
                  minHeight: CantaeSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CantaeSpacing.space3,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      'Limpar busca',
                      style:
                          CantaeTypography.label.copyWith(color: colors.accent),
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
