import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/inline_banner.dart';
import 'package:cantae/presentation/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_sheet.dart';

/// QR-09: a change to a theme token shows up as an image diff on the
/// components that paint it directly: every button, enabled and disabled,
/// every banner and every status pill.
void main() {
  testWidgets('buttons, banners and status pills, light and dark (QR-09)',
      (tester) async {
    void tap() {}
    const gap = SizedBox(height: 8);

    await expectGoldenInBothThemes(
      tester,
      name: 'theme_components',
      size: const Size(360, 1040),
      sheet: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(label: 'Criar sala', onPressed: tap),
          gap,
          const PrimaryButton(label: 'Criar sala'),
          gap,
          SecondaryButton(label: 'Cancelar', onPressed: tap),
          gap,
          TonalButton(label: 'Metrônomo', onPressed: tap),
          gap,
          TonalButton(label: 'Loop', onPressed: tap, positive: true),
          gap,
          DestructiveButton(label: 'Apagar música', onPressed: tap),
          gap,
          DestructiveButton(
            label: 'Apagar tudo',
            onPressed: tap,
            variant: DestructiveButtonVariant.solid,
          ),
          gap,
          for (final variant in InlineBannerVariant.values) ...[
            InlineBanner(variant: variant, title: 'Ave Verum Corpus'),
            gap,
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final variant in StatusPillVariant.values)
                StatusPill(label: 'Sala', variant: variant),
            ],
          ),
        ],
      ),
    );
  }, skip: goldensSkip);
}
