import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
        Toast.show(context, 'Não deu para exportar seus dados. Tente de novo.');
      }
    });
  }

  @override
  void dispose() {
    unawaited(_exportFailures?.cancel());
    super.dispose();
  }

  Future<void> _erase() async {
    final go = await ConfirmSheet.show(
      context,
      title: 'Apagar tudo deste aparelho?',
      message: 'Seu perfil, suas músicas e tudo que o Cantaê guardou neste '
          'aparelho vão sumir. Não dá para desfazer.',
      safeLabel: 'Cancelar',
      destructiveLabel: 'Continuar',
    );
    if (!go || !mounted) return;
    final sure = await ConfirmSheet.show(
      context,
      title: 'Última confirmação',
      message: 'Isto some deste aparelho:\n'
          '• Perfil e foto\n'
          '• Preferências\n'
          '• Músicas e faixas\n'
          '• Letras\n'
          '• Histórico de ensaios\n'
          '• Temporários',
      safeLabel: 'Cancelar',
      destructiveLabel: 'Apagar definitivamente',
      typedConfirmation: 'APAGAR',
      caseSensitive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _erasing = true);
    final failed = await ref.read(profileProvider.notifier).eraseEverything();
    if (!mounted) return;
    setState(() => _erasing = false);
    if (failed != null) {
      Toast.show(context, 'Não deu para apagar tudo. Tente de novo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final usage = ref.watch(storageUsageProvider);
    final note = CantaeTypography.body.copyWith(color: colors.text2);
    final exporting = ref.watch(personalDataExportProvider) ==
        PersonalDataExportStatus.exporting;

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: 'Perfil',
        onTap: () => context.goNamed('profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space4),
        children: [
          Text(
            'Seus dados',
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
                loading: () => Text('Calculando…', style: note),
                error: (_, __) =>
                    Text('Não deu para calcular o espaço.', style: note),
                data: (u) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Espaço usado',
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
                          label: 'Faixas de áudio', bytes: u.tracksBytes),
                      StorageSegment(
                          label: 'Letras e histórico', bytes: u.databaseBytes),
                      StorageSegment(label: 'Foto', bytes: u.photoBytes),
                      StorageSegment(label: 'Temporários', bytes: u.tempBytes),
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
              label: _erasing
                  ? 'Apagando…'
                  : 'Apagar perfil e tudo deste aparelho',
              onPressed: _erasing ? null : _erase,
            ),
          ),
          // Below the erase action, which stays where it was (§6.17).
          const SizedBox(height: CantaeSpacing.space3),
          Semantics(
            liveRegion: exporting,
            child: TonalButton(
              label: exporting ? 'Exportando…' : 'Exportar meus dados',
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
