import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../providers/package_import_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/toast.dart';
import 'package_conflict_sheet.dart';

/// "Importar pacote" (route `package-import`, UI_SPEC §6.15, PKG-09..29,
/// PKG-39, PKG-40): opens the system chooser on the first frame, shows
/// "Verificando pacote…", the refused-pack error or the conflict sheet, and
/// leaves with the ending's toast.
class PackageImportScreen extends ConsumerStatefulWidget {
  const PackageImportScreen({super.key});

  @override
  ConsumerState<PackageImportScreen> createState() =>
      _PackageImportScreenState();
}

class _PackageImportScreenState extends ConsumerState<PackageImportScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(packageImportProvider.notifier).start();
    });
  }

  void _leave(ImportFinished end) {
    final toast = switch (end.outcome) {
      PackageImportOutcome.cancelled => null,
      PackageImportOutcome.pickFailed => context.l10n.pickerOpenFailed,
      PackageImportOutcome.imported => context.l10n.songImported,
      PackageImportOutcome.alreadyHave => context.l10n.visitorOwnSong,
      PackageImportOutcome.ignored => context.l10n.packageIgnored,
      PackageImportOutcome.replaced => context.l10n.songReplaced,
      PackageImportOutcome.saveFailed => context.l10n.importFailedTryAgain,
    };
    if (toast != null) Toast.show(context, toast);
    final songId = end.songId;
    final opensSong = end.outcome == PackageImportOutcome.imported ||
        end.outcome == PackageImportOutcome.replaced;
    if (opensSong && songId != null) {
      context.goNamed('song-detail', pathParameters: {'id': songId});
    } else {
      context.goNamed('library');
    }
  }

  void _back() {
    if (ref.read(packageImportProvider) is ImportRefused) {
      ref.read(packageImportProvider.notifier).cancel();
    } else {
      context.goNamed('library');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PackageImportState>(packageImportProvider, (_, next) {
      if (next is ImportFinished) _leave(next);
    });
    final state = ref.watch(packageImportProvider);
    final notifier = ref.read(packageImportProvider.notifier);
    final colors = Theme.of(context).extension<CantaeColors>()!;

    return Stack(
      children: [
        CantaeScaffold(
          topLeft: NavPill(
            variant: NavPillVariant.back,
            label: context.l10n.library,
            onTap: _back,
          ),
          body: switch (state) {
            // Saving checks every hash again: still "Verificando pacote…".
            ImportVerifying() || ImportSaving() => const _Verifying(),
            // Centered when it fits; scrolls when large font makes the
            // wrapped buttons taller than the screen (LMX-12).
            ImportRefused(:final error) => CustomScrollView(slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Semantics(
                    liveRegion: true,
                    child: EmptyState(
                      icon: Icons.error_outline,
                      title: context.l10n.importFailedTitle,
                      message: error == PackageImportError.newerVersion
                          ? context.l10n.packageNewer
                          : context.l10n.packageCorrupt,
                      primaryLabel: context.l10n.chooseOtherPackage,
                      onPrimary: notifier.retry,
                      secondaryLabel: context.l10n.backToLibrary,
                      onSecondary: notifier.cancel,
                    ),
                  ),
                ),
              ]),
            _ => const SizedBox.shrink(),
          },
        ),
        if (state is ImportConflict) ...[
          ModalBarrier(color: colors.scrim, onDismiss: notifier.cancel),
          Align(
            alignment: Alignment.bottomCenter,
            child: PackageConflictSheet(
              fileName: state.fileName,
              yours: state.staged.existing!,
              incoming: state.staged.manifest,
              choice: state.choice,
              onChoose: notifier.choose,
              onConfirm: notifier.confirm,
              onCancel: notifier.cancel,
            ),
          ),
        ],
      ],
    );
  }
}

/// "Verificando pacote…" with a spinner, announced as a live region (PKG-11).
class _Verifying extends StatelessWidget {
  const _Verifying();

  static const double _spinner = 28;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _spinner,
              height: _spinner,
              child: CircularProgressIndicator(color: colors.accent),
            ),
            const SizedBox(height: CantaeSpacing.space4),
            Text(
              context.l10n.verifyingPackage,
              textAlign: TextAlign.center,
              style: CantaeTypography.body.copyWith(color: colors.text),
            ),
          ],
        ),
      ),
    );
  }
}
