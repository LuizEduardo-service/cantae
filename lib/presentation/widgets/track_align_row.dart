import 'dart:math';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/entities/custom_naipe.dart';
import '../../domain/entities/naipe.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'mute_solo_toggle.dart';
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
/// botões M/S e uma forma de onda estilizada deslocada pelo atraso atual.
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
    required this.muted,
    required this.solo,
    required this.onOffsetChanged,
    required this.onMuteChanged,
    required this.onSoloChanged,
    this.customNaipe,
    this.division,
  });

  final Naipe naipe;

  /// 1 or 2 for a division ("Soprano 2", DIV-11).
  final int? division;

  /// The named custom naipe, shown with its name and neutral badge.
  final CustomNaipe? customNaipe;
  final int startDelayMs;
  final bool muted;
  final bool solo;
  final ValueChanged<int> onOffsetChanged;
  final ValueChanged<bool> onMuteChanged;
  final ValueChanged<bool> onSoloChanged;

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
    return LayoutBuilder(builder: (context, box) {
      // The delay sits beside the name only when the whole name still fits
      // on one line; otherwise it drops below (TCF-19, TCF-26).
      final beside = NaipeBadge.defaultSize +
          nameWidth +
          fieldWidth +
          2 * CantaeSpacing.minTouchTarget +
          3 * CantaeSpacing.space2 +
          CantaeSpacing.space1;
      // Card padding plus its widest (solo) border on both sides.
      final inline = box.maxWidth - 2 * (CantaeSpacing.space3 + 2) >= beside;
      return _card(colors, name, delay, inline);
    });
  }

  Widget _card(CantaeColors colors, String name, Widget delay, bool inline) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusMd),
        border: Border.all(
          color: widget.solo ? colors.accent : colors.divider,
          width: widget.solo ? 2 : 1,
        ),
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
                  style: CantaeTypography.body.copyWith(color: colors.text),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space2),
              if (inline) ...[
                delay,
                const SizedBox(width: CantaeSpacing.space2),
              ],
              MuteSoloToggle(
                label: 'M',
                semanticLabel: context.l10n.mute,
                active: widget.muted,
                onTap: () => widget.onMuteChanged(!widget.muted),
              ),
              const SizedBox(width: CantaeSpacing.space1),
              MuteSoloToggle(
                label: 'S',
                semanticLabel: context.l10n.solo,
                active: widget.solo,
                onTap: () => widget.onSoloChanged(!widget.solo),
              ),
            ],
          ),
          if (!inline) ...[
            const SizedBox(height: CantaeSpacing.space2),
            Align(alignment: AlignmentDirectional.centerEnd, child: delay),
          ],
          const SizedBox(height: CantaeSpacing.space2),
          Opacity(
            opacity: widget.muted ? 0.25 : 1.0,
            child: _Waveform(
              seed: widget.naipe.index,
              offsetMs: widget.startDelayMs,
              color: colors.accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// Stylized, non-decoded waveform — deterministic bars from [seed], shifted
/// right by [offsetMs] (spec.md's Out of Scope: never the real audio).
class _Waveform extends StatelessWidget {
  const _Waveform({
    required this.seed,
    required this.offsetMs,
    required this.color,
  });

  final int seed;
  final int offsetMs;
  final Color color;

  static const int _barCount = 24;
  static const double _barWidth = 3;
  static const double _gap = 2;
  static const double _height = 28;

  @override
  Widget build(BuildContext context) {
    final random = Random(seed);
    final bars = List.generate(
      _barCount,
      (_) => 0.25 + random.nextDouble() * 0.75,
    );
    final shiftPx = (offsetMs / 1000 * 6).clamp(0, 48).toDouble();

    return SizedBox(
      height: _height,
      child: Padding(
        padding: EdgeInsets.only(left: shiftPx),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final heightFraction in bars)
              Padding(
                padding: const EdgeInsets.only(right: _gap),
                child: Container(
                  width: _barWidth,
                  height: _height * heightFraction,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
