import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  setUpAll(loadGeistFonts);

  group('StatusPill (neutral)', () {
    testWidgets('renders its label on the muted fill', (tester) async {
      await tester
          .pumpWidget(_wrap(const StatusPill(label: 'Funciona offline')));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(find.text('Funciona offline'), findsOneWidget);
      final material = tester.widget<Material>(find.descendant(
        of: find.byType(StatusPill),
        matching: find.byType(Material),
      ));
      expect(material.color, colors.fillMuted);
    });

    testWidgets('is minTouchTarget (48 dp) tall', (tester) async {
      await tester
          .pumpWidget(_wrap(const StatusPill(label: 'Funciona offline')));

      expect(tester.getSize(find.byType(StatusPill)).height, 48);
    });

    testWidgets('is a live region for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await tester
          .pumpWidget(_wrap(const StatusPill(label: 'Funciona offline')));

      final node =
          tester.getSemantics(find.bySemanticsLabel('Funciona offline'));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    testWidgets('renders under the dark theme with its tokens', (tester) async {
      await tester.pumpWidget(_wrap(
        const StatusPill(label: 'Funciona offline'),
        theme: AppTheme.dark,
      ));
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('Funciona offline'));
      expect(text.style!.color, colors.text2);
    });
  });

  // Failure modes (ROOM-05): the synced pill uses the neutral colors or
  // literal ones, loses its dot, or stops being a live region.
  group('StatusPill synced', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets(
          'uses accentSoft, an accent dot and onAccentSoft text '
          '(${theme.brightness.name})', (tester) async {
        await tester.pumpWidget(_wrap(
          const StatusPill(
            label: 'Visível neste Wi‑Fi',
            variant: StatusPillVariant.synced,
          ),
          theme: theme,
        ));
        final colors = theme.extension<CantaeColors>()!;

        final pill = tester.widget<Material>(find
            .descendant(
                of: find.byType(StatusPill), matching: find.byType(Material))
            .first);
        expect(pill.color, colors.accentSoft);
        final dot = tester
            .widget<Container>(find.byKey(const ValueKey('status-pill-dot')));
        expect((dot.decoration! as BoxDecoration).color, colors.accent);
        final text = tester.widget<Text>(find.text('Visível neste Wi‑Fi'));
        expect(text.style!.color, colors.onAccentSoft);
      });
    }

    testWidgets('is a live region', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(const StatusPill(
        label: 'Visível neste Wi‑Fi',
        variant: StatusPillVariant.synced,
      )));

      final node =
          tester.getSemantics(find.bySemanticsLabel('Visível neste Wi‑Fi'));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });
  });

  // Failure modes (REH-40/41/45): the weak / offline pills reuse the neutral
  // or synced colors, carry no text (state told only by color), show the
  // synced dot, or stop being a live region.
  group('StatusPill weak and offline', () {
    const cases = [
      (StatusPillVariant.weak, 'Conexão fraca'),
      (StatusPillVariant.offline, '× Sem rede'),
    ];
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final (variant, label) in cases) {
        testWidgets(
            '${variant.name} uses its tokens (${theme.brightness.name})',
            (tester) async {
          await tester.pumpWidget(_wrap(
            StatusPill(label: label, variant: variant),
            theme: theme,
          ));
          final colors = theme.extension<CantaeColors>()!;
          final weak = variant == StatusPillVariant.weak;

          final pill = tester.widget<Material>(find
              .descendant(
                  of: find.byType(StatusPill), matching: find.byType(Material))
              .first);
          expect(pill.color, weak ? colors.warningBg : colors.dangerBg);
          final text = tester.widget<Text>(find.text(label));
          expect(text.style!.color, weak ? colors.onWarning : colors.onDanger);
          expect(find.byKey(const ValueKey('status-pill-dot')), findsNothing);
          expect(tester.getSize(find.byType(StatusPill)).height, 48);
        });
      }
    }

    for (final (variant, label) in cases) {
      testWidgets('${variant.name} is a live region with its text',
          (tester) async {
        final handle = tester.ensureSemantics();
        await tester
            .pumpWidget(_wrap(StatusPill(label: label, variant: variant)));

        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.flagsCollection.isLiveRegion, isTrue);
        handle.dispose();
      });
    }
  });

  testWidgets(
      'every variant with a long status fits with the text whole (LAY-12, '
      'LAY-17)', (tester) async {
    const labels = {
      StatusPillVariant.neutral: 'Funciona offline',
      StatusPillVariant.synced: 'Visível neste Wi‑Fi',
      StatusPillVariant.weak: 'Conexão fraca com o Mestre',
      StatusPillVariant.offline: '× Sem rede',
    };
    await expectLayoutMatrix(
      tester,
      (_) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in labels.entries)
                StatusPill(label: entry.value, variant: entry.key),
            ],
          ),
        ),
      ),
      verify: (_) {
        for (final label in labels.values) {
          expectTextNotCut(tester, find.text(label));
        }
      },
    );
  });
}
