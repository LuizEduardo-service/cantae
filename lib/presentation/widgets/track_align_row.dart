import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/entities/custom_naipe.dart';
import '../../domain/entities/naipe.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'mono_numbers_text.dart';
import 'listen_toggle.dart';
import 'naipe_labels.dart';
import 'time_code_field.dart';

/// `m:ss.s` display of a time (progress bar, lyrics); fields use
/// `TimeCode` (TCF-14).
abstract final class TrackAlignDuration {
  static String format(int ms) {
    final clamped = ms < 0 ? 0 : ms;
    final totalTenths = clamped ~/ 100;
    final minutes = totalTenths ~/ 600;
    final seconds = (totalTenths ~/ 10) % 60;
    final tenths = totalTenths % 10;
    return '$minutes:${seconds.toString().padLeft(2, '0')}.$tenths';
  }
}

/// One naipe row in `track-align` — selo, nome, campo de atraso `mm:ss.s`,
/// botão de som (`ListenToggle`) e uma forma de onda estilizada deslocada pelo atraso atual.
/// See `docs/design/COMPONENTS.md`'s `TrackAlignRow`.
///
/// SPEC_DEVIATION: tasks.md's T5 description says the waveform bars are
/// "determinísticas a partir do id da faixa", but design.md's own
/// constructor signature (reproduced here) never passes a track id — only
/// `naipe`. The waveform seed uses `naipe` instead; still deterministic and
/// stable per row, just keyed one level up from the exact field this task
/// described.
class TrackAlignRow extends StatefulWidget {
  const TrackAlignRow({
    super.key,
    required this.naipe,
    required this.startDelayMs,
    required this.position,
    required this.loopStartMs,
    required this.loopEndMs,
    required this.trackDurationMs,
    required this.muted,
    required this.onOffsetChanged,
    required this.onMuteChanged,
    this.customNaipe,
    this.division,
  });

  final Naipe naipe;

  /// 1 or 2 for a division ("Soprano 2", DIV-11).
  final int? division;

  /// The named custom naipe, shown with its name and neutral badge.
  final CustomNaipe? customNaipe;
  final int startDelayMs;

  /// Timeline position (the screen's clock); only the time line and the
  /// waveform listen to it (ALT-19).
  final ValueListenable<int> position;
  final int loopStartMs;
  final int loopEndMs;

  /// The file's own duration; `null` shows only the position (ALT-05).
  final int? trackDurationMs;
  final bool muted;
  final ValueChanged<int> onOffsetChanged;
  final ValueChanged<bool> onMuteChanged;

  @override
  State<TrackAlignRow> createState() => _TrackAlignRowState();
}

class _TrackAlignRowState extends State<TrackAlignRow> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final name = naipeLabel(context.l10n, widget.naipe,
        customNaipe: widget.customNaipe, division: widget.division);
    final fieldWidth =
        MediaQuery.textScalerOf(context).scale(CantaeSpacing.timeFieldWidth);
    final delay = SizedBox(
      width: fieldWidth,
      child: TimeCodeField.compact(
        label: context.l10n.delay,
        semanticLabel: context.l10n.delayOf(name),
        ms: widget.startDelayMs,
        onSubmit: (ms) {
          widget.onOffsetChanged(ms);
          return true;
        },
      ),
    );

    final scaler = MediaQuery.textScalerOf(context);
    final nameWidth = (TextPainter(
      text: TextSpan(text: name, style: CantaeTypography.body),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout())
        .width;
    final toggle = ListenToggle(
      naipeName: name,
      listening: !widget.muted,
      onTap: () => widget.onMuteChanged(!widget.muted),
    );
    final toggleWidth = ListenToggle.widthOf(context);
    return LayoutBuilder(builder: (context, box) {
      // Card padding plus its 1 dp border on both sides.
      final content = box.maxWidth - 2 * (CantaeSpacing.space3 + 1);
      final controls = fieldWidth + CantaeSpacing.space2 + toggleWidth;
      // Delay and button sit beside the name only when the whole name still
      // fits on one line; otherwise both drop below it, side by side when
      // they fit (TCF-19, TCF-26, LST-08).
      final beside = NaipeBadge.defaultSize +
          nameWidth +
          controls +
          2 * CantaeSpacing.space2;
      final layout = content >= beside
          ? _Controls.beside
          : content >= controls
              ? _Controls.belowInRow
              : _Controls.stacked;
      return _card(colors, name, delay, toggle, layout);
    });
  }

  Widget _card(CantaeColors colors, String name, Widget delay, Widget toggle,
      _Controls layout) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusMd),
        border: Border.all(color: colors.divider),
      ),
      padding: const EdgeInsets.all(CantaeSpacing.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NaipeBadge(
                  naipe: widget.naipe,
                  customNaipe: widget.customNaipe,
                  division: widget.division),
              const SizedBox(width: CantaeSpacing.space2),
              Expanded(
                child: Text(
                  name,
                  style: CantaeTypography.body.copyWith(
                      color: widget.muted ? colors.text2 : colors.text),
                ),
              ),
              if (layout == _Controls.beside) ...[
                const SizedBox(width: CantaeSpacing.space2),
                delay,
                const SizedBox(width: CantaeSpacing.space2),
                toggle,
              ],
            ],
          ),
          if (layout == _Controls.belowInRow) ...[
            const SizedBox(height: CantaeSpacing.space2),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                delay,
                const SizedBox(width: CantaeSpacing.space2),
                toggle,
              ],
            ),
          ],
          if (layout == _Controls.stacked) ...[
            const SizedBox(height: CantaeSpacing.space2),
            Align(alignment: AlignmentDirectional.centerEnd, child: delay),
            const SizedBox(height: CantaeSpacing.space2),
            Align(alignment: AlignmentDirectional.centerEnd, child: toggle),
          ],
          const SizedBox(height: CantaeSpacing.space2),
          Opacity(
            opacity: widget.muted ? 0.25 : 1.0,
            child: _Waveform(
              seed: widget.naipe.index,
              startDelayMs: widget.startDelayMs,
              loopStartMs: widget.loopStartMs,
              loopEndMs: widget.loopEndMs,
              position: widget.position,
            ),
          ),
          const SizedBox(height: CantaeSpacing.space1),
          _TrackTime(
            name: name,
            position: widget.position,
            startDelayMs: widget.startDelayMs,
            durationMs: widget.trackDurationMs,
          ),
        ],
      ),
    );
  }
}

