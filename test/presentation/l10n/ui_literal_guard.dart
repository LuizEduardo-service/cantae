// Finds UI text written in code instead of the ARB (L10N-11, 12).

/// A UI literal found at [line] (1-based).
class UiLiteral {
  const UiLiteral(this.line, this.text);

  final int line;
  final String text;

  @override
  String toString() => '$line: $text';
}

final _wordStart = RegExp(r'(^|[\s(])[A-ZÀ-Ý][a-zà-ÿ]');
final _accent = RegExp(r'[À-ÿ]');
final _twoWords = RegExp(r'[A-Za-zÀ-ÿ]+ [A-Za-zÀ-ÿ]{2,}');
final _interpolation = RegExp(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*');

/// Whether [text] reads as UI text: a capital starting a word, an accented
/// letter, or two words. A camelCase key, a snake_key, a route or a unit
/// ("MB") does not. Interpolations count as a word, so "$n linhas" is text.
bool looksLikeUiText(String text) {
  final t = text.replaceAll(_interpolation, 'x');
  return _wordStart.hasMatch(t) || _accent.hasMatch(t) || _twoWords.hasMatch(t);
}

const _skippedStarts = ['import ', 'export ', 'part ', 'library ', '@'];

/// The UI literals of a Dart [source], line by line. Skips comments,
/// directives, annotations and lines marked `// l10n-ignore`.
// shortcut: reads one line at a time, so a ''' multi-line string is not
// checked; upgrade if a screen starts using them for UI text.
List<UiLiteral> findUiLiterals(String source) {
  final found = <UiLiteral>[];
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trimLeft();
    if (line.contains('// l10n-ignore')) continue;
    if (_skippedStarts.any(trimmed.startsWith)) continue;
    for (final literal in _literalsOf(line)) {
      if (looksLikeUiText(literal)) found.add(UiLiteral(i + 1, literal));
    }
  }
  return found;
}

/// The contents of the quoted strings in [line], stopping at a `//` comment
/// outside a string.
List<String> _literalsOf(String line) {
  final literals = <String>[];
  String? quote;
  final current = StringBuffer();
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quote == null) {
      if (c == '/' && i + 1 < line.length && line[i + 1] == '/') break;
      if (c == "'" || c == '"') quote = c;
      continue;
    }
    if (c == r'\' && i + 1 < line.length) {
      current.write(line[i + 1]);
      i++;
    } else if (c == quote) {
      literals.add(current.toString());
      current.clear();
      quote = null;
    } else {
      current.write(c);
    }
  }
  return literals;
}

/// Problems with the lists of files allowed to keep literals: a listed path
/// that does not exist (L10N-13) or that has no literal left (L10N-14).
List<String> staleEntries(
  Iterable<String> listed,
  Map<String, List<UiLiteral>> literalsByPath,
) =>
    [
      for (final path in listed)
        if (!literalsByPath.containsKey(path))
          '$path: listed but not found; remove it from the list'
        else if (literalsByPath[path]!.isEmpty)
          '$path: has no UI literal left; remove it from the list',
    ];
