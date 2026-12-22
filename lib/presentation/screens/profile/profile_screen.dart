import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/local_profile.dart';
import '../../formatting/file_size_format.dart';
import '../../providers/profile_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../theme/voice_part_colors.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/cantae_switch.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/naipe_labels.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/toast.dart';
import 'profile_photo_avatar.dart';

const _saveFailed = 'Não deu para salvar. Tente de novo.';

/// Perfil e Preferências (UI_SPEC §6.13, PRF-12..22, PRF-45): the profile
/// card, Aparência, "Nas salas, mostrar" and the way into Seus dados. No
/// primary action: every change saves on its own, with a toast.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const Key naipeDotKey = ValueKey('profile-naipe-dot');
  static const Key yourDataRowKey = ValueKey('profile-your-data-row');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final profile = ref.watch(profileProvider);

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: 'Biblioteca',
        onTap: () => context.goNamed('library'),
      ),
      body: profile.when(
        skipLoadingOnReload: true,
        loading: () => Center(
          child: Text(
            'Carregando seu perfil…',
            style: CantaeTypography.body.copyWith(color: colors.text2),
          ),
        ),
        error: (_, __) => Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: CantaeSpacing.space5),
            child: InlineBanner(
              variant: InlineBannerVariant.error,
              title: 'Não deu para abrir seu perfil.',
              actionLabel: 'Tentar de novo',
              onAction: () => ref.read(profileProvider.notifier).reload(),
            ),
          ),
        ),
        data: (p) => _Loaded(profile: p),
      ),
    );
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.profile});

  final LocalProfile profile;

  static const _themes = [
    SegmentedOption(label: 'Claro', value: ThemeChoice.light),
    SegmentedOption(label: 'Escuro', value: ThemeChoice.dark),
    SegmentedOption(label: 'Sistema', value: ThemeChoice.system),
  ];

  static String _help(ThemeChoice c) => switch (c) {
        ThemeChoice.light => 'Fundo claro sempre.',
        ThemeChoice.dark => 'Fundo escuro, bom para ensaiar com pouca luz.',
        ThemeChoice.system => 'Segue o tema do celular.',
      };

  static String _applied(ThemeChoice c) => switch (c) {
        ThemeChoice.light => 'Tema claro aplicado.',
        ThemeChoice.dark => 'Tema escuro aplicado.',
        ThemeChoice.system => 'Tema do sistema aplicado.',
      };

  Future<void> _setTheme(
    BuildContext context,
    WidgetRef ref,
    ThemeChoice choice,
  ) async {
    final failed = await ref.read(profileProvider.notifier).setTheme(choice);
    if (!context.mounted) return;
    Toast.show(context, failed == null ? _applied(choice) : _saveFailed);
  }

  Future<void> _setShowName(
    BuildContext context,
    WidgetRef ref,
    bool show,
  ) async {
    final failed = await ref.read(profileProvider.notifier).setShowName(show);
    if (!context.mounted) return;
    Toast.show(
      context,
      failed != null
          ? _saveFailed
          : show
              ? 'Meu nome visível nas salas.'
              : 'Meu nome oculto nas salas.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final usage = ref.watch(storageUsageProvider).valueOrNull;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space4),
      children: [
        Text(
          'Perfil',
          style: CantaeTypography.titlePage.copyWith(color: colors.text),
        ),
        const SizedBox(height: CantaeSpacing.space5),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ProfilePhotoAvatar(
                    name: profile.displayName,
                    photoFile: profile.photoFile,
                    size: ProfileAvatar.large,
                  ),
                  const SizedBox(width: CantaeSpacing.space4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.displayName ?? '',
                          style: CantaeTypography.listTitle
                              .copyWith(color: colors.text),
                        ),
                        const SizedBox(height: CantaeSpacing.space1),
                        _NaipeLine(profile: profile),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CantaeSpacing.space3),
              TonalButton(
                label: 'Editar',
                onPressed: () => context.goNamed('profile-edit'),
              ),
            ],
          ),
        ),
        const _Label('Aparência'),
        SegmentedControl<ThemeChoice>(
          options: _themes,
          selected: profile.themeChoice,
          onChanged: (c) => _setTheme(context, ref, c),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        Text(
          _help(profile.themeChoice),
          style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
        ),
        const _Label('Nas salas, mostrar'),
        _Card(
          child: CantaeSwitch(
            label: 'Meu nome',
            value: profile.showNameInRooms,
            onChanged: (v) => _setShowName(context, ref, v),
          ),
        ),
        const _Label('Seus dados'),
        Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
          child: InkWell(
            key: ProfileScreen.yourDataRowKey,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
            onTap: () => context.goNamed('your-data'),
            child: Semantics(
              button: true,
              label: usage == null
                  ? 'Privacidade e exclusão'
                  : 'Privacidade e exclusão, ${formatMegabytes(usage.total)}',
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: CantaeSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CantaeSpacing.space4,
                    vertical: CantaeSpacing.space3,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Privacidade e exclusão',
                          style: CantaeTypography.body
                              .copyWith(color: colors.text),
                        ),
                      ),
                      if (usage != null) ...[
                        const SizedBox(width: CantaeSpacing.space2),
                        Text(
                          formatMegabytes(usage.total),
                          style: CantaeTypography.mono
                              .copyWith(color: colors.text2),
                        ),
                      ],
                      const SizedBox(width: CantaeSpacing.space2),
                      Text(
                        '›',
                        style: CantaeTypography.body
                            .copyWith(color: colors.textDisabled),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Color dot and name of the naipe padrão, or "Sem naipe padrão".
class _NaipeLine extends StatelessWidget {
  const _NaipeLine({required this.profile});

  final LocalProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<CantaeColors>()!;
    final style = CantaeTypography.bodySmall.copyWith(color: colors.text2);
    final naipe = profile.defaultNaipe;
    if (naipe == null) return Text('Sem naipe padrão', style: style);
    return Row(
      children: [
        Container(
          key: ProfileScreen.naipeDotKey,
          width: CantaeSpacing.space3,
          height: CantaeSpacing.space3,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                VoicePartColors.of(voicePartForNaipe(naipe), theme.brightness)
                    .background,
          ),
        ),
        const SizedBox(width: CantaeSpacing.space2),
        Flexible(
            child: Text(naipeDisplayName(context.l10n, naipe), style: style)),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Container(
      padding: const EdgeInsets.all(CantaeSpacing.space4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
      ),
      child: child,
    );
  }
}

/// Section label (COMPONENTS `SectionLabel`), with the section gap above.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Padding(
      padding: const EdgeInsets.only(
        top: CantaeSpacing.space6,
        bottom: CantaeSpacing.space2,
      ),
      child: Text(
        text,
        style: CantaeTypography.caption.copyWith(
          color: colors.text2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
