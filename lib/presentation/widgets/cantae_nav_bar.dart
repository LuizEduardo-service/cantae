import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_typography.dart';

/// The bottom bar (COMPONENTS.md `CantaeNavBar`, UI_GUIDELINES §2.2,
/// NAV-01/04/06): Biblioteca, Ensaiar, Perfil, each with its icon and a
/// label always shown; the active one has its filled icon and the indicator,
/// not only another color. The labels follow the system font up to the
/// largest scale at which all three fit their slot, whole (the bar's
/// ceiling, DESIGN_SYSTEM §3).
class CantaeNavBar extends StatelessWidget {
  const CantaeNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Room a label leaves free in its slot, on both sides together.
  static const double _labelMargin = 8;

  /// The largest text scale at which every one of [labels] fits [slot].
  static double _fittingScale(List<String> labels, double slot) {
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: CantaeTypography.label),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest == 0 ? double.infinity : slot / widest;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    final labels = [l10n.library, l10n.rehearseTitle, l10n.profile];
    return LayoutBuilder(
      builder: (context, constraints) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: _fittingScale(
            labels, constraints.maxWidth / labels.length - _labelMargin),
        child: _bar(colors, labels),
      ),
    );
  }

  Widget _bar(CantaeColors colors, List<String> labels) {
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.accentSoft,
        surfaceTintColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => CantaeTypography.label.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.text
                : colors.text2,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onAccentSoft
                : colors.text2,
          ),
        ),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onTap,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.library_music_outlined),
            selectedIcon: const Icon(Icons.library_music),
            label: labels[0],
          ),
          NavigationDestination(
            icon: const Icon(Icons.groups_outlined),
            selectedIcon: const Icon(Icons.groups),
            label: labels[1],
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: labels[2],
          ),
        ],
      ),
    );
  }
}
