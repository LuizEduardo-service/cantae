import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/package/package_conflict_rule.dart';
import '../../../domain/rehearsal_room/room_song_manifest.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/mono_numbers_text.dart';

/// The conflict sheet of UI_SPEC §6.15 (PKG-20..24): the pack's file name,
/// "✓ Pacote íntegro", "Sua versão" / "Do pacote", three radio tiles with
/// none chosen, and a confirm button that follows the choice. Built like
/// `ConfirmSheet`; the screen places it over the scrim.
class PackageConflictSheet extends StatelessWidget {
  const PackageConflictSheet({
    super.key,
    required this.fileName,
    required this.yours,
    required this.incoming,
    required this.choice,
    required this.onChoose,
    required this.onConfirm,
    required this.onCancel,
  });

  final String fileName;
  final Song yours;
  final RoomSongManifest incoming;
  final PackageChoice? choice;
  final ValueChanged<PackageChoice> onChoose;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  static List<(PackageChoice, String)> _options(AppLocalizations t) => [
        (PackageChoice.keepBoth, t.keepBoth),
        (PackageChoice.ignore, t.ignoreThePackage),
        (PackageChoice.replace, t.replaceMine),
      ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CantaeRadii.radiusSheet),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(CantaeSpacing.space5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                fileName,
                style: CantaeTypography.mono.copyWith(color: colors.text2),
              ),
              const SizedBox(height: CantaeSpacing.space2),
              InlineBanner(
                variant: InlineBannerVariant.success,
                title: l10n.packageIntact,
              ),
              const SizedBox(height: CantaeSpacing.space4),
              Semantics(
                header: true,
                child: Text(
                  l10n.alreadyHaveSong,
                  style: CantaeTypography.titleSheet.copyWith(
                    color: colors.text,
                  ),
                ),
              ),
              const SizedBox(height: CantaeSpacing.space3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Summary(
                      title: l10n.yourVersion,
                      version: yours.version,
                      tracks: yours.tracks.length +
                          (yours.playbackTrack == null ? 0 : 1),
                      lines: yours.lyrics.length,
                    ),
                  ),
                  const SizedBox(width: CantaeSpacing.space3),
                  Expanded(
                    child: _Summary(
                      title: l10n.fromPackage,
                      version: incoming.version,
                      tracks: incoming.tracks.length,
                      lines: incoming.lyrics.length,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CantaeSpacing.space4),
              for (final (option, label) in _options(l10n)) ...[
                ChoiceTile(
                  label: label,
                  selected: choice == option,
                  destructive: option == PackageChoice.replace,
                  // A radio stays on when tapped again.
                  onChanged: (_) => onChoose(option),
                ),
                const SizedBox(height: CantaeSpacing.space2),
              ],
              if (choice == PackageChoice.replace) ...[
                const SizedBox(height: CantaeSpacing.space2),
                Semantics(
                  liveRegion: true,
                  child: InlineBanner(
                    variant: InlineBannerVariant.warning,
                    title: l10n.replaceWarning,
                  ),
                ),
              ],
              const SizedBox(height: CantaeSpacing.space4),
              _confirmButton(l10n),
              const SizedBox(height: CantaeSpacing.space2),
              SecondaryButton(label: l10n.cancel, onPressed: onCancel),
            ],
          ),
        ),
      ),
    );
  }

  Widget _confirmButton(AppLocalizations l10n) => switch (choice) {
        // The disabled button says why it cannot be used yet (AGENTS.md).
        null => PrimaryButton(label: l10n.chooseOption),
        PackageChoice.keepBoth =>
          PrimaryButton(label: l10n.importAsCopy, onPressed: onConfirm),
        PackageChoice.ignore =>
          PrimaryButton(label: l10n.ignorePackage, onPressed: onConfirm),
        PackageChoice.replace => DestructiveButton(
            label: l10n.replaceMySong,
            variant: DestructiveButtonVariant.solid,
            onPressed: onConfirm,
          ),
      };
}

/// One column of the comparison: version, tracks and lyric lines.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.title,
    required this.version,
    required this.tracks,
    required this.lines,
  });

  final String title;
  final String version;
  final int tracks;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final style = CantaeTypography.body.copyWith(color: colors.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: CantaeTypography.caption.copyWith(color: colors.text2),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        MonoNumbersText(
          version.isEmpty
              ? context.l10n.noVersion
              : context.l10n.versionLabel(version),
          style: style,
        ),
        MonoNumbersText(context.l10n.trackCount(tracks), style: style),
        MonoNumbersText(context.l10n.lineCount(lines), style: style),
      ],
    );
  }
}
