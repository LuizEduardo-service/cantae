import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/cantae_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: child);
}

void main() {
  group('CantaeScaffold', () {
    testWidgets('renders top slots and body, no footer', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const CantaeScaffold(
            topLeft: Text('Biblioteca'),
            topRight: Text('Importar'),
            body: Text('conteudo'),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Biblioteca'), findsOneWidget);
      expect(find.text('Importar'), findsOneWidget);
      expect(find.text('conteudo'), findsOneWidget);
      expect(find.byType(CantaeScaffold), findsOneWidget);
    });

    testWidgets('renders a footer when provided', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const CantaeScaffold(
            body: Text('conteudo'),
            footer: Text('rodape'),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('rodape'), findsOneWidget);
    });

    testWidgets('omits the footer slot entirely when not provided', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const CantaeScaffold(body: Text('conteudo')),
            theme: AppTheme.light),
      );

      expect(find.text('rodape'), findsNothing);
    });

    testWidgets('respects the device safe area via a SafeArea ancestor', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const CantaeScaffold(body: Text('conteudo')),
            theme: AppTheme.light),
      );

      final safeAreaFinder = find.ancestor(
        of: find.text('conteudo'),
        matching: find.byType(SafeArea),
      );
      expect(safeAreaFinder, findsOneWidget);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const CantaeScaffold(
            topLeft: Text('Biblioteca'),
            body: Text('conteudo'),
            footer: Text('rodape'),
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Biblioteca'), findsOneWidget);
      expect(find.text('conteudo'), findsOneWidget);
      expect(find.text('rodape'), findsOneWidget);
    });
    group('keyboard (issue #2)', () {
      const keyboard = 300.0;
      const screen = Size(390, 844);

      Future<void> pumpWithFields(WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = screen;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(
            CantaeScaffold(
              topLeft: const Text('Voltar', key: ValueKey('top')),
              body: ListView(
                children: [
                  for (var i = 0; i < 12; i++)
                    SizedBox(
                      height: 56,
                      child: TextField(key: ValueKey('field-$i')),
                    ),
                ],
              ),
              footer: const SizedBox(
                key: ValueKey('footer'),
                height: 54,
                child: Text('Salvar atrasos'),
              ),
            ),
            theme: AppTheme.light,
          ),
        );
      }

      testWidgets('the footer sits above an open keyboard (LAY-01, LAY-03)',
          (tester) async {
        await pumpWithFields(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();

        final footer = tester.getRect(find.byKey(const ValueKey('footer')));
        expect(footer.bottom, lessThanOrEqualTo(screen.height - keyboard));
        // Right above the keyboard: only the footer's own bottom padding.
        expect(
          footer.bottom,
          screen.height - keyboard - CantaeSpacing.safeBottom,
        );
        expect(find.text('Salvar atrasos').hitTestable(), findsOneWidget);
      });

      testWidgets(
          'a focused field stays between the top row and the footer '
          '(LAY-02)', (tester) async {
        await pumpWithFields(tester);
        final field = find.byKey(const ValueKey('field-9'));
        await tester.tap(field);
        await tester.pump();
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();

        final rect = tester.getRect(field);
        final top = tester.getRect(find.byKey(const ValueKey('top')));
        final footer = tester.getRect(find.byKey(const ValueKey('footer')));
        expect(rect.top, greaterThanOrEqualTo(top.bottom));
        expect(rect.bottom, lessThanOrEqualTo(footer.top));
        expect(rect.bottom, lessThanOrEqualTo(screen.height - keyboard));
      });

      testWidgets(
          'the footer goes back above the bottom safe area when the keyboard '
          'closes (LAY-04)', (tester) async {
        const safeArea = 34.0;
        tester.view.padding = const FakeViewPadding(bottom: safeArea);
        await pumpWithFields(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        final footer = tester.getRect(find.byKey(const ValueKey('footer')));
        expect(
          footer.bottom,
          screen.height - safeArea - CantaeSpacing.safeBottom,
        );
      });

      testWidgets('without a footer the body ends at the keyboard (LAY-19)',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = screen;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(
            const CantaeScaffold(
              body: SizedBox.expand(key: ValueKey('body')),
            ),
            theme: AppTheme.light,
          ),
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();

        final body = tester.getRect(find.byKey(const ValueKey('body')));
        expect(body.bottom, screen.height - keyboard);
      });
    });

    group('title (issue #8)', () {
      Future<void> pumpTitled(
        WidgetTester tester, {
        double scale = 1.0,
        Size size = const Size(320, 640),
        String? title = 'Biblioteca',
      }) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: CantaeScaffold(
              topLeft: const Text('Voltar', key: ValueKey('left')),
              topRight: const Text('Importar', key: ValueKey('right')),
              title: title,
              body: const SizedBox.expand(key: ValueKey('body')),
            ),
          ),
        );
      }

      testWidgets(
          'the title has its own line below the top row, full width '
          '(LAY-05)', (tester) async {
        await pumpTitled(tester);

        final title = tester.getRect(find.text('Biblioteca'));
        final left = tester.getRect(find.byKey(const ValueKey('left')));
        final right = tester.getRect(find.byKey(const ValueKey('right')));
        expect(title.top, greaterThanOrEqualTo(left.bottom));
        expect(title.top, greaterThanOrEqualTo(right.bottom));
        final paragraph =
            tester.renderObject<RenderParagraph>(find.text('Biblioteca'));
        expect(paragraph.constraints.maxWidth, 320 - 2 * CantaeSpacing.space5);
      });

      testWidgets('the title is titlePage and never grows past 44 px (LAY-06)',
          (tester) async {
        await pumpTitled(tester, scale: 2.0);

        final paragraph =
            tester.renderObject<RenderParagraph>(find.text('Biblioteca'));
        expect(paragraph.text.style?.fontSize, 32);
        expect(paragraph.textScaler.scale(32), lessThanOrEqualTo(44));
      });

      testWidgets('under the ceiling the title follows the scale (LAY-06)',
          (tester) async {
        await pumpTitled(tester, scale: 1.3);

        final paragraph =
            tester.renderObject<RenderParagraph>(find.text('Biblioteca'));
        expect(paragraph.textScaler.scale(32), closeTo(41.6, 0.01));
      });

      testWidgets('the title is a header for screen readers (LAY-05)',
          (tester) async {
        final handle = tester.ensureSemantics();
        await pumpTitled(tester);
        expect(
          tester.getSemantics(find.text('Biblioteca')),
          matchesSemantics(label: 'Biblioteca', isHeader: true),
        );
        handle.dispose();
      });

      testWidgets('below 1.0 the title follows the system scale (LAY-20)',
          (tester) async {
        await pumpTitled(tester, scale: 0.8);

        final paragraph =
            tester.renderObject<RenderParagraph>(find.text('Biblioteca'));
        expect(paragraph.textScaler.scale(32), closeTo(25.6, 0.01));
      });

      testWidgets(
          'without a title the body starts right below the top row '
          '(LAY-18)', (tester) async {
        await pumpTitled(tester, title: null);

        final left = tester.getRect(find.byKey(const ValueKey('left')));
        final right = tester.getRect(find.byKey(const ValueKey('right')));
        final body = tester.getRect(find.byKey(const ValueKey('body')));
        expect(
          body.top,
          left.bottom > right.bottom ? left.bottom : right.bottom,
        );
      });
    });

    group('top row at 320 dp (LAY-08)', () {
      Future<void> pumpTop(WidgetTester tester, String left) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(
            CantaeScaffold(
              topLeft: Text(left, key: const ValueKey('left')),
              topRight: const SizedBox(
                key: ValueKey('actions'),
                width: 140,
                height: 48,
              ),
              body: const SizedBox.expand(),
            ),
            theme: AppTheme.light,
          ),
        );
      }

      testWidgets('when both fit, the actions sit at the right end',
          (tester) async {
        await pumpTop(tester, '‹ Voltar');

        final actions = tester.getRect(find.byKey(const ValueKey('actions')));
        final left = tester.getRect(find.byKey(const ValueKey('left')));
        expect(actions.width, 140);
        expect(actions.right, 320 - CantaeSpacing.space5);
        expect(left.left, CantaeSpacing.space5);
      });

      testWidgets(
          'when both do not fit, the actions move to their own line, whole',
          (tester) async {
        await pumpTop(tester, '‹ Hino da Independência do Brasil');

        expect(tester.takeException(), isNull);
        final actions = tester.getRect(find.byKey(const ValueKey('actions')));
        final left = tester.getRect(find.byKey(const ValueKey('left')));
        expect(actions.width, 140);
        expect(actions.top, greaterThanOrEqualTo(left.bottom));
        expect(actions.right, lessThanOrEqualTo(320 - CantaeSpacing.space5));
        expect(left.right, lessThanOrEqualTo(320 - CantaeSpacing.space5));
      });

      testWidgets('with only actions, they sit at the right end',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _wrap(
            const CantaeScaffold(
              topRight: SizedBox(
                key: ValueKey('actions'),
                width: 140,
                height: 48,
              ),
              body: SizedBox.expand(),
            ),
            theme: AppTheme.light,
          ),
        );

        final actions = tester.getRect(find.byKey(const ValueKey('actions')));
        expect(actions.right, 320 - CantaeSpacing.space5);
      });
    });

    testWidgets(
        'from 600 dp wide the content is at most maxContentWidth, centered '
        '(LAY-09)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 960);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          const CantaeScaffold(
            topLeft: Text('Voltar', key: ValueKey('left')),
            title: 'Biblioteca',
            body: SizedBox.expand(key: ValueKey('body')),
            footer: SizedBox(
              key: ValueKey('footer'),
              height: 54,
              width: double.infinity,
            ),
          ),
          theme: AppTheme.light,
        ),
      );

      for (final key in ['body', 'footer']) {
        final rect = tester.getRect(find.byKey(ValueKey(key)));
        expect(
          rect.width,
          CantaeSpacing.maxContentWidth - 2 * CantaeSpacing.space5,
          reason: key,
        );
        expect(rect.left, 900 - rect.right, reason: '$key is centered');
      }
      final left = tester.getRect(find.byKey(const ValueKey('left')));
      expect(left.left,
          (900 - CantaeSpacing.maxContentWidth) / 2 + CantaeSpacing.space5);
      final title = tester.getRect(find.text('Biblioteca'));
      expect(title.left, left.left);
    });

    testWidgets('fits every size, scale and theme (LAY-17)', (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => CantaeScaffold(
          topLeft: const Text('‹ Biblioteca'),
          topRight: const Text('Exportar'),
          title: 'Hino da Independência do Brasil',
          body: ListView(
            children: const [Text('Coro e solistas, quatro naipes.')],
          ),
          footer: TonalButton(label: 'Salvar atrasos', onPressed: () {}),
        ),
      );
    });
  });
}
