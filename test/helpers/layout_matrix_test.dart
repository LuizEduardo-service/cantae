import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_matrix.dart';

void main() {
  group('expectLayoutMatrix', () {
    test('covers 4 sizes x 3 scales x 2 themes (LAY-14)', () {
      expect(layoutMatrixSizes, const [
        Size(320, 640),
        Size(360, 640),
        Size(390, 844),
        Size(600, 960),
      ]);
      expect(layoutMatrixScales, const [1.0, 1.3, 2.0]);
      expect(layoutMatrixCombinations, hasLength(24));
      expect(
        layoutMatrixCombinations.map((c) => c.label).toSet(),
        hasLength(24),
      );
    });

    testWidgets('passes a widget that fits everywhere (LAY-14)',
        (tester) async {
      final seen = <String>[];
      await expectLayoutMatrix(
        tester,
        (combination) {
          seen.add(combination.label);
          return const Scaffold(body: Center(child: Text('Ave Maria')));
        },
      );
      expect(seen, hasLength(24));
    });

    testWidgets(
        'fails naming size, scale and theme when the widget overflows (LAY-15)',
        (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => const Scaffold(
            body: Row(children: [SizedBox(width: 340, height: 10)]),
          ),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure, isA<TestFailure>());
      final message = failure.toString();
      expect(message, contains('320x640'));
      expect(message, contains('scale 1.0'));
      expect(message, contains('light'));
    });

    testWidgets('applies the size and the text scale of each combination',
        (tester) async {
      final measured = <String, (Size, double)>{};
      await expectLayoutMatrix(
        tester,
        (combination) => Scaffold(
          body: Builder(
            builder: (context) {
              measured[combination.label] = (
                MediaQuery.sizeOf(context),
                MediaQuery.textScalerOf(context).scale(10) / 10,
              );
              return const SizedBox();
            },
          ),
        ),
      );
      expect(measured['360x640 scale 1.3 dark'], (const Size(360, 640), 1.3));
      expect(measured['600x960 scale 2.0 light'], (const Size(600, 960), 2.0));
    });

    testWidgets('runs verify in every cell and names the cell when it fails',
        (tester) async {
      final verified = <String>[];
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => const Scaffold(body: Text('Ave Maria')),
          verify: (combination) {
            verified.add(combination.label);
            expect(combination.scale, lessThan(2.0));
          },
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(verified.first, '320x640 scale 1.0 light');
      expect(failure.toString(), contains('320x640 scale 2.0 light'));
    });

    // LMX-01: a state reached by taps (an onboarding step) is the one the
    // matrix checks, so prepare runs in every cell before the checks.
    testWidgets('runs prepare in every cell before checking (LMX-01)',
        (tester) async {
      final prepared = <String>[];
      await expectLayoutMatrix(
        tester,
        (_) => const Scaffold(body: Text('Ave Maria')),
        prepare: (combination) async => prepared.add(combination.label),
      );
      expect(prepared, hasLength(24));
    });

    testWidgets('names the cell when a check in prepare fails (LMX-02)',
        (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => const Scaffold(body: Text('Ave Maria')),
          prepare: (combination) async =>
              expect(combination.scale, lessThan(1.3)),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure.toString(), contains('320x640 scale 1.3 light'));
    });

    testWidgets('checks the layout prepare reached, not the first one (LMX-01)',
        (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => const Scaffold(body: _OverflowAfterTap()),
          prepare: (_) async {
            await tester.tap(find.text('Continuar'));
            await tester.pump();
          },
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure.toString(), contains('320x640 scale 1.0 light'));
      expect(failure.toString(), contains('layout error'));
    });

    testWidgets('expectTextNotCut fails on text clipped by a short box',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 120,
              height: 20,
              child: Text('Entrar com código da sala'),
            ),
          ),
        ),
      );
      expect(
        () => expectTextNotCut(tester, find.byType(Text)),
        throwsA(isA<TestFailure>()),
      );
    });

    testWidgets(
        'expectTextNotCut fails on a word broken mid-word by a narrow box',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(width: 40, child: Text('Contralto')),
          ),
        ),
      );
      expect(
        () => expectTextNotCut(tester, find.byType(Text)),
        throwsA(
          isA<TestFailure>().having(
            (failure) => failure.message,
            'message',
            contains('cut at the side'),
          ),
        ),
      );
    });

    testWidgets('expectTextNotCut passes on text that has room',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(width: 400, child: Text('Ave Maria')),
          ),
        ),
      );
      expectTextNotCut(tester, find.byType(Text));
    });

    testWidgets('fails when a tap target is under 48 dp (LAY-16)',
        (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 30,
                height: 30,
                child: Semantics(
                  button: true,
                  label: 'Tocar',
                  child: GestureDetector(onTap: () {}),
                ),
              ),
            ),
          ),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure, isA<TestFailure>());
      expect(failure.toString(), contains('320x640 scale 1.0 light'));
    });

    testWidgets(
        'fails naming androidTapTarget on a 46 dp target that passes the iOS '
        '44 dp check (LAY-16)', (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 46,
                height: 46,
                child: Semantics(
                  button: true,
                  label: 'Tocar',
                  child: GestureDetector(onTap: () {}),
                ),
              ),
            ),
          ),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure.toString(), contains('androidTapTarget'));
    });

    testWidgets(
        'fails naming labeledTapTarget on a tappable without a label '
        '(LAY-16)', (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 48,
                height: 48,
                child: GestureDetector(onTap: () {}),
              ),
            ),
          ),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure.toString(), contains('labeledTapTarget'));
    });

    testWidgets('fails when text contrast is too low (LAY-16)', (tester) async {
      Object? failure;
      try {
        await expectLayoutMatrix(
          tester,
          (_) => const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Text(
                'Ave Maria',
                style: TextStyle(color: Color(0xFFEEEEEE)),
              ),
            ),
          ),
        );
      } on TestFailure catch (error) {
        failure = error;
      }

      expect(failure, isA<TestFailure>());
    });
  });
}

/// Fits until "Continuar" is tapped, then overflows every width.
class _OverflowAfterTap extends StatefulWidget {
  const _OverflowAfterTap();

  @override
  State<_OverflowAfterTap> createState() => _OverflowAfterTapState();
}

class _OverflowAfterTapState extends State<_OverflowAfterTap> {
  var _tapped = false;

  @override
  Widget build(BuildContext context) => _tapped
      ? const Row(children: [SizedBox(width: 2000, height: 10)])
      : Center(
          child: FilledButton(
            onPressed: () => setState(() => _tapped = true),
            child: const Text('Continuar'),
          ),
        );
}
