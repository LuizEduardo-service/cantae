import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/audio/lyric_cursor.dart';
import '../../domain/entities/lyric_line.dart';
import '../../domain/entities/naipe.dart';
import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import '../theme/voice_part_colors.dart';
import 'naipe_labels.dart';
import 'voice_part_badge.dart';

/// Compact synced lyrics (COMPONENTS.md `LyricView`): the line already
/// sung, the current line in a card, and the next one. Shared by Modo solo
/// and, later, the room screens.
///
/// [lines] holds only timed lines, in lyric order; [cursor] comes from
/// [LyricCursor.at]. With [userVoicePart], a next line of that naipe reads
/// "Próxima é sua" in the naipe's color (REH-37).
class LyricView extends StatelessWidget {
  const LyricView({
    super.key,
    required this.lines,
    required this.cursor,
    this.userVoicePart,
    this.keepCurrentInView = false,
    this.compact = false,
  });

  final List<LyricLine> lines;
  final LyricCursorResult cursor;
  final Naipe? userVoicePart;

  /// Each new current line scrolls the enclosing scroll view until the line
  /// is fully visible, at once (Tela do Cantor, SAL-09).
  final bool keepCurrentInView;

  /// A tighter current-line card, for a short phone (Tela do Cantor).
  final bool compact;

  static double _cardPadding(bool compact) =>
      compact ? CantaeSpacing.space2 : CantaeSpacing.space4;

  /// How many lines [text] takes as the current line in a card [width]
  /// wide, at the context's text scale (SAL-09).
  static int linesOf(BuildContext context, String text,
      {required double width, bool compact = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context)
            .style
            .merge(CantaeTypography.lyricActive),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(0, width - 2 * _cardPadding(compact)));
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  /// The height of the current-line card with a naipe detail and [lines]
  /// lines of lyrics, at the context's text scale: what a lyrics area needs
  /// to show the current line whole (SAL-09).
  static double currentLineHeight(BuildContext context,
      {required int lines, bool compact = false}) {
    final scaler = MediaQuery.textScalerOf(context);
    double heightOf(TextStyle style, int count) {
      final painter = TextPainter(
        // Merged as `Text` does, so a style without a height takes the
        // theme's. "Ág" is a measuring sample (accent and descender), not UI
        // text.
        text: TextSpan(
          text: List.filled(count, 'Ág').join('\n'), // l10n-ignore
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final detail = math.max(heightOf(CantaeTypography.caption, 1),
        scaler.scale(VoicePartBadge.defaultSize));
    return 2 * _cardPadding(compact) +
        detail +
        CantaeSpacing.space2 +
        heightOf(CantaeTypography.lyricActive, lines);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final previous = cursor.previous;
    final current = cursor.current;
    final next = cursor.next;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (previous != null) ...[
          Text(
            lines[previous].text,
            style: CantaeTypography.lyricPast.copyWith(color: colors.text3),
          ),
          const SizedBox(height: CantaeSpacing.space3),
        ],
        if (current != null) ...[
          _ActiveLine(
            // A new state per line: it scrolls once, when the line starts.
            key: ValueKey(current),
            line: lines[current],
            keepInView: keepCurrentInView,
            padding: _cardPadding(compact),
          ),
          const SizedBox(height: CantaeSpacing.space3),
        ],
        if (next != null) ...[
          _NextLabel(
            mine: userVoicePart != null && lines[next].naipe == userVoicePart,
            naipe: userVoicePart,
            fallback: colors.text2,
          ),
          const SizedBox(height: CantaeSpacing.space1),
          Text(
            lines[next].text,
            style: CantaeTypography.lyricNext.copyWith(color: colors.text),
          ),
        ],
      ],
    );
  }
}

/// "Próxima", or "Próxima é sua" in the person's naipe color.
class _NextLabel extends StatelessWidget {
  const _NextLabel({
    required this.mine,
    required this.naipe,
    required this.fallback,
  });

  final bool mine;
  final Naipe? naipe;
  final Color fallback;

  @override
  Widget build(BuildContext context) {
    final part = naipe;
    final color = mine && part != null
        ? VoicePartColors.of(
            voicePartForNaipe(part),
            Theme.of(context).brightness,
          ).background
        : fallback;
    return Text(
      mine ? context.l10n.lyricNextIsYours : context.l10n.lyricNext,
      style: CantaeTypography.caption.copyWith(color: color),
    );
  }
}

class _ActiveLine extends StatefulWidget {
  const _ActiveLine({
    super.key,
    required this.line,
    required this.keepInView,
    required this.padding,
  });

  final LyricLine line;
  final bool keepInView;
  final double padding;

  @override
  State<_ActiveLine> createState() => _ActiveLineState();
}

class _ActiveLineState extends State<_ActiveLine> {
  final _words = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (!widget.keepInView) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The card, then its words: where the area is shorter than the card,
      // the words win over the naipe badge (RLS-01).
      for (final target in [context, _words.currentContext]) {
        if (target == null) continue;
        // Fully visible: aligned to the end when below the view, to the
        // start when above it.
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final naipe = line.naipe;
    final dynamics = line.dynamics;
    final String? detail;
    if (naipe != null && dynamics != null) {
      detail = context.l10n.naipeWithDynamics(
        naipeDisplayName(context.l10n, naipe),
        dynamics,
      );
    } else if (naipe != null) {
      detail = naipeDisplayName(context.l10n, naipe);
    } else {
      detail = dynamics;
    }

    return Semantics(
      liveRegion: true,
      label: context.l10n.lyricCurrentLine,
      child: Container(
        padding: EdgeInsets.all(widget.padding),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(CantaeRadii.radiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (detail != null) ...[
              Row(
                children: [
                  if (naipe != null) ...[
                    VoicePartBadge(
                      variant: VoicePartBadgeVariant.filled,
                      part: voicePartForNaipe(naipe),
                    ),
                    const SizedBox(width: CantaeSpacing.space2),
                  ],
                  Flexible(
                    child: Text(
                      detail,
                      style: CantaeTypography.caption.copyWith(
                        color: colors.text2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CantaeSpacing.space2),
            ],
            Text(
              line.text,
              key: _words,
              style: CantaeTypography.lyricActive.copyWith(color: colors.text),
            ),
          ],
        ),
      ),
    );
  }
}
