import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import '../theme/voice_part_colors.dart';

export '../theme/voice_part_colors.dart' show VoicePart;

/// Rendering styles a [VoicePartBadge] can take, per
/// `docs/design/COMPONENTS.md`'s `VoicePartBadge`.
enum VoicePartBadgeVariant {
  /// Has a recorded track — solid fill in the naipe's own color.
  filled,

  /// No recorded track for this naipe — dashed outline, `text2`.
  missing,

  /// The Visitante role badge ("V").
  visitor,

  /// The "every naipe" badge ("Todos").
  all,

  /// A custom naipe ("Solista"): neutral colors with its initial
  /// ([VoicePartBadge.glyph]).
  custom,
}

/// Naipe badge. Color is never the only signal — a letter (or "Todos"/"V")
/// is always rendered alongside it.
class VoicePartBadge extends StatelessWidget {
  const VoicePartBadge({
    super.key,
    required this.variant,
    this.part,
    this.size = defaultSize,
    this.glyph,
    this.division,
  })  : assert(
          variant != VoicePartBadgeVariant.filled &&
                  variant != VoicePartBadgeVariant.missing ||
              part != null,
          'filled/missing badges need a part to pick the right letter', // l10n-ignore
        ),
        assert(
          variant != VoicePartBadgeVariant.custom || glyph != null,
          'a custom badge needs the custom naipe initial', // l10n-ignore
        );

  final VoicePartBadgeVariant variant;

  /// Which of the six standard naipes this badge shows. Required for
  /// [VoicePartBadgeVariant.filled]/[VoicePartBadgeVariant.missing]; ignored
  /// for [VoicePartBadgeVariant.visitor]/[VoicePartBadgeVariant.all], which
  /// always show their own fixed glyph.
  final VoicePart? part;

  final double size;

  /// The side at 100 % font.
  static const double defaultSize = 22;

  /// The letter of a [VoicePartBadgeVariant.custom] badge.
  final String? glyph;

  /// 1 or 2 after the letter of a filled or missing badge ("S2", DIV-09).
  final int? division;

  String _glyph(AppLocalizations l10n) {
    switch (variant) {
      case VoicePartBadgeVariant.custom:
        return glyph!;
      case VoicePartBadgeVariant.visitor:
        return 'V';
      case VoicePartBadgeVariant.all:
        return l10n.naipeAll;
      case VoicePartBadgeVariant.filled:
      case VoicePartBadgeVariant.missing:
        return '${letterOf(part!)}${division ?? ''}';
    }
  }

  /// The width a filled badge of [part] and [division] takes: at least its
  /// side, wider for a longer glyph ("Mz2").
  static double widthOf(
    BuildContext context,
    VoicePart part, {
    int? division,
    double size = defaultSize,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(
        text: '${letterOf(part)}${division ?? ''}',
        style: _glyphStyle(size),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width + CantaeSpacing.space1;
    painter.dispose();
    return width > scaler.scale(size) ? width : scaler.scale(size);
  }

  static TextStyle _glyphStyle(double size) => CantaeTypography.mono.copyWith(
        fontSize: size >= 24 ? 13 : 11,
        // One line of glyph: the font's line gap would not fit an 18 dp
        // badge.
        height: 1,
      );

  /// A naipe's badge letter: S, Mz, C, T, Br, B (DESIGN_SYSTEM §2.3).
  static String letterOf(VoicePart part) => switch (part) {
        VoicePart.soprano => 'S',
        VoicePart.mezzo => 'Mz', // l10n-ignore
        VoicePart.contralto => 'C',
        VoicePart.tenor => 'T',
        VoicePart.baritono => 'Br', // l10n-ignore
        VoicePart.baixo => 'B',
        VoicePart.todos || VoicePart.semFaixa || VoicePart.visitante => '',
      };

  VoicePart get _colorKey {
    switch (variant) {
      case VoicePartBadgeVariant.visitor:
        return VoicePart.visitante;
      case VoicePartBadgeVariant.all:
      case VoicePartBadgeVariant.custom:
        return VoicePart.todos;
      case VoicePartBadgeVariant.missing:
        return VoicePart.semFaixa;
      case VoicePartBadgeVariant.filled:
        return part!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colors = VoicePartColors.of(_colorKey, brightness);
    // The letter follows the system font, so the square follows it too.
    final side = MediaQuery.textScalerOf(context).scale(size);

    // At least square; a longer glyph ("Mz2") widens it (DIV-10).
    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: side, minHeight: side),
        child: SizedBox(
          height: side,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.outlined ? null : colors.background,
              borderRadius: BorderRadius.circular(CantaeRadii.radiusXs),
            ),
            child: Center(
              widthFactor: 1,
              child: colors.outlined
                  ? CustomPaint(
                      painter: _DashedRoundedBorderPainter(
                        color: colors.textColor,
                        radius: CantaeRadii.radiusXs,
                      ),
                      child: _glyphText(context, colors.textColor),
                    )
                  : _glyphText(context, colors.textColor),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glyphText(BuildContext context, Color color) {
    final style = _glyphStyle(size).copyWith(color: color);
    return Padding(
      padding: const EdgeInsets.all(CantaeSpacing.space1 / 2),
      child: Text(
        _glyph(context.l10n),
        style: style,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Paints a dashed rounded-rect outline, matching DESIGN_SYSTEM §2.3's
/// "naipe sem faixa" / "visitante" treatment (1,5 px dashed outline).
class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter(
      {required this.color, required this.radius});

  final Color color;
  final double radius;

  static const _dashLength = 3.0;
  static const _gapLength = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      var draw = true;
      while (distance < metric.length) {
        final segmentLength = draw ? _dashLength : _gapLength;
        final end = (distance + segmentLength).clamp(0.0, metric.length);
        if (draw) {
          canvas.drawPath(metric.extractPath(distance, end), paint);
        }
        distance = end;
        draw = !draw;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
