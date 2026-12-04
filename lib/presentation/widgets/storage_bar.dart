import 'package:flutter/material.dart';

import '../formatting/file_size_format.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// One category of a [StorageBar].
@immutable
class StorageSegment {
  const StorageSegment({required this.label, required this.bytes});

  final String label;
  final int bytes;
}

/// Space used by category (COMPONENTS.md `StorageBar`): a bar split by
/// bytes in tints of `accent`, then a legend with every category in MB
/// (Geist Mono), zero ones included. The legend names each tint, so the
/// bar never relies on color alone. Read as one summary item.
class StorageBar extends StatelessWidget {
  const StorageBar({super.key, required this.segments});

  static Key segmentKey(int index) => ValueKey('storage-segment-$index');

  static const double _barHeight = 12;
  static const double _swatch = 12;

  /// How far the last tint moves from `accent` toward `surface`.
  static const double _lightestTint = 0.6;

  final List<StorageSegment> segments;

  Color _tint(CantaeColors colors, int index) => segments.length < 2
      ? colors.accent
      : Color.lerp(
          colors.accent,
          colors.surface,
          _lightestTint * index / (segments.length - 1),
        )!;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final summary = [
      for (final s in segments) '${s.label} ${formatMegabytes(s.bytes)}',
    ].join(', ');

    return Semantics(
      container: true,
      label: summary,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(
              CantaeRadii.radiusPill(_barHeight),
            ),
            child: Container(
              height: _barHeight,
              color: colors.fillField,
              child: Row(
                children: [
                  for (var i = 0; i < segments.length; i++)
                    if (segments[i].bytes > 0)
                      Expanded(
                        flex: segments[i].bytes,
                        child: Container(
                          key: segmentKey(i),
                          decoration: BoxDecoration(color: _tint(colors, i)),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          for (var i = 0; i < segments.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: CantaeSpacing.space1,
              ),
              child: Row(
                children: [
                  Container(
                    width: _swatch,
                    height: _swatch,
                    decoration: BoxDecoration(
                      color: _tint(colors, i),
                      borderRadius:
                          BorderRadius.circular(CantaeRadii.radiusXs / 2),
                    ),
                  ),
                  const SizedBox(width: CantaeSpacing.space2),
                  Expanded(
                    child: Text(
                      segments[i].label,
                      style: CantaeTypography.bodySmall
                          .copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(width: CantaeSpacing.space2),
                  Text(
                    formatMegabytes(segments[i].bytes),
                    style: CantaeTypography.mono.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
