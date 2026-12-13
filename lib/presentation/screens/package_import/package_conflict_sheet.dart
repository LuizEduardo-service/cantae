import 'package:flutter/material.dart';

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

  static const _options = [
    (PackageChoice.keepBoth, 'Manter as duas'),
    (PackageChoice.ignore, 'Ignorar o pacote'),
    (PackageChoice.replace, 'Substituir a minha'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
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
              const InlineBanner(
                variant: InlineBannerVariant.success,
                title: '✓ Pacote íntegro',
              ),
              const SizedBox(height: CantaeSpacing.space4),
              Semantics(
                header: true,
                child: Text(
                  'Você já tem esta música',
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
                      title: 'Sua versão',
                      version: yours.version,
                      tracks: yours.tracks.length +
                          (yours.playbackTrack == null ? 0 : 1),
                      lines: yours.lyrics.length,
                    ),
                  ),
                  const SizedBox(width: CantaeSpacing.space3),
                  Expanded(
                    child: _Summary(
                      title: 'Do pacote',
                      version: incoming.version,
                      tracks: incoming.tracks.length,
                      lines: incoming.lyrics.length,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CantaeSpacing.space4),
              for (final (option, label) in _options) ...[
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
                  child: const InlineBanner(
                    variant: InlineBannerVariant.warning,
                    title: 'Suas faixas, alinhamento e letra desta música '
                        'serão trocados pelos do pacote.',
                  ),
                ),
              ],
              const SizedBox(height: CantaeSpacing.space4),
              _confirmButton(),
              const SizedBox(height: CantaeSpacing.space2),
              SecondaryButton(label: 'Cancelar', onPressed: onCancel),
            ],
          ),
        ),
      ),
    );
  }

  Widget _confirmButton() => switch (choice) {
        // The disabled button says why it cannot be used yet (AGENTS.md).
        null => const PrimaryButton(label: 'Escolha uma opção'),
        PackageChoice.keepBoth =>
          PrimaryButton(label: 'Importar como cópia', onPressed: onConfirm),
        PackageChoice.ignore =>
          PrimaryButton(label: 'Ignorar pacote', onPressed: onConfirm),
        PackageChoice.replace => DestructiveButton(
            label: 'Substituir minha música',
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
          version.isEmpty ? 'Sem versão' : 'Versão $version',
          style: style,
        ),
        MonoNumbersText(tracks == 1 ? '1 faixa' : '$tracks faixas',
            style: style),
        MonoNumbersText(lines == 1 ? '1 linha' : '$lines linhas', style: style),
      ],
    );
  }
}