/// Where the delay and the sound button go (LST-08).
enum _Controls { beside, belowInRow, stacked }

/// `posição / duração` of one track, its delay already subtracted, and
/// "entra em" before it enters (ALT-01..06, ALT-11). Muting never dims it.
class _TrackTime extends StatelessWidget {
  const _TrackTime({
    required this.name,
    required this.position,
    required this.startDelayMs,
    required this.durationMs,
  });

  final String name;
  final ValueListenable<int> position;
  final int startDelayMs;
  final int? durationMs;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final l10n = context.l10n;
    return ValueListenableBuilder<int>(
      valueListenable: position,
      builder: (context, timelineMs, _) {
        final duration = durationMs;
        var localMs = max(0, timelineMs - startDelayMs);
        if (duration != null) localMs = min(localMs, duration);
        final at = TrackAlignDuration.format(localMs);
        final waitMs = startDelayMs - timelineMs;
        final wait = waitMs > 0 ? TrackAlignDuration.format(waitMs) : null;
        final shown = duration == null
            ? at
            : l10n.trackTime(at, TrackAlignDuration.format(duration));
        final spoken = wait != null
            ? l10n.trackEntersOf(name, wait)
            : duration == null
                ? l10n.trackPositionOf(name, at)
                : l10n.trackTimeOf(
                    name, at, TrackAlignDuration.format(duration));
        return Semantics(
          label: spoken,
          excludeSemantics: true,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: CantaeSpacing.space2,
            children: [
              MonoNumbersText(
                shown,
                style: CantaeTypography.mono.copyWith(color: colors.text),
              ),
              if (wait != null)
                MonoNumbersText(
                  l10n.trackEntersIn(wait),
                  style: CantaeTypography.caption.copyWith(color: colors.text2),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Stylized, non-decoded waveform of the tested range (spec.md's Out of
/// Scope: never the real audio). Bars start where the track enters the
/// range (ALT-13); the needle follows [position] by repainting only, with
/// no rebuild (ALT-12, ALT-19).
class _Waveform extends StatelessWidget {
  const _Waveform({
    required this.seed,
    required this.startDelayMs,
    required this.loopStartMs,
    required this.loopEndMs,
    required this.position,
  });

  final int seed;
  final int startDelayMs;
  final int loopStartMs;
  final int loopEndMs;
  final ValueListenable<int> position;

  static const double _height = 28;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final random = Random(seed);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          height: _height,
          width: double.infinity,
          child: CustomPaint(
            key: const ValueKey('trackWave'),
            painter: _WavePainter(
              heights: [
                for (var i = 0; i < _WavePainter.barCount; i++)
                  0.25 + random.nextDouble() * 0.75,
              ],
              startDelayMs: startDelayMs,
              loopStartMs: loopStartMs,
              loopEndMs: loopEndMs,
              position: position,
              played: colors.accent,
              // text3: ≥ 3:1 on surface in both themes (WCAG 1.4.11).
              unplayed: colors.text3,
              needle: colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.heights,
    required this.startDelayMs,
    required this.loopStartMs,
    required this.loopEndMs,
    required this.position,
    required this.played,
    required this.unplayed,
    required this.needle,
  }) : super(repaint: position);

  static const int barCount = 32;
  static const double _needleWidth = 2;

  final List<double> heights;
  final int startDelayMs;
  final int loopStartMs;
  final int loopEndMs;
  final ValueListenable<int> position;
  final Color played;
  final Color unplayed;
  final Color needle;

  double _fraction(int ms) =>
      ((ms - loopStartMs) / max(1, loopEndMs - loopStartMs)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / barCount;
    final startX = _fraction(startDelayMs) * size.width;
    final needleX = _fraction(position.value) * size.width;
    for (var i = 0; i < barCount; i++) {
      final left = i * slot;
      if (left < startX) continue;
      final height = size.height * heights[i];
      final bar = Rect.fromLTWH(left, size.height - height, slot * 0.6, height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, Radius.circular(bar.width / 2)),
        Paint()..color = bar.center.dx <= needleX ? played : unplayed,
      );
    }
    final needleLeft = (needleX - _needleWidth / 2)
        .clamp(0.0, max(0.0, size.width - _needleWidth))
        .toDouble();
    canvas.drawRect(
      Rect.fromLTWH(needleLeft, 0, _needleWidth, size.height),
      Paint()..color = needle,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.startDelayMs != startDelayMs ||
      old.loopStartMs != loopStartMs ||
      old.loopEndMs != loopEndMs ||
      old.position != position ||
      old.played != played ||
      old.unplayed != unplayed ||
      old.needle != needle ||
      old.heights.length != heights.length;
}
