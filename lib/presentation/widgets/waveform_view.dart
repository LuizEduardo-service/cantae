import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/studio/time_code.dart';
import '../providers/studio_notifier.dart' show SegmentEdge;
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import '../theme/voice_part_colors.dart';

/// One segment as the waveform draws it: its bounds, the naipe color key,
/// the letter on the region and the name read by the screen reader.
@immutable
class WaveformRegion {
  const WaveformRegion({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.part,
    required this.glyph,
    required this.name,
  });

  final String id;
  final int startMs;
  final int endMs;
  final VoicePart part;
  final String glyph;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is WaveformRegion &&
      other.id == id &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.part == part &&
      other.glyph == glyph;

  @override
  int get hashCode => Object.hash(id, startMs, endMs, part, glyph);
}

/// The Studio waveform (COMPONENTS.md `WaveformView`, STU-07, STU-11,
/// STU-19, STU-63, STU-64): peaks, a time ruler in Geist Mono, the playhead,
/// each segment's region in its naipe color with its letter, overlaps
/// hatched, and 44 dp start/end handles that are sliders for the screen
/// reader (±100 ms). Without [peaks] only the ruler is drawn.
class WaveformView extends StatelessWidget {
  const WaveformView({
    super.key,
    required this.durationMs,
    required this.regions,
    required this.onMove,
    this.peaks,
    this.playheadMs = 0,
    this.onSeek,
  });

  static const double waveHeight = 120;
  static const double _handle = CantaeSpacing.minTouchTarget;
  static const int step = 100;

  final int durationMs;
  final List<WaveformRegion> regions;
  final Uint8List? peaks;
  final int playheadMs;

  /// A handle moved to a new position (drag or screen-reader step).
  final void Function(String id, SegmentEdge edge, int ms) onMove;

  /// A tap on the waveform puts the playhead there.
  final ValueChanged<int>? onSeek;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final brightness = Theme.of(context).brightness;
    final rulerStyle = CantaeTypography.mono.copyWith(color: colors.text2);
    final rulerHeight =
        MediaQuery.textScalerOf(context).scale(rulerStyle.fontSize!) * 1.5;

    return LayoutBuilder(builder: (context, constraints) {
      final track = math.max(1.0, constraints.maxWidth - _handle);
      double xOf(int ms) =>
          _handle / 2 + track * (durationMs <= 0 ? 0 : ms / durationMs);
      int msAt(double x) => durationMs <= 0
          ? 0
          : ((x - _handle / 2) / track * durationMs)
              .round()
              .clamp(0, durationMs);
      final ticks = _ticks(durationMs);

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: waveHeight,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: onSeek == null
                        ? null
                        : (d) => onSeek!(msAt(d.localPosition.dx)),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: WaveformPainter(
                          peaks: peaks,
                          durationMs: durationMs,
                          playheadMs: playheadMs,
                          regions: regions,
                          brightness: brightness,
                          inset: _handle / 2,
                          wave: colors.text3,
                          playhead: colors.accent,
                          hatch: colors.text,
                          tickMs: ticks,
                          tick: colors.divider,
                        ),
                      ),
                    ),
                  ),
                ),
                for (final r in regions) ...[
                  _handleFor(context, r, SegmentEdge.start, xOf, msAt, colors),
                  _handleFor(context, r, SegmentEdge.end, xOf, msAt, colors),
                ],
              ],
            ),
          ),
          SizedBox(
            height: rulerHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final ms in ticks)
                  if (xOf(ms) < constraints.maxWidth - _handle * 1.5)
                    Positioned(
                      left: xOf(ms),
                      top: 0,
                      child: Text(
                        TimeCode.format(ms).substring(0, 5),
                        style: rulerStyle,
                      ),
                    ),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _handleFor(
    BuildContext context,
    WaveformRegion r,
    SegmentEdge edge,
    double Function(int) xOf,
    int Function(double) msAt,
    CantaeColors colors,
  ) {
    final ms = edge == SegmentEdge.start ? r.startMs : r.endMs;
    final left = xOf(ms) - _handle / 2;
    return Positioned(
      key: ValueKey('handle-${r.id}-${edge.name}'),
      left: left,
      top: 0,
      bottom: 0,
      width: _handle,
      child: _Handle(
        label: edge == SegmentEdge.start
            ? context.l10n.handleStartOf(r.name)
            : context.l10n.handleEndOf(r.name),
        ms: ms,
        maxMs: durationMs,
        x: left + _handle / 2,
        color: colors.text,
        onDragTo: (x) => onMove(r.id, edge, msAt(x)),
        onStep: (delta) => onMove(r.id, edge, ms + delta),
      ),
    );
  }

  /// Ruler ticks: at most 5 labels, on a round step.
  static List<int> _ticks(int durationMs) {
    const steps = [1000, 5000, 10000, 30000, 60000, 120000, 300000, 600000];
    final every = steps.firstWhere(
      (s) => durationMs / s <= 4,
      orElse: () => 900000,
    );
    return [for (var ms = 0; ms <= durationMs; ms += every) ms];
  }
}

class _Handle extends StatefulWidget {
  const _Handle({
    required this.label,
    required this.ms,
    required this.maxMs,
    required this.x,
    required this.color,
    required this.onDragTo,
    required this.onStep,
  });

  static const double _bar = 3;
  static const double _knob = 12;

