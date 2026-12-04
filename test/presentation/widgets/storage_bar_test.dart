import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/storage_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _mb = 1024 * 1024;

/// The four categories of PRF-46: 12,4 MB of tracks and 0,3 MB of database.
final _usage = [
  StorageSegment(label: 'Faixas de áudio', bytes: (12.4 * _mb).round()),
  StorageSegment(label: 'Letras e histórico', bytes: (0.3 * _mb).round()),
  const StorageSegment(label: 'Foto', bytes: 0),
  const StorageSegment(label: 'Temporários', bytes: 0),
];

const _empty = [
  StorageSegment(label: 'Faixas de áudio', bytes: 0),
  StorageSegment(label: 'Letras e histórico', bytes: 0),
  StorageSegment(label: 'Foto', bytes: 0),
  StorageSegment(label: 'Temporários', bytes: 0),
];

Future<void> _pump(
  WidgetTester tester,
  List<StorageSegment> segments, {
  ThemeData? theme,
}) =>
    tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: StorageBar(segments: segments),
        ),
      ),
    ));

Finder _segment(int i) => find.byKey(StorageBar.segmentKey(i));

void main() {
  group('StorageBar', () {
    testWidgets('legend lists every category in MB with one decimal (PRF-46)',
        (tester) async {
      await _pump(tester, _usage);

      expect(find.text('Faixas de áudio'), findsOneWidget);
      expect(find.text('12,4 MB'), findsOneWidget);
      expect(find.text('Letras e histórico'), findsOneWidget);
      expect(find.text('0,3 MB'), findsOneWidget);
      expect(find.text('Foto'), findsOneWidget);
      expect(find.text('Temporários'), findsOneWidget);
      expect(find.text('0,0 MB'), findsNWidgets(2));
    });

    testWidgets('legend numbers are in Geist Mono', (tester) async {
      await _pump(tester, _usage);

      expect(
        tester.widget<Text>(find.text('12,4 MB')).style!.fontFamily,
        CantaeTypography.mono.fontFamily,
      );
    });

    testWidgets('segments are sized by bytes, in tints of accent',
        (tester) async {
      await _pump(tester, _usage);
      final colors = AppTheme.light.extension<CantaeColors>()!;
      Color colorOf(int i) =>
          (tester.widget<Container>(_segment(i)).decoration! as BoxDecoration)
              .color!;

      expect(tester.getSize(_segment(0)).width,
          greaterThan(tester.getSize(_segment(1)).width * 30));
      expect(colorOf(0), colors.accent);
      expect(colorOf(1), isNot(colors.accent));
      // Zero-byte categories take no room in the bar.
      expect(_segment(2), findsNothing);
      expect(_segment(3), findsNothing);
    });

    testWidgets('all zero: an empty bar and every category still listed',
        (tester) async {
      await _pump(tester, _empty);

      expect(tester.takeException(), isNull);
      for (var i = 0; i < 4; i++) {
        expect(_segment(i), findsNothing);
      }
      expect(find.text('0,0 MB'), findsNWidgets(4));
    });

    testWidgets('reads as one summary item', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _usage);

      expect(
        find.bySemanticsLabel(
          'Faixas de áudio 12,4 MB, Letras e histórico 0,3 MB, '
          'Foto 0,0 MB, Temporários 0,0 MB',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('renders under the dark theme with its tokens', (tester) async {
      await _pump(tester, _usage, theme: AppTheme.dark);
      final colors = AppTheme.dark.extension<CantaeColors>()!;

      expect(tester.takeException(), isNull);
      expect(
        (tester.widget<Container>(_segment(0)).decoration! as BoxDecoration)
            .color,
        colors.accent,
      );
    });

    testWidgets('fits 360 dp at 130 % font', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, _usage);

      expect(tester.takeException(), isNull);
      expect(find.text('Letras e histórico'), findsOneWidget);
    });
  });
}
