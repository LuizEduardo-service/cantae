import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/naipe.dart';
import '../../providers/song_editor_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/naipe_labels.dart';

/// "Adicionar naipe" sheet (UI_SPEC §6.4, UPL-13/14, NAI-09): the standard
/// naipes this song has no row for, then the device's custom naipes it does
/// not use yet and a field to create a new one.
abstract final class AddNaipeSheet {
  static Future<void> show(BuildContext context, {required String? songId}) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: colors.scrim,
      builder: (_) => _AddNaipeBody(songId: songId),
    );
  }
}

class _AddNaipeBody extends ConsumerStatefulWidget {
  const _AddNaipeBody({required this.songId});

  final String? songId;

  @override
  ConsumerState<_AddNaipeBody> createState() => _AddNaipeBodyState();
}

class _AddNaipeBodyState extends ConsumerState<_AddNaipeBody> {
  final _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  SongEditorNotifier get _notifier =>
      ref.read(songEditorProvider(widget.songId).notifier);

  void _create() {
    final error = _notifier.createCustomNaipe(_name.text);
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = error);
    }
  }

  /// Closes the sheet and picks the file; the row comes in order (NAI-10).
  void _pickStandard(Naipe naipe) {
    Navigator.of(context).pop();
    unawaited(_notifier.pickFor(TrackSlot.standard(naipe)));
  }

  Widget _option({
    required String label,
    required String semanticLabel,
    required Widget badge,
    required VoidCallback onTap,
    required Color color,
  }) =>
      Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CantaeSpacing.minTouchTarget,
            ),
            child: Row(
              children: [
                badge,
                const SizedBox(width: CantaeSpacing.space3),
                Expanded(
                  child: Text(
                    label,
                    style: CantaeTypography.body.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final state = ref.watch(songEditorProvider(widget.songId));
    final standard = state.addableStandardNaipes;
    final addable = state.addableCustomNaipes;
    final canCustom = state.canAddCustomNaipe;
    final radius = BorderRadius.circular(CantaeRadii.radiusSm);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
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
                  context.l10n.addNaipe,
                  style:
                      CantaeTypography.titleSheet.copyWith(color: colors.text),
                ),
                if (standard.isNotEmpty) ...[
                  const SizedBox(height: CantaeSpacing.space4),
                  Text(
                    context.l10n.standardNaipesHeading,
                    style:
                        CantaeTypography.caption.copyWith(color: colors.text2),
                  ),
                  for (final naipe in standard)
                    _option(
                      label: naipeDisplayName(context.l10n, naipe),
                      semanticLabel: context.l10n
                          .addNamed(naipeDisplayName(context.l10n, naipe)),
                      badge: NaipeBadge(naipe: naipe),
                      color: colors.text,
                      onTap: () => _pickStandard(naipe),
                    ),
                ],
                if (canCustom && addable.isNotEmpty) ...[
                  const SizedBox(height: CantaeSpacing.space4),
                  Text(
                    context.l10n.existingNaipes,
                    style:
                        CantaeTypography.caption.copyWith(color: colors.text2),
                  ),
                  for (final naipe in addable)
                    _option(
                      label: naipe.name,
                      semanticLabel: context.l10n.addNamed(naipe.name),
                      badge: NaipeBadge(
                        naipe: Naipe.custom,
                        customNaipe: naipe,
                      ),
                      color: colors.text,
                      onTap: () {
                        _notifier.addCustomNaipe(naipe);
                        Navigator.of(context).pop();
                      },
                    ),
                ],
                if (!canCustom) ...[
                  const SizedBox(height: CantaeSpacing.space4),
                  Text(
                    context.l10n.customNaipeLimit,
                    style: CantaeTypography.bodySmall
                        .copyWith(color: colors.text2),
                  ),
                ],
                if (canCustom) ...[
                  const SizedBox(height: CantaeSpacing.space4),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _create(),
                    style: CantaeTypography.body.copyWith(color: colors.text),
                    decoration: InputDecoration(
                      labelText: context.l10n.newNaipe,
                      labelStyle:
                          CantaeTypography.body.copyWith(color: colors.text2),
                      errorText: _error,
                      errorStyle: CantaeTypography.caption
                          .copyWith(color: colors.dangerSolid),
                      filled: true,
                      fillColor: colors.fillField,
                      border: OutlineInputBorder(
                        borderRadius: radius,
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: radius,
                        borderSide: BorderSide(color: colors.accent, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: radius,
                        borderSide:
                            BorderSide(color: colors.dangerSolid, width: 2),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: radius,
                        borderSide:
                            BorderSide(color: colors.dangerSolid, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: CantaeSpacing.space4),
                  PrimaryButton(
                      label: context.l10n.createNaipe, onPressed: _create),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
