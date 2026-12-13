import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/inline_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

void main() {
  group('InlineBanner', () {
    testWidgets('renders title and message with no action', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const InlineBanner(
            variant: InlineBannerVariant.info,
            title: 'Título',
            message: 'Mensagem',
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Título'), findsOneWidget);
      expect(find.text('Mensagem'), findsOneWidget);
    });

    testWidgets('renders a tappable action with button semantics when given', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          InlineBanner(
            variant: InlineBannerVariant.error,
            title: 'Erro',
            message: 'Algo deu errado',
            actionLabel: 'Tentar de novo',
            onAction: () => tapped = true,
          ),
          theme: AppTheme.light,
        ),
      );

      final semantics = tester.getSemantics(find.text('Tentar de novo'));
      expect(semantics.flagsCollection.isButton, isTrue);

      await tester.tap(find.text('Tentar de novo'));
      expect(tapped, isTrue);
    });

    testWidgets('renders all 4 variants in both themes without error', (
      tester,
    ) async {
      for (final variant in InlineBannerVariant.values) {
        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            _wrap(
              InlineBanner(variant: variant, title: 'T', message: 'M'),
              theme: theme,
            ),
          );
          expect(find.text('T'), findsOneWidget);
        }
      }
    });

    testWidgets('a banner with only a title shows no empty message line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const InlineBanner(
            variant: InlineBannerVariant.warning,
            title: 'A sala fecha em 5 min sem atividade',
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('A sala fecha em 5 min sem atividade'), findsOneWidget);
      expect(find.byType(Text), findsOneWidget);
    });

    // Regression (ponytail review, phase 7): the action's tap area was only
    // its text line, 21 dp tall, under the 44 dp minimum (AGENTS.md §3).
    testWidgets('the action is at least a 44 x 44 dp touch target', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          InlineBanner(
            variant: InlineBannerVariant.error,
            title: 'Não deu para carregar a música.',
            actionLabel: 'Tentar de novo',
            onAction: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      final target = tester.getSize(find.ancestor(
        of: find.text('Tentar de novo'),
        matching: find.byType(InkWell),
      ));
      expect(target.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(target.width, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    });

    testWidgets('a second action sits beside the first, each ≥ 44 dp', (
      tester,
    ) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _wrap(
          InlineBanner(
            variant: InlineBannerVariant.warning,
            title: 'Você tem um corte em andamento.',
            actionLabel: 'Retomar corte',
            onAction: () => taps.add('retomar'),
            secondaryActionLabel: 'Descartar',
            onSecondaryAction: () => taps.add('descartar'),
          ),
          theme: AppTheme.dark,
        ),
      );

      await tester.tap(find.text('Retomar corte'));
      await tester.tap(find.text('Descartar'));

      expect(taps, ['retomar', 'descartar']);
      for (final label in ['Retomar corte', 'Descartar']) {
        final target = tester.getSize(find.widgetWithText(InkWell, label));
        expect(
            target.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      }
    });
  });
}
