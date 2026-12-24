import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: Center(child: child)));
}

void main() {
  setUpAll(loadGeistFonts);

  group('NavPill', () {
    testWidgets('back variant renders the chevron prefix and label', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(
            variant: NavPillVariant.back,
            label: 'Biblioteca',
            onTap: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('‹ Biblioteca'), findsOneWidget);
    });

    testWidgets('exit variant renders its label with no prefix', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(variant: NavPillVariant.exit, label: 'Sair', onTap: () {}),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Sair'), findsOneWidget);
    });

    testWidgets('cancel variant renders its label with no prefix', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(
            variant: NavPillVariant.cancel,
            label: 'Cancelar',
            onTap: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Cancelar'), findsOneWidget);
    });

    testWidgets('action variant renders its label with no prefix', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(
            variant: NavPillVariant.action,
            label: 'Importar',
            onTap: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Importar'), findsOneWidget);
    });

    testWidgets('exposes a button semantics role for every variant', (
      tester,
    ) async {
      for (final variant in NavPillVariant.values) {
        await tester.pumpWidget(
          _wrap(
            NavPill(variant: variant, label: 'Rótulo', onTap: () {}),
            theme: AppTheme.light,
          ),
        );

        final semantics = tester.getSemantics(find.byType(NavPill));
        expect(
          semantics.flagsCollection.isButton,
          isTrue,
          reason: 'variant $variant should expose the button semantics flag',
        );
      }
    });

    testWidgets('tap callback fires for every variant', (tester) async {
      for (final variant in NavPillVariant.values) {
        var tapped = false;
        await tester.pumpWidget(
          _wrap(
            NavPill(
              variant: variant,
              label: 'Rótulo',
              onTap: () => tapped = true,
            ),
            theme: AppTheme.light,
          ),
        );

        await tester.tap(find.byType(NavPill));
        await tester.pump();

        expect(tapped, isTrue, reason: 'variant $variant should fire onTap');
      }
    });

    testWidgets('null onTap renders a disabled pill: muted text, not enabled',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          const NavPill(
            variant: NavPillVariant.action,
            label: 'Ouvir com a letra',
            onTap: null,
          ),
          theme: AppTheme.light,
        ),
      );
      final colors = AppTheme.light.extension<CantaeColors>()!;

      final text = tester.widget<Text>(find.text('Ouvir com a letra'));
      expect(text.style!.color, colors.textDisabled);
      final semantics = tester.getSemantics(find.text('Ouvir com a letra'));
      expect(semantics.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      handle.dispose();
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(
            variant: NavPillVariant.action,
            label: 'Importar',
            onTap: () {},
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Importar'), findsOneWidget);
    });

    testWidgets('meets the minimum 44x44 touch target', (tester) async {
      await tester.pumpWidget(
        _wrap(
          NavPill(
            variant: NavPillVariant.action,
            label: 'Importar',
            onTap: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      final size = tester.getSize(find.byType(NavPill));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(size.width, greaterThanOrEqualTo(44));
    });

    // Width (RLS-18). Failure modes: (1) the pill fills every width it is
    // given, pushing what sits beside it to another line; (2) hugging the
    // label shrinks a short pill below the 48 dp touch target; (3) a label
    // longer than the parent overflows instead of wrapping inside it.
    Widget inWidth(double width, String label) => _wrap(
          SizedBox(
            width: width,
            child: Align(
              alignment: Alignment.centerLeft,
              child: NavPill(
                variant: NavPillVariant.exit,
                label: label,
                onTap: () {},
              ),
            ),
          ),
          theme: AppTheme.light,
        );

    testWidgets('takes only its label width inside a 360 dp parent (RLS-18)',
        (tester) async {
      await tester.pumpWidget(inWidth(360, 'Sair'));

      final pill = tester.getSize(find.byType(NavPill));
      final text = tester.getSize(find.text('Sair'));
      expect(pill.width, lessThan(360));
      expect(pill.width, lessThanOrEqualTo(text.width + 2 * 16 + 0.5));
    });

    testWidgets('a one-letter label keeps a 48x48 touch target (RLS-18)',
        (tester) async {
      await tester.pumpWidget(inWidth(360, 'X'));

      final pill = tester.getSize(find.byType(NavPill));
      expect(pill.width, greaterThanOrEqualTo(48));
      expect(pill.height, greaterThanOrEqualTo(48));
    });

    testWidgets('a label wider than its parent wraps inside it (RLS-18)',
        (tester) async {
      await tester.pumpWidget(inWidth(120, 'Voltar para a biblioteca'));

      expect(tester.takeException(), isNull);
      expect(
          tester.getSize(find.byType(NavPill)).width, lessThanOrEqualTo(120));
    });
  });

  testWidgets(
      'every variant fits, stays tappable and keeps its label whole '
      '(LAY-11, LAY-12, LAY-17)', (tester) async {
    const labels = {
      NavPillVariant.back: 'Hino da Independência',
      NavPillVariant.exit: 'Sair',
      NavPillVariant.cancel: 'Cancelar',
      NavPillVariant.action: 'Exportar pacote',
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
                NavPill(variant: entry.key, label: entry.value, onTap: () {}),
            ],
          ),
        ),
      ),
      verify: (_) {
        for (final label in labels.values) {
          final shown =
              label == labels[NavPillVariant.back] ? '‹ $label' : label;
          expectTextNotCut(tester, find.text(shown));
        }
      },
    );
  });
}
