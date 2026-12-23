import 'dart:ui' show Tristate;

import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/geist_fonts.dart';
import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

void main() {
  setUpAll(loadGeistFonts);

  group('PrimaryButton', () {
    testWidgets('normal state renders the label and fires onPressed', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          PrimaryButton(label: 'Criar sala', onPressed: () => tapped = true),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Criar sala'), findsOneWidget);
      await tester.tap(find.text('Criar sala'));
      expect(tapped, isTrue);
    });

    testWidgets('loading state shows an indicator and the label, blocks taps', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          PrimaryButton(
            label: 'Salvando',
            onPressed: () => tapped = true,
            loading: true,
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Salvando'), findsOneWidget);

      await tester.tap(find.text('Salvando'), warnIfMissed: false);
      expect(tapped, isFalse);
    });

    testWidgets('disabled state (no onPressed) blocks taps', (tester) async {
      await tester.pumpWidget(
        _wrap(const PrimaryButton(label: 'Indisponível'),
            theme: AppTheme.light),
      );

      final semantics = tester.getSemantics(find.byType(PrimaryButton));
      expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('renders at pill height 54', (tester) async {
      await tester.pumpWidget(
        _wrap(
          PrimaryButton(label: 'Criar sala', onPressed: () {}),
          theme: AppTheme.light,
        ),
      );

      final size = tester.getSize(find.byType(PrimaryButton));
      expect(size.height, 54);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PrimaryButton(label: 'Criar sala', onPressed: () {}),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Criar sala'), findsOneWidget);
    });
  });

  group('SecondaryButton', () {
    testWidgets('normal state renders the label and fires onPressed', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          SecondaryButton(
            label: 'Entrar em sala',
            onPressed: () => tapped = true,
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Entrar em sala'), findsOneWidget);
      await tester.tap(find.text('Entrar em sala'));
      expect(tapped, isTrue);
    });

    testWidgets('renders at pill height 54', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SecondaryButton(label: 'Entrar em sala', onPressed: () {}),
          theme: AppTheme.light,
        ),
      );

      final size = tester.getSize(find.byType(SecondaryButton));
      expect(size.height, 54);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SecondaryButton(label: 'Entrar em sala', onPressed: () {}),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Entrar em sala'), findsOneWidget);
    });
  });

  group('TonalButton', () {
    Color fillOf(WidgetTester tester) => tester
        .widget<Material>(find.descendant(
          of: find.byType(TonalButton),
          matching: find.byType(Material),
        ))
        .color!;

    testWidgets('neutral uses fillOnSurface and fires onPressed', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(_wrap(
        TonalButton(
          label: 'Marcar início do loop',
          onPressed: () => tapped = true,
        ),
        theme: AppTheme.light,
      ));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(fillOf(tester), colors.fillOnSurface);
      await tester.tap(find.text('Marcar início do loop'));
      expect(tapped, isTrue);
    });

    testWidgets('positive uses accentSoft with onAccentSoft text', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(
        TonalButton(label: 'Desligar loop', positive: true, onPressed: () {}),
        theme: AppTheme.light,
      ));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(fillOf(tester), colors.accentSoft);
      final text = tester.widget<Text>(find.text('Desligar loop'));
      expect(text.style!.color, colors.onAccentSoft);
    });

    testWidgets('disabled (no onPressed): blocks taps, announced as disabled',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(
        const TonalButton(label: 'Marcar início do loop'),
        theme: AppTheme.light,
      ));
      final colors = AppTheme.light.extension<CantaeColors>()!;

      final node = tester.getSemantics(find.byType(TonalButton));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
      final text = tester.widget<Text>(find.text('Marcar início do loop'));
      expect(text.style!.color, colors.textDisabled);
      handle.dispose();
    });

    testWidgets('is minTouchTarget (48 dp) tall (LAY-10)', (tester) async {
      await tester.pumpWidget(_wrap(
        TonalButton(label: 'Desligar loop', onPressed: () {}),
        theme: AppTheme.light,
      ));

      expect(tester.getSize(find.byType(TonalButton)).height, 48);
    });

    testWidgets(
        'regression: a label that wraps at 130 % in half of 360 dp stays '
        'inside the button', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: TonalButton(
                    label: 'Marcar início do loop',
                    onPressed: () {},
                  ),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ));

      final button = tester.getRect(find.byType(TonalButton));
      final text = tester.renderObject<RenderParagraph>(
        find.text('Marcar início do loop', findRichText: true),
      );
      expect(button.height, greaterThanOrEqualTo(44));
      // The whole wrapped label is laid out, not cut by a fixed height.
      expect(text.getMaxIntrinsicHeight(text.size.width),
          lessThanOrEqualTo(text.size.height));
      expect(button.height, greaterThanOrEqualTo(text.size.height));
    });

    testWidgets('monoNumbers sets the numbers of the label in Geist Mono', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(
        TonalButton(
          label: 'Metrônomo ♩ 72',
          monoNumbers: true,
          onPressed: () {},
        ),
        theme: AppTheme.light,
      ));

      final rich = tester.widget<RichText>(
        find.text('Metrônomo ♩ 72', findRichText: true),
      );
      final spans = <TextSpan>[];
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) spans.add(span);
        return true;
      });
      expect(spans.singleWhere((s) => s.text == '72').style!.fontFamily,
          CantaeTypography.mono.fontFamily);
    });

    testWidgets('renders under the dark theme with its tokens', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(
        TonalButton(label: 'Desligar loop', positive: true, onPressed: () {}),
        theme: AppTheme.dark,
      ));
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      expect(fillOf(tester), colors.accentSoft);
    });
  });

  group('DestructiveButton', () {
    testWidgets('tonal variant renders dangerBg background and onDanger text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          DestructiveButton(
            label: 'Apagar desta música',
            onPressed: () {},
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Apagar desta música'), findsOneWidget);
      final material = tester.widget<Material>(
        find
            .ancestor(of: find.byType(InkWell), matching: find.byType(Material))
            .first,
      );
      expect(
          material.color, AppTheme.light.extension<CantaeColors>()!.dangerBg);
      final text = tester.widget<Text>(find.text('Apagar desta música'));
      expect(
        text.style?.color,
        AppTheme.light.extension<CantaeColors>()!.onDanger,
      );
    });

    testWidgets('solid variant renders dangerSolid background and white text', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          DestructiveButton(
            label: 'Apagar definitivamente',
            variant: DestructiveButtonVariant.solid,
            onPressed: () => tapped = true,
          ),
          theme: AppTheme.light,
        ),
      );

      final material = tester.widget<Material>(
        find
            .ancestor(of: find.byType(InkWell), matching: find.byType(Material))
            .first,
      );
      expect(
        material.color,
        AppTheme.light.extension<CantaeColors>()!.dangerSolid,
      );
      final text = tester.widget<Text>(find.text('Apagar definitivamente'));
      expect(text.style?.color, Colors.white);

      await tester.tap(find.text('Apagar definitivamente'));
      expect(tapped, isTrue);
    });

    testWidgets('disabled state (no onPressed) blocks taps', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const DestructiveButton(label: 'Indisponível'),
          theme: AppTheme.light,
        ),
      );

      final semantics = tester.getSemantics(find.byType(DestructiveButton));
      expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          DestructiveButton(
            label: 'Apagar desta música',
            onPressed: () {},
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('Apagar desta música'), findsOneWidget);
    });
  });

  group('size, scale and theme matrix (LAY-11, LAY-12, LAY-17)', () {
    testWidgets('a footer pair with long labels fits and stays tappable',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Entrar com código da sala',
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Iniciar para todos',
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        verify: (_) {
          expectTextNotCut(tester, find.text('Entrar com código da sala'));
          expectTextNotCut(tester, find.text('Iniciar para todos'));
        },
      );
    });

    testWidgets('a loading primary and a tonal button fit', (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton(
                    label: 'Preparando pacote para enviar',
                    onPressed: () {},
                    loading: true,
                  ),
                  const SizedBox(height: 8),
                  TonalButton(
                    label: 'Aprovar Marina como visitante',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
        verify: (_) {
          expectTextNotCut(tester, find.text('Preparando pacote para enviar'));
          expectTextNotCut(tester, find.text('Aprovar Marina como visitante'));
        },
      );
    });

    testWidgets('a destructive button grows instead of cutting its label',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DestructiveButton(
                label: 'Apagar definitivamente',
                onPressed: () {},
              ),
            ),
          ),
        ),
        verify: (_) {
          expectTextNotCut(tester, find.text('Apagar definitivamente'));
        },
      );
    });
  });

  // telas-sala (T11): the room footer's buttons carry an icon (UI_SPEC §6.9
  // "com ícone") and are at least 56 dp tall. What can go wrong: the icon
  // is missing or after the label, the screen reader reads the icon, or the
  // height stays at the default.
  group('icon and minHeight', () {
    for (final (name, build) in <(String, Widget Function())>[
      (
        'PrimaryButton',
        () => PrimaryButton(
              label: 'Iniciar para todos',
              icon: Icons.play_arrow_rounded,
              minHeight: CantaeSpacing.roomActionHeight,
              onPressed: () {},
            ),
      ),
      (
        'TonalButton',
        () => TonalButton(
              label: 'Silenciar',
              icon: Icons.volume_up_rounded,
              minHeight: CantaeSpacing.roomActionHeight,
              onPressed: () {},
            ),
      ),
    ]) {
      testWidgets('$name: icon before the label, read as the label only',
          (tester) async {
        final semantics = tester.ensureSemantics();
        final button = build();
        await tester.pumpWidget(_wrap(button, theme: AppTheme.light));

        final label = (button is PrimaryButton)
            ? button.label
            : (button as TonalButton).label;
        final icon = find.byType(Icon);
        expect(icon, findsOneWidget);
        expect(tester.getRect(icon).right,
            lessThanOrEqualTo(tester.getRect(find.text(label)).left));
        expect(tester.getSize(icon).width, CantaeSpacing.buttonIcon);
        expect(
            tester.getSemantics(find.byType(button.runtimeType)).label, label);
        expect(tester.getSize(find.byType(button.runtimeType)).height,
            greaterThanOrEqualTo(CantaeSpacing.roomActionHeight));
        semantics.dispose();
      });
    }
  });
}
