import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_sheet.dart';

/// QR-08: a change to a naipe color or to a badge variant shows up as an
/// image diff. Rows: filled, missing, division 1 and 2 (filled), division 2
/// (missing); the last row has the visitor, "Todos" and custom badges.
void main() {
  testWidgets('naipe badges in every variant, light and dark (QR-08)',
      (tester) async {
    const parts = [
      VoicePart.soprano,
      VoicePart.mezzo,
      VoicePart.contralto,
      VoicePart.tenor,
      VoicePart.baritono,
      VoicePart.baixo,
    ];
    Widget row(List<Widget> badges) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 12, children: badges),
        );

    await expectGoldenInBothThemes(
      tester,
      name: 'voice_parts',
      size: const Size(360, 280),
      sheet: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (variant, division) in [
            (VoicePartBadgeVariant.filled, null),
            (VoicePartBadgeVariant.missing, null),
            (VoicePartBadgeVariant.filled, 1),
            (VoicePartBadgeVariant.filled, 2),
            (VoicePartBadgeVariant.missing, 2),
          ])
            row([
              for (final part in parts)
                VoicePartBadge(
                  variant: variant,
                  part: part,
                  division: division,
                ),
            ]),
          row(const [
            VoicePartBadge(variant: VoicePartBadgeVariant.visitor),
            VoicePartBadge(variant: VoicePartBadgeVariant.all),
            VoicePartBadge(
              variant: VoicePartBadgeVariant.custom,
              glyph: 'S',
            ),
          ]),
        ],
      ),
    );
  }, skip: goldensSkip);
}
