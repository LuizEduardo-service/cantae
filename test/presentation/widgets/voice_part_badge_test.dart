import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/voice_part_colors.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/layout_matrix.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: Center(child: child)));
}

void main() {
  group('VoicePartBadge', () {
    testWidgets('filled variant renders the naipe letter', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(
            variant: VoicePartBadgeVariant.filled,
            part: VoicePart.soprano,
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('S'), findsOneWidget);
    });

    testWidgets('missing variant still renders the naipe letter', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(
            variant: VoicePartBadgeVariant.missing,
            part: VoicePart.tenor,
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('T'), findsOneWidget);
    });

    testWidgets(
        'missing variant renders with a dashed outline, not a solid fill', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(
            variant: VoicePartBadgeVariant.missing,
            part: VoicePart.tenor,
          ),
          theme: AppTheme.light,
        ),
      );

      expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
      final decoratedBox = tester.widget<DecoratedBox>(
        find.byType(DecoratedBox).first,
      );
      final decoration = decoratedBox.decoration as BoxDecoration;
      expect(decoration.color, isNull);
    });

    testWidgets('visitor variant renders "V"', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(variant: VoicePartBadgeVariant.visitor),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('V'), findsOneWidget);
    });

    testWidgets('all variant renders "Todos"', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(variant: VoicePartBadgeVariant.all),
          theme: AppTheme.light,
        ),
      );

      expect(find.text('Todos'), findsOneWidget);
    });

    testWidgets(
        'filled variant uses the naipe color, never color alone (letter present)',
        (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(
            variant: VoicePartBadgeVariant.filled,
            part: VoicePart.baixo,
          ),
          theme: AppTheme.light,
        ),
      );

      final decoratedBox = tester.widget<DecoratedBox>(
        find.byType(DecoratedBox).first,
      );
      final decoration = decoratedBox.decoration as BoxDecoration;
      expect(
        decoration.color,
        VoicePartColors.of(VoicePart.baixo, Brightness.light).background,
      );
      expect(find.text('B'), findsOneWidget);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VoicePartBadge(
            variant: VoicePartBadgeVariant.filled,
            part: VoicePart.contralto,
          ),
          theme: AppTheme.dark,
        ),
      );

      expect(find.text('C'), findsOneWidget);
    });
  });

  group('font scale (LAY-12, LAY-13)', () {
    Future<Size> badgeAt(WidgetTester tester, double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: VoicePartBadge(
                variant: VoicePartBadgeVariant.filled,
                part: VoicePart.soprano,
              ),
            ),
          ),
        ),
      );
      return tester.getSize(find.byType(VoicePartBadge));
    }

    testWidgets('at 200 % the badge is at least twice its 100 % size',
        (tester) async {
      final normal = await badgeAt(tester, 1.0);
      final large = await badgeAt(tester, 2.0);
      expect(large.width, greaterThanOrEqualTo(normal.width * 2));
      expect(large.height, greaterThanOrEqualTo(normal.height * 2));
    });

    testWidgets('at 200 % the letter stays whole inside the badge',
        (tester) async {
      await badgeAt(tester, 2.0);
      final badge = tester.getRect(find.byType(VoicePartBadge));
      final letter = tester.getRect(find.text('S'));
      expect(badge.contains(letter.topLeft), isTrue);
      expect(
          badge.contains(letter.bottomRight - const Offset(0.1, 0.1)), isTrue);
      expectTextNotCut(tester, find.text('S'));
    });

    testWidgets('every naipe variant fits the size and scale matrix',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => const Scaffold(
          body: Center(
            child: Wrap(
              spacing: 8,
              children: [
                VoicePartBadge(
                  variant: VoicePartBadgeVariant.filled,
                  part: VoicePart.tenor,
                ),
                VoicePartBadge(
                  variant: VoicePartBadgeVariant.missing,
                  part: VoicePart.baixo,
                ),
                VoicePartBadge(variant: VoicePartBadgeVariant.visitor),
                VoicePartBadge(
                  variant: VoicePartBadgeVariant.custom,
                  glyph: 'M',
                ),
              ],
            ),
          ),
        ),
        verify: (_) {
          for (final glyph in ['T', 'B', 'V', 'M']) {
            expectTextNotCut(tester, find.text(glyph));
          }
        },
      );
    });
  });
  // DIV-10: three characters widen the badge instead of being cut.
  testWidgets('division badges fit every size and scale', (tester) async {
    await expectLayoutMatrix(
      tester,
      (_) => Scaffold(
        body: Center(
          child: Wrap(
            spacing: 8,
            children: [
              for (final size in const [18.0, 22.0, 26.0]) ...[
                VoicePartBadge(
                  variant: VoicePartBadgeVariant.filled,
                  part: VoicePart.mezzo,
                  division: 2,
                  size: size,
                ),
                VoicePartBadge(
                  variant: VoicePartBadgeVariant.filled,
                  part: VoicePart.baritono,
                  division: 2,
                  size: size,
                ),
              ],
            ],
          ),
        ),
      ),
      verify: (_) {
        for (final glyph in ['Mz2', 'Br2']) {
          for (final element in find.text(glyph).evaluate()) {
            expectTextNotCut(
                tester, find.byElementPredicate((e) => e == element));
          }
        }
      },
    );
  });
}
