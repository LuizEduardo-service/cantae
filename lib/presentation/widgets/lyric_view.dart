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
  });

  final List<LyricLine> lines;
  final LyricCursorResult cursor;
  final Naipe? userVoicePart;

  /// Each new current line scrolls the enclosing scroll view until the line
  /// is fully visible, at once (Tela do Cantor, SAL-09).
  final bool keepCurrentInView;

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
  const _ActiveLine({super.key, required this.line, required this.keepInView});

  final LyricLine line;
  final bool keepInView;

  @override
  State<_ActiveLine> createState() => _ActiveLineState();
}

class _ActiveLineState extends State<_ActiveLine> {
  @override
  void initState() {
    super.initState();
    if (!widget.keepInView) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Fully visible: aligned to the end when below the view, to the start
      // when above it.
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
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
        padding: const EdgeInsets.all(CantaeSpacing.space4),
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
              style: CantaeTypography.lyricActive.copyWith(color: colors.text),
            ),
          ],
        ),
      ),
    );
  }
}
