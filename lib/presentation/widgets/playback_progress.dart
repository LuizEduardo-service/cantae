import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'mono_numbers_text.dart';
import 'track_align_row.dart' show TrackAlignDuration;

/// Playback position bar (COMPONENTS.md `PlaybackProgress`): current and
/// total time in mono, an accent slider, the loop section painted in
/// `accentTrack`, and an optional caption ("Repetindo trecho 0:41–1:12").
///
/// While dragging, the shown time follows the finger and [onSeek] fires only
/// once, on release, so the audio engine is not flooded with seeks.
class PlaybackProgress extends StatefulWidget {
  const PlaybackProgress({
    super.key,
    required this.positionMs,
    required this.durationMs,
    this.onSeek,
    this.loopStartMs,
    this.loopEndMs,
    this.caption,
    this.compact = false,
    this.showTimes = true,
  });

  final int positionMs;
  final int durationMs;

  /// Null makes the bar read only: it follows [positionMs] and cannot be
  /// dragged (the Tela do Cantor, REH-27).
  final ValueChanged<int>? onSeek;
  final int? loopStartMs;
  final int? loopEndMs;
  final String? caption;

  /// The times at the bar's ends, on its line: one row less on a short
  /// phone (Tela do Cantor).
  final bool compact;

  /// False keeps only the bar, when the screen has no room for the times;
  /// the screen reader still says "0:52 de 2:58".
  final bool showTimes;

  @override
  State<PlaybackProgress> createState() => _PlaybackProgressState();
}

class _PlaybackProgressState extends State<PlaybackProgress> {
  double? _dragMs;

  double get _maxMs => widget.durationMs > 0 ? widget.durationMs.toDouble() : 1;

  double? _fraction(int? ms) => ms == null ? null : (ms / _maxMs).clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final shownMs =
        (_dragMs ?? widget.positionMs.toDouble()).clamp(0.0, _maxMs);
    final hasLoop = widget.loopStartMs != null && widget.loopEndMs != null;
    final onSeek = widget.onSeek;
    final canSeek = onSeek != null && widget.durationMs > 0;

    final current = Text(
      TrackAlignDuration.format(shownMs.round()),
      style: CantaeTypography.mono.copyWith(color: colors.text),
    );
    final total = Text(
      TrackAlignDuration.format(widget.durationMs),
      style: CantaeTypography.mono.copyWith(color: colors.text2),
    );
    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        showValueIndicator: ShowValueIndicator.never,
        // Read only, the bar keeps its colors instead of looking off.
        disabledActiveTrackColor: colors.accent,
        disabledInactiveTrackColor: colors.fillSecondary,
        disabledThumbColor: colors.accent,
        trackShape: PlaybackLoopTrackShape(
          loopStart: hasLoop ? _fraction(widget.loopStartMs) : null,
          loopEnd: hasLoop ? _fraction(widget.loopEndMs) : null,
          loopColor: colors.accentTrack,
        ),
      ),
      child: Slider(
        label: context.l10n.songPosition,
        value: shownMs,
        max: _maxMs,
        activeColor: colors.accent,
        inactiveColor: colors.fillSecondary,
        semanticFormatterCallback: (value) => widget.showTimes
            ? TrackAlignDuration.format(value.round())
            : context.l10n.songPositionOf(
                TrackAlignDuration.format(value.round()),
                TrackAlignDuration.format(widget.durationMs)),
        onChanged: canSeek ? (value) => setState(() => _dragMs = value) : null,
        onChangeEnd: canSeek
            ? (value) {
                setState(() => _dragMs = null);
                onSeek(value.round());
              }
            : null,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.showTimes)
          // Its own node, so "0:52 de 2:58" is read with the bar.
          Semantics(container: true, child: slider)
        else if (widget.compact)
          Row(
            children: [current, Expanded(child: slider), total],
          )
        else ...[
          // Both times at the ends; with a large font on a narrow phone the
          // total moves to the next line (UI_GUIDELINES §2.1).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [current, total],
          ),
          slider,
        ],
        if (widget.caption != null) ...[
          const SizedBox(height: CantaeSpacing.space1),
          // The times in Geist Mono (CTL-08).
          MonoNumbersText(
            widget.caption!,
            style: CantaeTypography.caption.copyWith(color: colors.text2),
          ),
        ],
      ],
    );
  }
}

/// The slider's rounded track, plus the loop section drawn over it between
/// [loopStart] and [loopEnd] (fractions of the track, 0..1). Nothing extra
/// is drawn unless both are set.
class PlaybackLoopTrackShape extends RoundedRectSliderTrackShape {
  const PlaybackLoopTrackShape({
    required this.loopStart,
    required this.loopEnd,
    required this.loopColor,
  });

  final double? loopStart;
  final double? loopEnd;
  final Color loopColor;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    super.paint(
      context,
      offset,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      enableAnimation: enableAnimation,
      textDirection: textDirection,
      thumbCenter: thumbCenter,
      secondaryOffset: secondaryOffset,
      isDiscrete: isDiscrete,
      isEnabled: isEnabled,
      additionalActiveTrackHeight: additionalActiveTrackHeight,
    );
    final start = loopStart;
    final end = loopEnd;
    if (start == null || end == null) return;

    final track = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final region = Rect.fromLTRB(
      track.left + track.width * start,
      track.top,
      track.left + track.width * end,
      track.bottom,
    );
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(region, Radius.circular(track.height / 2)),
      Paint()..color = loopColor,
    );
  }
}
