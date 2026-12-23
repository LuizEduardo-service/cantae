import 'dart:math' as math;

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
import '../../widgets/profile_avatar.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/toast.dart';
import 'profile_photo_avatar.dart';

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

    // A tab root: the bar leads away, no "‹" (NAV-16).
    return CantaeScaffold(
      body: profile.when(
        skipLoadingOnReload: true,
        loading: () => Center(
          child: Text(
            context.l10n.profileLoading,
            style: CantaeTypography.body.copyWith(color: colors.text2),
          ),
        ),
        error: (_, __) => Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: CantaeSpacing.space5),
            child: InlineBanner(
              variant: InlineBannerVariant.error,
              title: context.l10n.profileLoadError,
              actionLabel: context.l10n.tryAgain,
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

  static List<SegmentedOption<ThemeChoice>> _themes(AppLocalizations l10n) => [
        SegmentedOption(
            label: l10n.profileThemeLight, value: ThemeChoice.light),
        SegmentedOption(label: l10n.profileThemeDark, value: ThemeChoice.dark),
        SegmentedOption(
            label: l10n.profileThemeSystem, value: ThemeChoice.system),
      ];

  static String _help(AppLocalizations l10n, ThemeChoice c) => switch (c) {
        ThemeChoice.light => l10n.profileThemeLightHelp,
        ThemeChoice.dark => l10n.profileThemeDarkHelp,
        ThemeChoice.system => l10n.profileThemeSystemHelp,
      };

  static String _applied(AppLocalizations l10n, ThemeChoice c) => switch (c) {
        ThemeChoice.light => l10n.profileThemeLightApplied,
        ThemeChoice.dark => l10n.profileThemeDarkApplied,
        ThemeChoice.system => l10n.profileThemeSystemApplied,
      };

  Future<void> _setTheme(
    BuildContext context,
    WidgetRef ref,
    ThemeChoice choice,
  ) async {
    final failed = await ref.read(profileProvider.notifier).setTheme(choice);
    if (!context.mounted) return;
    final l10n = context.l10n;
    Toast.show(context,
        failed == null ? _applied(l10n, choice) : l10n.saveFailedTryAgain);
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
          ? context.l10n.saveFailedTryAgain
          : show
              ? context.l10n.profileNameShown
              : context.l10n.profileNameHidden,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final usage = ref.watch(storageUsageProvider).valueOrNull;
    final l10n = context.l10n;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space4),
      children: [
        Text(
          l10n.profile,
          style: CantaeTypography.titlePage.copyWith(color: colors.text),
        ),
        const SizedBox(height: CantaeSpacing.space5),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Identity(profile: profile),
              const SizedBox(height: CantaeSpacing.space3),
              TonalButton(
                label: l10n.edit,
                onPressed: () => context.goNamed('profile-edit'),
              ),
            ],
          ),
        ),
        _Label(l10n.profileAppearance),
        SegmentedControl<ThemeChoice>(
          options: _themes(l10n),
          selected: profile.themeChoice,
          onChanged: (c) => _setTheme(context, ref, c),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        Text(
          _help(l10n, profile.themeChoice),
          style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
        ),
        _Label(l10n.profileInRoomsShow),
        _Card(
          child: CantaeSwitch(
            label: l10n.profileMyName,
            value: profile.showNameInRooms,
            onChanged: (v) => _setShowName(context, ref, v),
          ),
        ),
        _Label(l10n.yourDataTitle),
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
                  ? l10n.profilePrivacy
                  : l10n.profilePrivacyWithSize(formatMegabytes(usage.total)),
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
                          l10n.profilePrivacy,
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

/// Avatar with the name and naipe beside it; below it when a word of the
/// name would not fit beside (large font, narrow phone: UI_GUIDELINES §2.1
/// never breaks a word).
class _Identity extends StatelessWidget {
  const _Identity({required this.profile});

  final LocalProfile profile;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final style = CantaeTypography.listTitle.copyWith(color: colors.text);
    final name = profile.displayName ?? '';
    final avatar = ProfilePhotoAvatar(
      name: profile.displayName,
      photoFile: profile.photoFile,
      size: ProfileAvatar.large,
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: style),
        const SizedBox(height: CantaeSpacing.space1),
        _NaipeLine(profile: profile),
      ],
    );
    final naipe = profile.defaultNaipe;
    double longestWord(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout();
      final width = painter.minIntrinsicWidth;
      painter.dispose();
      return width;
    }

    return LayoutBuilder(builder: (context, constraints) {
      final needed = [
        longestWord(name, style),
        // The naipe line: dot, gap and the naipe name.
        CantaeSpacing.space3 +
            CantaeSpacing.space2 +
            longestWord(
              naipe == null
                  ? context.l10n.profileNoDefaultNaipe
                  : naipeDisplayName(context.l10n, naipe),
              CantaeTypography.bodySmall,
            ),
      ].reduce(math.max);
      final beside =
          constraints.maxWidth - ProfileAvatar.large - CantaeSpacing.space4;
      if (needed > beside) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            avatar,
            const SizedBox(height: CantaeSpacing.space3),
            text
          ],
        );
      }
      return Row(
        children: [
          avatar,
          const SizedBox(width: CantaeSpacing.space4),
          Expanded(child: text),
        ],
      );
    });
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
    if (naipe == null) {
      return Text(context.l10n.profileNoDefaultNaipe, style: style);
    }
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
