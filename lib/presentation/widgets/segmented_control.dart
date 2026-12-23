import 'package:flutter/material.dart';

import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// One option of a [SegmentedControl]: a visible [label] and the [value] it
/// selects. [semanticLabel], when set, is what screen readers announce
/// instead of [label] — for short visible labels like a naipe letter ("S").
/// [sublabel], when set, shows below [label] in caption and may wrap
/// between words (the naipe name under its letter).
@immutable
class SegmentedOption<T> {
  const SegmentedOption({
    required this.label,
    required this.value,
    this.semanticLabel,
    this.sublabel,
  });

  final String label;
  final T value;
  final String? semanticLabel;
  final String? sublabel;
}

/// Generic 2+ option segmented control. Track `fillField`, active segment
/// `segmentSelected` + shadow; inactive transparent `text2`. Exposes
/// radio-like ("mutually exclusive group") tab semantics per
/// `docs/design/COMPONENTS.md`'s `SegmentedControl`. Without [onChanged]
/// it is disabled: no tap, labels in `textDisabled`, read as disabled.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.minSegmentHeight = CantaeSpacing.minTouchTarget,
  });

  /// Room between the track edge and the segments, on each side.
  static const double trackPadding = 3;

  /// Room between a segment's edge and its label.
  static const double _labelPadding = CantaeSpacing.space2;

  /// Narrower side room when options carry a [SegmentedOption.sublabel], so
  /// a naipe name fits under its letter on a 320 dp phone.
  static const double _sublabelPadding = CantaeSpacing.space1;

  final List<SegmentedOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;

  /// Each segment is at least this tall (the naipe options use 56 dp).
  final double minSegmentHeight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final labels = [for (final option in options) option.label];
        final sublabels = [
          for (final option in options)
            if (option.sublabel != null) option.sublabel!,
        ];
        final columns = _columns(context, constraints.maxWidth, labels,
            sublabels: sublabels);
        final padding = options.any((option) => option.sublabel != null)
            ? _sublabelPadding
            : _labelPadding;
        final segments = [
          for (final option in options) _segment(colors, option, padding),
        ];

        return Container(
          padding: const EdgeInsets.all(trackPadding),
          decoration: BoxDecoration(
            color: colors.fillField,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusSm),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < segments.length; i += columns)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final segment in segments.skip(i).take(columns))
                        Expanded(child: segment),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Whether [labels] stack in [width]: a label that does not fit its share
  /// would break mid-word, and a share under 48 dp is too small to tap, so
  /// the options leave the single row (UI_GUIDELINES §2.1). A [sublabels]
  /// entry wraps between words, so only its longest word must fit.
  static bool stacks(
    BuildContext context,
    double width,
    List<String> labels, {
    List<String> sublabels = const [],
  }) =>
      !_fits(context, width, labels, labels.length, sublabels);

  /// How many options share a row: all of them when they fit, else the
  /// largest even split that fits (four naipes as 2 x 2), else one per row.
  static int _columns(
    BuildContext context,
    double width,
    List<String> labels, {
    List<String> sublabels = const [],
  }) {
    for (var columns = labels.length; columns > 1; columns--) {
      if (labels.length % columns == 0 &&
          _fits(context, width, labels, columns, sublabels)) {
        return columns;
      }
    }
    return 1;
  }

  static bool _fits(BuildContext context, double width, List<String> labels,
      int columns, List<String> sublabels) {
    final share = (width - 2 * trackPadding) / columns;
    final padding = 2 * (sublabels.isEmpty ? _labelPadding : _sublabelPadding);
    final words = [
      for (final sublabel in sublabels) ...sublabel.split(RegExp(r'\s+')),
    ];
    return share >= CantaeSpacing.minTouchTarget &&
        labels.every(
          (label) =>
              _textWidth(context, label, CantaeTypography.label) + padding <=
              share,
        ) &&
        words.every(
          (word) =>
              _textWidth(context, word, CantaeTypography.caption) + padding <=
              share,
        );
  }

  static double _textWidth(
      BuildContext context, String label, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _segment(
      CantaeColors colors, SegmentedOption<T> option, double padding) {
    final onChanged = this.onChanged;
    final isSelected = option.value == selected;
    final color = onChanged == null
        ? colors.textDisabled
        : isSelected
            ? colors.text
            : colors.text2;
    final label = Text(
      option.label,
      textAlign: TextAlign.center,
      style: CantaeTypography.label.copyWith(color: color),
    );
    final sublabel = option.sublabel;
    return Semantics(
      button: true,
      enabled: onChanged != null,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      label: option.semanticLabel ?? option.label,
      // The label is read once: the visible Text does not merge into it.
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged(option.value),
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged(option.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          constraints: BoxConstraints(minHeight: minSegmentHeight),
          padding: EdgeInsets.symmetric(
            horizontal: padding,
            vertical: CantaeSpacing.space1,
          ),
          decoration: BoxDecoration(
            color: isSelected ? colors.segmentSelected : Colors.transparent,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusSegment),
            boxShadow: isSelected
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: sublabel == null
              ? label
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    label,
                    Text(
                      sublabel,
                      textAlign: TextAlign.center,
                      style: CantaeTypography.caption.copyWith(color: color),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
