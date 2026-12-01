import 'dart:ui' show Tristate;

import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/master_room_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

// Failure modes (CTL-01, CTL-04, CTL-14, CTL-17): a tap reaches the wrong
// action or a disabled button still acts; the loop's three labels or the
// positive "Desligar loop" do not show; the metronome's on state is only a
// color (the screen reader cannot tell); the BPM is not in Geist Mono; a
// disabled button gives no reason, or the reason sits below the row; the
// labels spill out of the buttons at 360 dp with 130 % font; the dark theme
// loses the tokens.
const _loopBlocked = 'Inicie a música para marcar o loop.';
const _noTempo = 'Esta música não tem andamento.';

Future<List<String>> _pump(
  WidgetTester tester, {
  String loopLabel = 'Marcar início do loop',
  bool loopPositive = false,
  bool loopEnabled = true,
  String? loopBlockedReason,
  String metronomeLabel = 'Metrônomo ♩ 72',
  bool metronomeOn = false,
  bool metronomeEnabled = true,
  String? metronomeBlockedReason,
  ThemeData? theme,
  double textScale = 1,
}) async {
  final calls = <String>[];
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(CantaeSpacing.space4),
          child: MasterRoomControls(
            loopLabel: loopLabel,
            loopPositive: loopPositive,
            onLoop: loopEnabled ? () => calls.add('loop') : null,
            loopBlockedReason: loopBlockedReason,
            metronomeLabel: metronomeLabel,
            metronomeOn: metronomeOn,
            onMetronome: metronomeEnabled ? () => calls.add('metronome') : null,
            metronomeBlockedReason: metronomeBlockedReason,
          ),
        ),
      ),
    ),
  ));
  return calls;
}

Finder _button(String label) => find.ancestor(
      of: find.text(label, findRichText: true),
      matching: find.byType(TonalButton),
    );

Color _fill(WidgetTester tester, String label) => tester
    .widget<Material>(
        find.descendant(of: _button(label), matching: find.byType(Material)))
    .color!;

