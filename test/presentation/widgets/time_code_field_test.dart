import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_colors.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/time_code_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (TCF-01..12, 20, 21):
// - the letters keyboard opens, or letters and symbols get into the text;
// - focus leaves the old text unselected, so a digit is appended to it;
// - the mask breaks while typing: digits land left, ":" or "." move or
//   vanish, a 6th digit is refused instead of pushing the oldest out;
// - backspace removes a mask character instead of the last digit;
// - erasing everything leaves an empty field instead of 00:00.0;
// - a value over 99:59.9 from outside is cut;
// - every keystroke is sent, or done + focus loss send twice;
// - a tap outside keeps the focus (mobile default), so nothing is sent;
// - leaving an unchanged field sends it again;
// - a refused text cannot be sent again (#1);
// - an outside change does not show, or overwrites what is being typed;
// - the compact field sends an invalid time instead of reverting;
// - numbers not in Geist Mono, a target under 44 dp, no field semantics.

class _Host extends StatefulWidget {
  const _Host({required this.field});
  final Widget Function(int ms, bool invalid) field;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int ms = 0;
  bool invalid = false;

  void set({int? ms, bool? invalid}) => setState(() {
        this.ms = ms ?? this.ms;
        this.invalid = invalid ?? this.invalid;
      });

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(children: [
            SizedBox(width: 200, child: widget.field(ms, invalid)),
            const SizedBox(key: Key('outside'), height: 200, width: 200),
          ]),
        ),
      );
}

Future<(List<String>, _HostState)> _pill(WidgetTester tester,
    {int ms = 0}) async {
  final sent = <String>[];
  await tester.pumpWidget(_Host(
    field: (ms, invalid) => TimeCodeField.pill(
      label: 'Início',
      ms: ms,
      invalid: invalid,
      onSubmit: sent.add,
    ),
  ));
  final host = tester.state<_HostState>(find.byType(_Host))..set(ms: ms);
  await tester.pump();
  return (sent, host);
}

Future<(List<int>, _HostState)> _compact(WidgetTester tester,
    {int ms = 0, bool accept = true}) async {
  final sent = <int>[];
  await tester.pumpWidget(_Host(
    field: (ms, _) => TimeCodeField.compact(
      label: 'Atraso',
      semanticLabel: 'Atraso de Soprano',
      ms: ms,
      onSubmit: (v) {
        sent.add(v);
        return accept;
      },
    ),
  ));
  final host = tester.state<_HostState>(find.byType(_Host))..set(ms: ms);
  await tester.pump();
  return (sent, host);
}

