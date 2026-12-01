import 'package:flutter/widgets.dart';

import '../theme/cantae_typography.dart';

/// A sentence whose numbers (times, counts, latency) are in Geist Mono and
/// whose words keep [style] (AGENTS.md: every number in Geist Mono).
class MonoNumbersText extends StatelessWidget {
  const MonoNumbersText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
  });

  static final _number = RegExp(r'\d+(?:[:.,]\d+)*');

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final mono = style.copyWith(fontFamily: CantaeTypography.mono.fontFamily);
    final spans = <TextSpan>[];
    var at = 0;
    for (final match in _number.allMatches(text)) {
      if (match.start > at) {
        spans
            .add(TextSpan(text: text.substring(at, match.start), style: style));
      }
      spans.add(TextSpan(text: match.group(0), style: mono));
      at = match.end;
    }
    if (at < text.length) {
      spans.add(TextSpan(text: text.substring(at), style: style));
    }
    return Text.rich(TextSpan(children: spans), textAlign: textAlign);
  }
}
