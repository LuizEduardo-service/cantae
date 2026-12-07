import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/widgets/cantae_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _label = 'Mostrar meu nome nas salas';

Future<void> _pump(
  WidgetTester tester, {
  required bool value,
  ValueChanged<bool>? onChanged,
  ThemeData? theme,
}) =>
    tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: CantaeSwitch(
            label: _label,
            value: value,
            onChanged: onChanged ?? (_) {},
          ),
        ),
      ),
    ));

Finder get _track => find.byKey(CantaeSwitch.trackKey);

Color? _trackColor(WidgetTester tester) =>
    (tester.widget<AnimatedContainer>(_track).decoration! as BoxDecoration)
        .color;

void main() {
  group('CantaeSwitch', () {
    testWidgets('on: accent track, 52 × 32, with the label', (tester) async {
      await _pump(tester, value: true);
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(find.text(_label), findsOneWidget);
      expect(_trackColor(tester), colors.accent);
      expect(tester.getSize(_track), const Size(52, 32));
    });

    testWidgets('off: switchOff track', (tester) async {
      await _pump(tester, value: false);
      final colors = AppTheme.light.extension<CantaeColors>()!;

      expect(_trackColor(tester), colors.switchOff);
    });

    testWidgets('thumb is white and sits right when on, left when off',
        (tester) async {
      await _pump(tester, value: true);
      final thumb = find.byKey(CantaeSwitch.thumbKey);
      final onX = tester.getCenter(thumb).dx;
      expect(
        (tester.widget<Container>(thumb).decoration! as BoxDecoration).color,
        Colors.white,
      );

      await _pump(tester, value: false);
      await tester.pumpAndSettle();
      expect(tester.getCenter(thumb).dx, lessThan(onX));
    });

    testWidgets('tapping the row calls back with the new value',
        (tester) async {
      final calls = <bool>[];
      await _pump(tester, value: true, onChanged: calls.add);

      await tester.tap(find.text(_label));
      expect(calls, [false]);

      await _pump(tester, value: false, onChanged: calls.add);
      await tester.tap(_track);
      expect(calls, [false, true]);
    });

    testWidgets('reads as one toggle with its label and state (PRF-51)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, value: true);

      final on = tester.getSemantics(find.bySemanticsLabel(_label));
      expect(on.flagsCollection.isToggled.toBoolOrNull(), isTrue);

      await _pump(tester, value: false);
      final off = tester.getSemantics(find.bySemanticsLabel(_label));
      expect(off.flagsCollection.isToggled.toBoolOrNull(), isFalse);
      handle.dispose();
    });

    testWidgets('the touch area is at least 44 dp high', (tester) async {
      await _pump(tester, value: true);

      expect(
        tester.getSize(find.byType(CantaeSwitch)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('renders under the dark theme with its tokens', (tester) async {
      await _pump(tester, value: false, theme: AppTheme.dark);
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      expect(_trackColor(tester), colors.switchOff);
    });

    testWidgets('fits 360 dp at 130 % font', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, value: true);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(_track), const Size(52, 32));
    });
  });
}
