import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'naipe_labels.dart';
import 'participant_row.dart' show PersonNaipeBadge;

/// A person who can take the room, and what the sheet returns for them.
class PassMasterChoice<T> {
  final T value;
  final String name;
  final NaipeKey? naipe;

  const PassMasterChoice({required this.value, required this.name, this.naipe});

  String _semanticsLabel(AppLocalizations l10n) {
    final key = naipe;
    if (key == null) return name;
    return l10n.nameWithNaipe(
      name,
      key.customName ?? naipeDisplayName(l10n, key.naipe),
    );
  }
}

/// The "Passar mestre" sheet (COMPONENTS.md `PassMasterSheet`, CTL-31/32):
/// the people who can take the room, each with the naipe badge, or
/// [emptyText] when nobody can. It only picks; the caller confirms.
abstract final class PassMasterSheet {
  /// The chosen person's value, or null when the sheet was closed.
  static Future<T?> show<T>(
    BuildContext context, {
    required List<PassMasterChoice<T>> people,
    required String emptyText,
  }) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: colors.scrim,
      builder: (_) => _PassMasterBody<T>(people: people, emptyText: emptyText),
    );
  }
}

class _PassMasterBody<T> extends StatelessWidget {
  const _PassMasterBody({required this.people, required this.emptyText});

  final List<PassMasterChoice<T>> people;
  final String emptyText;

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
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(CantaeSpacing.space5),
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.l10n.passMaster,
                  style:
                      CantaeTypography.titleSheet.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(height: CantaeSpacing.space3),
              if (people.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    emptyText,
                    style: CantaeTypography.body.copyWith(color: colors.text2),
                  ),
                ),
              for (final person in people)
                _PersonRow(
                  person: person,
                  onTap: () => Navigator.of(context).pop(person.value),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonRow<T> extends StatelessWidget {
  const _PersonRow({required this.person, required this.onTap});

  final PassMasterChoice<T> person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Semantics(
      button: true,
      label: person._semanticsLabel(context.l10n),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: CantaeSpacing.minTouchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CantaeSpacing.space2),
            child: Row(
              children: [
                PersonNaipeBadge(naipe: person.naipe),
                const SizedBox(width: CantaeSpacing.space3),
                Expanded(
                  child: Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CantaeTypography.body.copyWith(color: colors.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
