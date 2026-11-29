import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/mono_numbers_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (AGENTS.md: every number in Geist Mono): a time, count or
// latency inside a sentence stays in Geist; the words go mono too; the text
// is cut or read in pieces by the screen reader.
void main() {
  Future<void> pump(WidgetTester tester, String text, {ThemeData? theme}) =>
      tester.pumpWidget(MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: MonoNumbersText(text, style: CantaeTypography.body),
        ),
      ));

  List<InlineSpan> spansOf(WidgetTester tester) {
    final text = tester.widget<Text>(find.byType(Text));
    return (text.textSpan! as TextSpan).children!;
  }

  testWidgets('numbers in Geist Mono, words in the given style',
      (tester) async {
    await pump(tester, 'Tocando · 0:52 de 2:58');

    final spans = spansOf(tester).cast<TextSpan>();
    expect(spans.map((s) => s.text).join(), 'Tocando · 0:52 de 2:58');
    final mono = spans
        .where((s) => s.style?.fontFamily == CantaeTypography.mono.fontFamily);
    expect(mono.map((s) => s.text), ['0:52', '2:58']);
    final words = spans.firstWhere((s) => s.text == 'Tocando · ');
    expect(words.style?.fontFamily, CantaeTypography.body.fontFamily);
  });

  testWidgets('one item for the screen reader, also in the dark theme',
      (tester) async {
    await pump(tester, '2 de 3 prontos', theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('2 de 3 prontos'), findsOneWidget);
  });
}
