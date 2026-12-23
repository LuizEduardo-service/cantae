import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/l10n.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';
import 'naipe_labels.dart';
import 'participant_row.dart' show PersonNaipeBadge;
import 'segmented_control.dart';
import 'voice_part_badge.dart';

/// The naipe a person sings in a room (COMPONENTS.md `NaipeSelector`): a
/// [SegmentedControl] with only the song's naipes and none chosen until the
/// person picks one (REH-29/30). Each option shows its letter and, below it,
/// the full name in caption, wrapping between words; the screen reader says
/// the name once. When the names do not fit and one is chosen, only the
/// choice and "Trocar" show (DIV-26), so the lyrics keep their room; with
/// nothing chosen the options stack. Options that fit stay one tap away
/// (DIV-27).
class NaipeSelector extends StatefulWidget {
  const NaipeSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.collapsed = false,
  });

  final List<NaipeKey> options;
  final NaipeKey? selected;
  final ValueChanged<NaipeKey> onChanged;

  /// Once a naipe is chosen, only the choice and "Trocar", even when the
  /// options fit one line: set only when, measured, the expanded options
  /// would push the room's fixed controls out of view.
  final bool collapsed;

  @override
  State<NaipeSelector> createState() => _NaipeSelectorState();

  static String nameOf(AppLocalizations l10n, NaipeKey key) =>
      naipeKeyName(l10n, key);

  /// The badge letter (S, Mz, C, T, Br, B) or the custom naipe's initial
  /// (NAI-04).
  static String _letterOf(AppLocalizations l10n, NaipeKey key) =>
      key.customName == null
          ? '${VoicePartBadge.letterOf(voicePartForNaipe(key.naipe))}'
              '${key.division ?? ''}'
          : nameOf(l10n, key).trim().characters.first.toUpperCase();
}

class _NaipeSelectorState extends State<NaipeSelector> {
  /// Whether "Trocar" opened the options.
  bool _changing = false;

  List<NaipeKey> get options => widget.options;

  static String nameOf(AppLocalizations l10n, NaipeKey key) =>
      NaipeSelector.nameOf(l10n, key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = context.l10n;
        final letters = [
          for (final key in options) NaipeSelector._letterOf(l10n, key),
        ];
        final names = [for (final key in options) nameOf(l10n, key)];
        final selected = widget.selected;
        if (selected != null &&
            !_changing &&
            (widget.collapsed ||
                SegmentedControl.stacks(context, constraints.maxWidth, letters,
                    sublabels: names))) {
          return _Chosen(
            choice: selected,
            onChange: () {
              setState(() => _changing = true);
              // The options take more room: bring them into view in a
              // footer that scrolls.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                for (final policy in [
                  ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
                  ScrollPositionAlignmentPolicy.keepVisibleAtStart,
                ]) {
                  Scrollable.ensureVisible(this.context,
                      alignmentPolicy: policy);
                }
              });
              SemanticsService.sendAnnouncement(View.of(context),
                  l10n.naipeOptionsShown, Directionality.of(context));
            },
          );
        }
        return SegmentedControl<NaipeKey?>(
          options: [
            for (var i = 0; i < options.length; i++)
              SegmentedOption(
                label: letters[i],
                sublabel: names[i],
                value: options[i],
                semanticLabel: names[i],
              ),
          ],
          selected: selected,
          minSegmentHeight: CantaeSpacing.roomOptionHeight,
          onChanged: (key) {
            if (key == null) return;
            setState(() => _changing = false);
            widget.onChanged(key);
          },
        );
      },
    );
  }
}

/// The chosen naipe (badge + name) and "Trocar", which shows the options.
class _Chosen extends StatelessWidget {
  const _Chosen({required this.choice, required this.onChange});

  final NaipeKey choice;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final name = NaipeSelector.nameOf(context.l10n, choice);
    return Row(
      children: [
        // The button says the naipe; the badge and the name are not read
        // again.
        ExcludeSemantics(child: PersonNaipeBadge(naipe: choice)),
        const SizedBox(width: CantaeSpacing.space3),
        Expanded(
          child: ExcludeSemantics(
            child: Text(
              name,
              style: CantaeTypography.listTitle.copyWith(color: colors.text),
            ),
          ),
        ),
        const SizedBox(width: CantaeSpacing.space2),
        // TonalButton fills its width; here it takes only its label's.
        IntrinsicWidth(
          child: TonalButton(
            label: context.l10n.changeNaipe,
            semanticLabel: context.l10n.changeNaipeOf(name),
            onPressed: onChange,
          ),
        ),
      ],
    );
  }
}
