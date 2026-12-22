import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../formatting/file_size_format.dart';
import '../../providers/personal_data_export_notifier.dart';
import '../../providers/profile_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/storage_bar.dart';
import '../../widgets/toast.dart';

/// Seus dados (UI_SPEC §6.17, PRF-27..38, PRF-46..48): the space used by
/// category and "Apagar perfil e tudo deste aparelho" behind two
/// confirmations, the second with "APAGAR" typed, and the secondary
/// "Exportar meus dados" (PKG-30..35). No green action. When
/// the erase works, the router opens the onboarding by itself (PRF-33).
class YourDataScreen extends ConsumerStatefulWidget {
  const YourDataScreen({super.key});

  @override
  ConsumerState<YourDataScreen> createState() => _YourDataScreenState();
}

class _YourDataScreenState extends ConsumerState<YourDataScreen> {
  bool _erasing = false;
  StreamSubscription<void>? _exportFailures;

  @override
  void initState() {
    super.initState();
    _exportFailures =
        ref.read(personalDataExportProvider.notifier).failures.listen((_) {
      if (mounted) {
        Toast.show(context, context.l10n.personalExportFailed);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_exportFailures?.cancel());
    super.dispose();
  }

  Future<void> _erase() async {
    final t = context.l10n;
    final go = await ConfirmSheet.show(
      context,
      title: t.eraseAllTitle,
      message: t.eraseAllBody,
      safeLabel: t.cancel,
      destructiveLabel: t.continueAction,
    );
    if (!go || !mounted) return;
    final sure = await ConfirmSheet.show(
      context,
      title: t.eraseLastTitle,
      message: t.eraseLastBody,
      safeLabel: t.cancel,
      destructiveLabel: t.deletePermanently,
      typedConfirmation: t.eraseConfirmWord,
      caseSensitive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _erasing = true);
    final failed = await ref.read(profileProvider.notifier).eraseEverything();
    if (!mounted) return;
    setState(() => _erasing = false);
    if (failed != null) {
      Toast.show(context, t.eraseFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final usage = ref.watch(storageUsageProvider);
    final note = CantaeTypography.body.copyWith(color: colors.text2);
    final exporting = ref.watch(personalDataExportProvider) ==
        PersonalDataExportStatus.exporting;
    final t = context.l10n;

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: t.profile,
        onTap: () => context.goNamed('profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space4),
        children: [
          Text(
            t.yourDataTitle,
            style: CantaeTypography.titlePage.copyWith(color: colors.text),
          ),
          const SizedBox(height: CantaeSpacing.space5),
          Container(
            padding: const EdgeInsets.all(CantaeSpacing.space4),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
            ),
            child: Semantics(
              liveRegion: true,
              child: usage.when(
                loading: () => Text(t.calculating, style: note),
                error: (_, __) => Text(t.storageError, style: note),
                data: (u) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.storageUsed,
                      style: CantaeTypography.caption.copyWith(
                        color: colors.text2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: CantaeSpacing.space1),
                    Text(
                      formatMegabytes(u.total),
                      style: CantaeTypography.monoStat
                          .copyWith(color: colors.text),
                    ),
                    const SizedBox(height: CantaeSpacing.space4),
                    StorageBar(segments: [
                      StorageSegment(
                          label: t.storageTracks, bytes: u.tracksBytes),
                      StorageSegment(
                          label: t.storageDatabase, bytes: u.databaseBytes),
                      StorageSegment(
                          label: t.storagePhoto, bytes: u.photoBytes),
                      StorageSegment(label: t.storageTemp, bytes: u.tempBytes),
                    ]),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space6),
          Semantics(
            liveRegion: _erasing,
            child: DestructiveButton(
              label: _erasing ? t.erasing : t.eraseEverything,
              onPressed: _erasing ? null : _erase,
            ),
          ),
          // Below the erase action, which stays where it was (§6.17).
          const SizedBox(height: CantaeSpacing.space3),
          Semantics(
            liveRegion: exporting,
            child: TonalButton(
              label: exporting ? t.exporting : t.exportMyData,
              onPressed: exporting
                  ? null
                  : ref.read(personalDataExportProvider.notifier).export,
            ),
          ),
        ],
      ),
    );
  }
}