void main() {
  for (final label in [
    'Marcar início do loop',
    'Marcar fim do loop',
    'Desligar loop',
  ]) {
    testWidgets('the loop button shows "$label" and acts on tap (CTL-01)',
        (tester) async {
      final calls = await _pump(
        tester,
        loopLabel: label,
        loopPositive: label == 'Desligar loop',
      );

      expect(find.text(label), findsOneWidget);
      await tester.tap(find.text(label));
      expect(calls, ['loop']);
    });
  }

  testWidgets('"Desligar loop" is positive; marking is neutral',
      (tester) async {
    final colors = AppTheme.light.extension<CantaeColors>()!;
    await _pump(tester, loopLabel: 'Desligar loop', loopPositive: true);
    expect(_fill(tester, 'Desligar loop'), colors.accentSoft);

    await _pump(tester, loopLabel: 'Marcar fim do loop');
    expect(_fill(tester, 'Marcar fim do loop'), colors.fillOnSurface);
  });

  testWidgets(
      'the metronome shows "Metrônomo ♩ 72" with the BPM in Geist Mono and '
      'toggles on tap (CTL-14)', (tester) async {
    final calls = await _pump(tester);

    expect(find.text('Metrônomo ♩ 72', findRichText: true), findsOneWidget);
    final rich = tester.widget<RichText>(
      find.text('Metrônomo ♩ 72', findRichText: true),
    );
    final spans = <TextSpan>[];
    rich.text.visitChildren((span) {
      if (span is TextSpan && span.text != null) spans.add(span);
      return true;
    });
    final bpm = spans.singleWhere((s) => s.text == '72');
    expect(bpm.style!.fontFamily, CantaeTypography.mono.fontFamily);
    final words = spans.singleWhere((s) => s.text!.startsWith('Metrônomo'));
    expect(words.style!.fontFamily, isNot(CantaeTypography.mono.fontFamily));

    await tester.tap(find.text('Metrônomo ♩ 72', findRichText: true));
    expect(calls, ['metronome']);
  });

  testWidgets(
      'the metronome on is positive and read as on; off is neutral and read '
      'as off (CTL-14)', (tester) async {
    final semantics = tester.ensureSemantics();
    final colors = AppTheme.light.extension<CantaeColors>()!;

    await _pump(tester, metronomeOn: true);
    expect(_fill(tester, 'Metrônomo ♩ 72'), colors.accentSoft);
    var node = tester
        .getSemantics(find.bySemanticsLabel('Metrônomo ♩ 72'))
        .getSemanticsData();
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isToggled, Tristate.isTrue);

    await _pump(tester);
    expect(_fill(tester, 'Metrônomo ♩ 72'), colors.fillOnSurface);
    node = tester
        .getSemantics(find.bySemanticsLabel('Metrônomo ♩ 72'))
        .getSemanticsData();
    expect(node.flagsCollection.isToggled, Tristate.isFalse);
    semantics.dispose();
  });

  testWidgets(
      'a stopped room: the loop is off with its phrase above the row '
      '(CTL-04)', (tester) async {
    final semantics = tester.ensureSemantics();
    final calls = await _pump(
      tester,
      loopEnabled: false,
      loopBlockedReason: _loopBlocked,
    );

    expect(find.text(_loopBlocked), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text(_loopBlocked)).dy,
      lessThanOrEqualTo(tester.getTopLeft(_button('Marcar início do loop')).dy),
    );
    expect(
      tester
          .getSemantics(find.text(_loopBlocked))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    final loop = tester
        .getSemantics(find.bySemanticsLabel('Marcar início do loop'))
        .getSemanticsData();
    expect(loop.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tap(find.text('Marcar início do loop'));
    expect(calls, isEmpty);
    semantics.dispose();
  });

  testWidgets(
      'a song without tempo: "Metrônomo" is off with "Esta música não tem '
      'andamento." (CTL-17)', (tester) async {
    final calls = await _pump(
      tester,
      metronomeLabel: 'Metrônomo',
      metronomeEnabled: false,
      metronomeBlockedReason: _noTempo,
    );

    expect(find.text('Metrônomo'), findsOneWidget);
    expect(find.text(_noTempo), findsOneWidget);
    await tester.tap(find.text('Metrônomo'));
    expect(calls, isEmpty);
    // The loop still works.
    await tester.tap(find.text('Marcar início do loop'));
    expect(calls, ['loop']);
  });

  testWidgets('both off: both phrases show, no phrase when both are on',
      (tester) async {
    await _pump(
      tester,
      loopEnabled: false,
      loopBlockedReason: _loopBlocked,
      metronomeLabel: 'Metrônomo',
      metronomeEnabled: false,
      metronomeBlockedReason: _noTempo,
    );
    expect(find.text(_loopBlocked), findsOneWidget);
    expect(find.text(_noTempo), findsOneWidget);

    await _pump(tester);
    expect(find.text(_loopBlocked), findsNothing);
    expect(find.text(_noTempo), findsNothing);
  });

  testWidgets(
      'fits 360 dp at 130 % in the dark theme: labels stay inside 44 dp '
      'buttons', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      loopEnabled: false,
      loopBlockedReason: _loopBlocked,
      metronomeOn: true,
      theme: AppTheme.dark,
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
    final dark = AppTheme.dark.extension<CantaeColors>()!;
    expect(_fill(tester, 'Metrônomo ♩ 72'), dark.accentSoft);
    expect(_fill(tester, 'Marcar início do loop'), dark.fillField);
    for (final label in ['Marcar início do loop', 'Metrônomo ♩ 72']) {
      final button = tester.getRect(_button(label));
      final text = tester.renderObject<RenderParagraph>(
        find.text(label, findRichText: true),
      );
      expect(button.height, greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      expect(button.right, lessThanOrEqualTo(360));
      // The whole wrapped label is laid out inside the button.
      expect(text.getMaxIntrinsicHeight(text.size.width),
          lessThanOrEqualTo(text.size.height),
          reason: label);
      expect(button.height, greaterThanOrEqualTo(text.size.height),
          reason: label);
    }
  });
}
