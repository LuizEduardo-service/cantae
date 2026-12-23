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
/// person picks one (REH-29/30). The names show when they all fit; on a
/// narrow screen or a large font each segment shows its letter and the
/// screen reader still says the full name. When the options would stack and
/// one is chosen, only the choice and "Trocar" show (DIV-26), so the lyrics
/// keep their room; options that fit stay one tap away (DIV-27).
class NaipeSelector extends StatefulWidget {
  const NaipeSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// Each option's height, above the 48 dp minimum: the naipe is the
  /// singer's most frequent choice in the room (SAL-06).
  static const double _optionHeight = 56;

  /// Horizontal room a name needs inside its segment.
  static const double _segmentPadding = CantaeSpacing.space2 * 2;

  /// The [SegmentedControl] track padding, on both sides.
  static const double _trackPadding = SegmentedControl.trackPadding * 2;

  final List<NaipeKey> options;
  final NaipeKey? selected;
  final ValueChanged<NaipeKey> onChanged;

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

  bool _namesFit(BuildContext context, double width) {
    if (options.isEmpty) return true;
    final segment = (width - NaipeSelector._trackPadding) / options.length -
        NaipeSelector._segmentPadding;
    final scaler = MediaQuery.textScalerOf(context);
    for (final key in options) {
      final painter = TextPainter(
        text: TextSpan(
            text: nameOf(context.l10n, key), style: CantaeTypography.label),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= segment;
      painter.dispose();
      if (!fits) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = context.l10n;
        final names = _namesFit(context, constraints.maxWidth);
        String labelOf(NaipeKey key) =>
            names ? nameOf(l10n, key) : NaipeSelector._letterOf(l10n, key);
        final selected = widget.selected;
        if (selected != null &&
            !_changing &&
            SegmentedControl.stacks(context, constraints.maxWidth,
                [for (final key in options) labelOf(key)])) {
          return _Chosen(
            choice: selected,
            onChange: () {
              setState(() => _changing = true);
              SemanticsService.sendAnnouncement(View.of(context),
                  l10n.naipeOptionsShown, Directionality.of(context));
            },
          );
        }
        return SegmentedControl<NaipeKey?>(
          options: [
            for (final key in options)
              SegmentedOption(
                label: labelOf(key),
                value: key,
                semanticLabel: names ? null : nameOf(l10n, key),
              ),
          ],
          selected: selected,
          minSegmentHeight: NaipeSelector._optionHeight,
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