TextEditingValue _value(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.value;

String _text(WidgetTester tester) => _value(tester).text;

/// One keystroke the way the platform sends it: the selection is replaced.
Future<void> _key(WidgetTester tester, String char) async {
  final v = _value(tester);
  final s = v.selection;
  final text =
      s.isValid ? v.text.replaceRange(s.start, s.end, char) : v.text + char;
  final at = (s.isValid ? s.start : v.text.length) + char.length;
  tester.testTextInput.updateEditingValue(TextEditingValue(
      text: text, selection: TextSelection.collapsed(offset: at)));
  await tester.pump();
}

Future<void> _backspace(WidgetTester tester) async {
  final v = _value(tester);
  final s = v.selection;
  final (from, to) = !s.isValid
      ? (v.text.length - 1, v.text.length)
      : s.isCollapsed
          ? (s.start - 1, s.start)
          : (s.start, s.end);
  tester.testTextInput.updateEditingValue(TextEditingValue(
      text: v.text.replaceRange(from, to, ''),
      selection: TextSelection.collapsed(offset: from)));
  await tester.pump();
}

Future<void> _focus(WidgetTester tester) async {
  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
}

void main() {
  group('mask and keyboard', () {
    testWidgets('opens the number keyboard (TCF-01)', (tester) async {
      await _pill(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).keyboardType,
          TextInputType.number);
    });

    testWidgets('focus selects the whole text (TCF-02)', (tester) async {
      await _pill(tester, ms: 65400);
      await _focus(tester);
      final v = _value(tester);
      expect(v.text, '01:05.4');
      expect((v.selection.start, v.selection.end), (0, 7));
    });

    testWidgets('1 5 2 3 5 builds 15:23.5 from the right (TCF-03)',
        (tester) async {
      await _pill(tester, ms: 65400);
      await _focus(tester);
      final shown = <String>[];
      for (final d in ['1', '5', '2', '3', '5']) {
        await _key(tester, d);
        shown.add(_text(tester));
      }
      expect(shown, ['00:00.1', '00:01.5', '00:15.2', '01:52.3', '15:23.5']);
    });

    testWidgets('backspace removes the last digit (TCF-04)', (tester) async {
      await _pill(tester, ms: 923500); // 15:23.5
      await _focus(tester);
      await _key(tester, '1');
      for (final d in ['5', '2', '3', '5']) {
        await _key(tester, d);
      }
      await _backspace(tester);
      expect(_text(tester), '01:52.3');
    });

    testWidgets('a 6th digit pushes the oldest out (TCF-05)', (tester) async {
      await _pill(tester);
      await _focus(tester);
      for (final d in ['1', '5', '2', '3', '5', '6']) {
        await _key(tester, d);
      }
      expect(_text(tester), '52:35.6');
    });

    testWidgets('letters and symbols leave the text as it was (TCF-06)',
        (tester) async {
      await _pill(tester, ms: 1500);
      await _focus(tester);
      await _key(tester, '1');
      await _key(tester, 'a');
      expect(_text(tester), '00:00.1');
      await _key(tester, '-');
      expect(_text(tester), '00:00.1');
      // Pasted text with no digit.
      tester.testTextInput.updateEditingValue(const TextEditingValue(
          text: '00:00.1x:', selection: TextSelection.collapsed(offset: 9)));
      await tester.pump();
      expect(_text(tester), '00:00.1');
    });

    testWidgets('a paste with a letter is refused whole (TCF-06)',
        (tester) async {
      await _pill(tester, ms: 1500);
      await _focus(tester); // the whole text is selected
      await _key(tester, '1a2');
      expect(_text(tester), '00:01.5');
    });

    testWidgets('a digit typed mid-number enters on the right (TCF-24)',
        (tester) async {
      await _pill(tester, ms: 15200); // 00:15.2
      await _focus(tester);
      tester.testTextInput.updateEditingValue(const TextEditingValue(
          text: '00:15.2', selection: TextSelection.collapsed(offset: 4)));
      await tester.pump();
      await _key(tester, '9');
      expect(_text(tester), '01:52.9');
      tester.testTextInput.updateEditingValue(TextEditingValue(
          text: _text(tester),
          selection: const TextSelection.collapsed(offset: 1)));
      await tester.pump();
      await _backspace(tester);
      expect(_text(tester), '00:15.2');
    });

    testWidgets('typed digits mixed with a letter are refused (TCF-06)',
        (tester) async {
      await _pill(tester, ms: 1500);
      await _focus(tester);
      tester.testTextInput.updateEditingValue(const TextEditingValue(
          text: '00:01.5', selection: TextSelection.collapsed(offset: 7)));
      await tester.pump();
      await _key(tester, '1a2');
      expect(_text(tester), '00:01.5');
    });

    testWidgets('erasing everything shows 00:00.0 (TCF-20)', (tester) async {
      await _pill(tester, ms: 1500);
      await _focus(tester);
      await _backspace(tester); // the whole text is selected
      expect(_text(tester), '00:00.0');
      for (var i = 0; i < 8; i++) {
        await _backspace(tester);
      }
      expect(_text(tester), '00:00.0');
    });

    testWidgets('an outside value over 99:59.9 is not cut (TCF-21)',
        (tester) async {
      await _pill(tester, ms: 6000000);
      expect(_text(tester), '100:00.0');
    });

    testWidgets(
        'Geist Mono, at least 44 dp tall, read as a text field '
        'with its label (TCF-07)', (tester) async {
      final handle = tester.ensureSemantics();
      await _pill(tester);
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .style
              .fontFamily,
          CantaeTypography.mono.fontFamily);
      expect(tester.getSize(find.byType(TextField)).height,
          greaterThanOrEqualTo(44));
      expect(tester.getSemantics(find.byType(EditableText)),
          isSemantics(label: 'Início', isTextField: true, value: '00:00.0'));
      handle.dispose();
    });

    testWidgets(
        'compact: Geist Mono, 44 dp, its own screen-reader label '
        '(TCF-07)', (tester) async {
      final handle = tester.ensureSemantics();
      await _compact(tester);
      expect(find.text('Atraso'), findsOneWidget);
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .style
              .fontFamily,
          CantaeTypography.mono.fontFamily);
      expect(tester.getSize(find.byType(TimeCodeField)).height,
          greaterThanOrEqualTo(44));
      expect(find.bySemanticsLabel('Atraso de Soprano'), findsOneWidget);
      handle.dispose();
    });
  });

  for (final dark in [false, true]) {
    testWidgets(
        'compact border is at least 3:1 against the surface, '
        '${dark ? 'dark' : 'light'} (TCF-27)', (tester) async {
      final theme = dark ? AppTheme.dark : AppTheme.light;
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: TimeCodeField.compact(
              label: 'Atraso', ms: 0, onSubmit: (_) => true),
        ),
      ));
      final border = tester
          .widget<InputDecorator>(find.byType(InputDecorator))
          .decoration
          .enabledBorder!
          .borderSide
          .color;
      final surface = theme.extension<CantaeColors>()!.surface;
      final l1 = border.computeLuminance(), l2 = surface.computeLuminance();
      final ratio =
          (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
      expect(ratio, greaterThanOrEqualTo(3));
    });
  }

  group('submit', () {
    testWidgets(
        'typing sends nothing; done sends once; focus loss after '
        'done sends nothing more (TCF-08)', (tester) async {
      final (sent, _) = await _pill(tester);
      await _focus(tester);
      for (final d in ['1', '5']) {
        await _key(tester, d);
      }
      expect(sent, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(sent, ['00:01.5']);
    });

    testWidgets('focus loss sends (TCF-08)', (tester) async {
      final (sent, _) = await _pill(tester);
      await _focus(tester);
      await _key(tester, '7');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(sent, ['00:00.7']);
    });

    testWidgets('a tap outside drops the focus and sends (TCF-09)',
        (tester) async {
      final (sent, _) = await _pill(tester);
      await _focus(tester);
      await _key(tester, '7');
      await tester.tap(find.byKey(const Key('outside')));
      await tester.pump();
      expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isFalse);
      expect(sent, ['00:00.7']);
    });

    testWidgets('leaving an unchanged valid field sends nothing (TCF-10)',
        (tester) async {
      final (sent, _) = await _pill(tester, ms: 1500);
      await _focus(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(sent, isEmpty);
    });

    testWidgets('an invalid field resends its current value (TCF-10)',
        (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: TimeCodeField.pill(
              label: 'Início', ms: 1500, invalid: true, onSubmit: sent.add),
        ),
      ));
      await _focus(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(sent, ['00:01.5']);
    });

    testWidgets('a refused text can be sent again (TCF-11)', (tester) async {
      final (sent, host) = await _pill(tester);
      await _focus(tester);
      await _key(tester, '9');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      host.set(invalid: true);
      await tester.pump();
      await _focus(tester);
      await _key(tester, '9');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(sent, ['00:00.9', '00:00.9']);
    });

    testWidgets(
        'an outside change shows when not focused, and keeps the '
        'typed text while focused (TCF-12)', (tester) async {
      final (_, host) = await _pill(tester);
      host.set(ms: 3000);
      await tester.pump();
      expect(_text(tester), '00:03.0');

      await _focus(tester);
      await _key(tester, '4');
      host.set(ms: 5000);
      await tester.pump();
      expect(_text(tester), '00:00.4');
    });

    testWidgets('compact: a valid time is sent once as ms (TCF-08)',
        (tester) async {
      final (sent, _) = await _compact(tester);
      await _focus(tester);
      for (final d in ['1', '5']) {
        await _key(tester, d);
      }
      expect(sent, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(sent, [1500]);
    });

    testWidgets('compact: an invalid time reverts without sending',
        (tester) async {
      final (sent, _) = await _compact(tester, ms: 1500);
      await _focus(tester);
      for (final d in ['9', '9', '9']) {
        await _key(tester, d);
      }
      expect(_text(tester), '00:99.9');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(sent, isEmpty);
      expect(_text(tester), '00:01.5');
      expect(find.text('Tempo inválido.'), findsOneWidget);

      // The next edit hides it.
      await _focus(tester);
      await _key(tester, '2');
      expect(find.text('Tempo inválido.'), findsNothing);
    });

    testWidgets('compact: a time the parent refuses reverts (TCF-18)',
        (tester) async {
      final (sent, _) = await _compact(tester, ms: 1500, accept: false);
      await _focus(tester);
      await _key(tester, '3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump();
      expect(sent, [300]);
      expect(_text(tester), '00:01.5');
      expect(find.text('Tempo inválido.'), findsOneWidget);
    });

    testWidgets(
        'compact: a time the parent caps is accepted, no warning '
        '(TCF-18, TCF-23)', (tester) async {
      var ms = 1500;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TimeCodeField.compact(
              label: 'Fim',
              ms: ms,
              onSubmit: (v) {
                setState(() => ms = v > 5000 ? 5000 : v);
                return true;
              },
            ),
          ),
        ),
      ));
      await _focus(tester);
      await _key(tester, '9');
      await _key(tester, '0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump();
      expect(_text(tester), '00:05.0');
      expect(find.text('Tempo inválido.'), findsNothing);
    });

    testWidgets(
        'compact: the warning goes when the value changes from '
        'outside (TCF-18)', (tester) async {
      final (_, host) = await _compact(tester, ms: 1500);
      await _focus(tester);
      for (final d in ['9', '9', '9']) {
        await _key(tester, d);
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Tempo inválido.'), findsOneWidget);

      host.set(ms: 7000);
      await tester.pump();
      expect(_text(tester), '00:07.0');
      expect(find.text('Tempo inválido.'), findsNothing);
    });

    testWidgets(
        'compact: a refusal is announced to the screen reader '
        '(TCF-18)', (tester) async {
      await _compact(tester, ms: 1500);
      await _focus(tester);
      for (final d in ['9', '9', '9']) {
        await _key(tester, d);
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(tester.takeAnnouncements(),
          contains(isAccessibilityAnnouncement('Tempo inválido.')));
    });

    // Regression (Verifier iteration 3): a value capped to what it already
    // was looked like a refusal.
    testWidgets(
        'compact: a value capped to the current one is accepted, '
        'no warning (TCF-18, TCF-23)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: TimeCodeField.compact(
            label: 'Fim',
            ms: 5000,
            onSubmit: (v) => true, // capped to 5000, unchanged
          ),
        ),
      ));
      await _focus(tester);
      await _key(tester, '9');
      await _key(tester, '0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump();
      expect(_text(tester), '00:05.0');
      expect(find.text('Tempo inválido.'), findsNothing);
      expect(tester.takeAnnouncements(), isEmpty);
    });

    // Regression (ui-reviewer round 3): a focused field the person had not
    // typed in kept the old value and sent it back on leaving.
    testWidgets(
        'a focused, untouched field follows an outside change and '
        'sends nothing on leaving (TCF-12)', (tester) async {
      final (sent, host) = await _compact(tester, ms: 2000);
      await _focus(tester);
      host.set(ms: 7000);
      await tester.pump();
      await tester.pump();
      final v = _value(tester);
      expect(v.text, '00:07.0');
      expect((v.selection.start, v.selection.end), (0, 7));

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump();
      expect(sent, isEmpty);
      expect(find.text('Tempo inválido.'), findsNothing);
    });
  });
}