  final String label;
  final int ms;
  final int maxMs;

  /// Center of the handle on the waveform.
  final double x;
  final Color color;

  /// Where the finger is on the waveform.
  final ValueChanged<double> onDragTo;
  final ValueChanged<int> onStep;

  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  // The handle moves while dragged: the finger is followed from where the
  // handle was when the drag began.
  double _startX = 0;
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    final ms = widget.ms;
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: TimeCode.format(ms),
      increasedValue:
          TimeCode.format(math.min(ms + WaveformView.step, widget.maxMs)),
      decreasedValue: TimeCode.format(math.max(ms - WaveformView.step, 0)),
      onIncrease: () => widget.onStep(WaveformView.step),
      onDecrease: () => widget.onStep(-WaveformView.step),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _startX = widget.x;
          _dx = 0;
        },
        onHorizontalDragUpdate: (d) {
          _dx += d.delta.dx;
          widget.onDragTo(_startX + _dx);
        },
        child: Center(
          child: Column(
            children: [
              Container(
                width: _Handle._knob,
                height: _Handle._knob,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Container(width: _Handle._bar, color: widget.color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints peaks, regions, overlaps, ruler ticks and the playhead.
class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.peaks,
    required this.durationMs,
    required this.playheadMs,
    required this.regions,
    required this.brightness,
    required this.inset,
    required this.wave,
    required this.playhead,
    required this.hatch,
    required this.tickMs,
    required this.tick,
  });

  static const double _regionAlpha = 0.3;
  static const double _strip = 18;
  static const double _hatchGap = 6;

  final Uint8List? peaks;
  final int durationMs;
  final int playheadMs;
  final List<WaveformRegion> regions;
  final Brightness brightness;
  final double inset;
  final Color wave;
  final Color playhead;
  final Color hatch;
  final List<int> tickMs;
  final Color tick;

  /// Where two regions share time, in ms (STU-19).
  List<(int, int)> get overlaps => [
        for (var i = 0; i < regions.length; i++)
          for (var j = i + 1; j < regions.length; j++)
            if (regions[i].startMs < regions[j].endMs &&
                regions[j].startMs < regions[i].endMs)
              (
                math.max(regions[i].startMs, regions[j].startMs),
                math.min(regions[i].endMs, regions[j].endMs),
              ),
      ];

  @override
  void paint(Canvas canvas, Size size) {
    final track = size.width - inset * 2;
    if (track <= 0 || durationMs <= 0) return;
    double x(int ms) => inset + track * ms / durationMs;

    final tickPaint = Paint()..color = tick;
    for (final ms in tickMs) {
      canvas.drawRect(
          Rect.fromLTWH(x(ms), size.height - _strip / 3, 1, _strip / 3),
          tickPaint);
    }
    _paintPeaks(canvas, size, track);
    for (final r in regions) {
      _paintRegion(canvas, size, x(r.startMs), x(r.endMs), r);
    }
    final hatchPaint = Paint()
      ..color = hatch
      ..strokeWidth = 1;
    for (final (start, end) in overlaps) {
      final rect = Rect.fromLTRB(x(start), _strip, x(end), size.height);
      canvas.save();
      canvas.clipRect(rect);
      for (var h = rect.left - rect.height; h < rect.right; h += _hatchGap) {
        canvas.drawLine(Offset(h, rect.bottom),
            Offset(h + rect.height, rect.top), hatchPaint);
      }
      canvas.restore();
    }
    canvas.drawRect(
      Rect.fromLTWH(x(playheadMs.clamp(0, durationMs)) - 1, 0, 2, size.height),
      Paint()..color = playhead,
    );
  }

  void _paintPeaks(Canvas canvas, Size size, double track) {
    final p = peaks;
    if (p == null || p.isEmpty) return;
    final paint = Paint()..color = wave;
    final mid = (size.height + _strip) / 2;
    final half = (size.height - _strip) / 2;
    for (var col = 0; col < track; col += 2) {
      final peak = p[(col / track * p.length).floor().clamp(0, p.length - 1)];
      final h = math.max(1.0, half * peak / 255);
      canvas.drawRect(Rect.fromLTWH(inset + col, mid - h, 1, h * 2), paint);
    }
  }

  void _paintRegion(
      Canvas canvas, Size size, double left, double right, WaveformRegion r) {
    final colors = VoicePartColors.of(r.part, brightness);
    canvas.drawRect(Rect.fromLTRB(left, 0, right, size.height),
        Paint()..color = colors.background.withValues(alpha: _regionAlpha));
    canvas.drawRect(Rect.fromLTRB(left, 0, right, _strip),
        Paint()..color = colors.background);
    final letter = TextPainter(
      text: TextSpan(
        text: r.glyph,
        style: CantaeTypography.mono.copyWith(
          color: colors.textColor,
          fontSize: _strip * 0.7,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (letter.width + 4 < right - left) {
      letter.paint(canvas, Offset(left + 2, (_strip - letter.height) / 2));
    }
    letter.dispose();
  }

  @override
  bool shouldRepaint(WaveformPainter old) =>
      old.peaks != peaks ||
      old.durationMs != durationMs ||
      old.playheadMs != playheadMs ||
      old.brightness != brightness ||
      old.wave != wave ||
      !_sameRegions(old.regions, regions);

  static bool _sameRegions(List<WaveformRegion> a, List<WaveformRegion> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
