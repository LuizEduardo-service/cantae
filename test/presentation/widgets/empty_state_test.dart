import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

void main() {
  group('EmptyState', () {
    testWidgets('renders icon, title and message', (tester) async {
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Nenhuma música ainda',
            message: 'Cadastre sua primeira música para começar.',
            primaryLabel: 'Cadastrar primeira música',
            onPrimary: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.byIcon(Icons.library_music), findsOneWidget);
      expect(find.text('Nenhuma música ainda'), findsOneWidget);
      expect(
        find.text('Cadastre sua primeira música para começar.'),
        findsOneWidget,
      );
    });

    testWidgets('renders only the primary action when no secondary given', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Título',
            message: 'Mensagem',
            primaryLabel: 'Ação primária',
            onPrimary: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Ação primária'), findsOneWidget);
      expect(find.text('Ação secundária'), findsNothing);
    });

    testWidgets('renders both actions when a secondary is given', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Título',
            message: 'Mensagem',
            primaryLabel: 'Ação primária',
            onPrimary: () {},
            secondaryLabel: 'Ação secundária',
            onSecondary: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Ação primária'), findsOneWidget);
      expect(find.text('Ação secundária'), findsOneWidget);
    });

    testWidgets('tapping the primary action fires its callback', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Título',
            message: 'Mensagem',
            primaryLabel: 'Ação primária',
            onPrimary: () => tapped = true,
          ),
          theme: AppTheme.light,
        ),
      );

      await tester.tap(find.text('Ação primária'));
      expect(tapped, isTrue);
    });

    testWidgets('tapping the secondary action fires its callback', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Título',
            message: 'Mensagem',
            primaryLabel: 'Ação primária',
            onPrimary: () {},
            secondaryLabel: 'Ação secundária',
            onSecondary: () => tapped = true,
          ),
          theme: AppTheme.light,
        ),
      );

      await tester.tap(find.text('Ação secundária'));
      expect(tapped, isTrue);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.library_music,
            title: 'Título',
            message: 'Mensagem',
            primaryLabel: 'Ação primária',
            onPrimary: () {},
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Título'), findsOneWidget);
    });

    // LMX-10: at 200 % the title stops at 1.6x (UI_SPEC: títulos até 1,6×);
    // the message still follows the system font to 2x.
    testWidgets('at 200 % the title grows to 1.6x, the message to 2x',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: EmptyState(
              icon: Icons.history,
              title: 'Nenhum ensaio registrado ainda',
              message: 'Ensaie no Modo solo.',
              primaryLabel: 'Ensaiar agora',
              onPrimary: () {},
            ),
          ),
        ),
      ));

      double scaled(String text) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
        return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
      }

      expect(scaled('Nenhum ensaio registrado ainda'),
          moreOrLessEquals(CantaeTypography.titleSheet.fontSize! * 1.6));
      expect(scaled('Ensaie no Modo solo.'),
          moreOrLessEquals(CantaeTypography.body.fontSize! * 2));
    });

    // LMX-12: a label that wraps makes its button taller, as PrimaryButton
    // and SecondaryButton do; a fixed 54 cut the second line.
    testWidgets('at 320 dp and 200 % wrapped action labels are not cut',
        (tester) async {
      await loadGeistFonts();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
              size: Size(320, 640), textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'Não deu para importar',
                message: 'Este pacote está corrompido ou foi alterado.',
                primaryLabel: 'Escolher outro pacote',
                onPrimary: () {},
                secondaryLabel: 'Voltar à Biblioteca',
                onSecondary: () {},
              ),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      expectTextNotCut(tester, find.text('Escolher outro pacote'));
      expectTextNotCut(tester, find.text('Voltar à Biblioteca'));
    });
  });
}
