import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../domain/studio/time_code.dart';
import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// A `mm:ss.s` time field (COMPONENTS.md `TimeCodeField`, TCF-01..21):
/// number keyboard, digits fill from the right like a stopwatch, the text is
/// selected on focus, and the value is sent only on done or focus loss
/// (a tap outside drops the focus).
///
/// [TimeCodeField.pill] sends the text and lets its parent judge it, showing
/// "Tempo inválido." while [invalid]. [TimeCodeField.compact] judges the text
/// itself: a valid time is sent as ms, and one that is invalid or that the
/// screen refuses (`onSubmit` returns false) reverts.
class TimeCodeField extends StatefulWidget {
  const TimeCodeField.pill({
    super.key,
    required this.label,
    required this.ms,
    required ValueChanged<String> onSubmit,
    this.invalid = false,
    this.semanticLabel,
  })  : _onText = onSubmit,
        _onMs = null;

  const TimeCodeField.compact({
    super.key,
    required this.label,
    required this.ms,
    required bool Function(int ms) onSubmit,
    this.semanticLabel,
  })  : _onText = null,
        _onMs = onSubmit,
        invalid = false;

  final String label;

  /// What the screen reader says instead of [label], when it needs context
  /// ("Atraso de Soprano").
  final String? semanticLabel;
  final int ms;
  final bool invalid;
  final ValueChanged<String>? _onText;

  /// Returns whether the screen took the value (it may adjust it).
  final bool Function(int ms)? _onMs;

  bool get _compact => _onMs != null;

  @override
  State<TimeCodeField> createState() => _TimeCodeFieldState();
}

class _TimeCodeFieldState extends State<TimeCodeField> {
  late final _controller =
      TextEditingController(text: TimeCode.format(widget.ms));
  final _focus = FocusNode();

  // Done also drops the focus: the same text is sent once.
  String? _sent;

  // The compact field reverted a refused time: say so until the next edit
  // (TCF-18).
  bool _refused = false;

  void _revert() {
    setState(() {
      _sent = null;
      _refused = true;
      _controller.text = TimeCode.format(widget.ms);
    });
    // The focus has left the field: say why the number went back.
    SemanticsService.sendAnnouncement(
        View.of(context), context.l10n.invalidTime, Directionality.of(context));
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      // After the tap has placed the cursor.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_focus.hasFocus) return;
        _controller.selection =
            TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
      });
    } else {
      _submit(_controller.text);
    }
  }

  @override
  void didUpdateWidget(TimeCodeField old) {
    super.didUpdateWidget(old);
    // A refusal (invalid flips) lets the same text be sent again (#1).
    if (old.ms != widget.ms || old.invalid != widget.invalid) _sent = null;
    // A new value from outside makes an old warning untrue.
    if (old.ms != widget.ms) _refused = false;
    if (old.ms == widget.ms) return;
    if (!_focus.hasFocus) {
      _controller.text = TimeCode.format(widget.ms);
    } else if (_controller.text == TimeCode.format(old.ms)) {
      // Focused but not typed in yet: show the new value, still selected,
      // so leaving sends nothing (TCF-12).
      _controller.value = TextEditingValue(
        text: TimeCode.format(widget.ms),
        selection: TextSelection(
            baseOffset: 0, extentOffset: TimeCode.format(widget.ms).length),
      );
    }
  }

  void _submit(String text) {
    if (text == _sent) return;
    if (text == TimeCode.format(widget.ms) && !widget.invalid) return;
    _sent = text;
    final onMs = widget._onMs;
    if (onMs == null) return widget._onText!(text);
    final ms = TimeCode.parse(text)
        .when<int?>(success: (v) => v, failure: (_) => null);
    if (ms == null) {
      _revert();
    } else {
      if (!onMs(ms)) return _revert();
      // An adjusted value (capped at the song end) may equal the old one:
      // show what the screen kept.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _focus.hasFocus) return;
        _controller.text = TimeCode.format(widget.ms);
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final compact = widget._compact;
    final radius = BorderRadius.circular(CantaeRadii.radiusMd);
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: radius,
          borderSide: width == 0
              ? BorderSide.none
              : BorderSide(color: color, width: width),
        );
    final label = Text(
      widget.label,
      semanticsLabel: widget.semanticLabel,
    );

    return ConstrainedBox(
      constraints:
          const BoxConstraints(minHeight: CantaeSpacing.minTouchTarget),
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        keyboardType: TextInputType.number,
        inputFormatters: const [_StopwatchFormatter()],
        onSubmitted: _submit,
        onChanged: (_) {
          if (_refused) setState(() => _refused = false);
        },
        onTapOutside: (_) => _focus.unfocus(),
        textAlign: compact ? TextAlign.right : TextAlign.start,
        style: CantaeTypography.mono.copyWith(color: colors.text),
        decoration: InputDecoration(
          label: label,
          labelStyle:
              (compact ? CantaeTypography.caption : CantaeTypography.body)
                  .copyWith(color: colors.text2),
          floatingLabelBehavior: compact ? FloatingLabelBehavior.always : null,
          isDense: compact,
          contentPadding: compact
              ? const EdgeInsets.symmetric(
                  horizontal: CantaeSpacing.space3,
                  vertical: CantaeSpacing.space2)
              : null,
          errorText:
              widget.invalid || _refused ? context.l10n.invalidTime : null,
          // Wraps in a narrow compact box instead of being cut.
          errorMaxLines: 3,
          errorStyle: CantaeTypography.caption.copyWith(color: colors.onDanger),
          filled: true,
          fillColor: compact ? colors.fillSecondary : colors.fillField,
          // text3: at least 3:1 against surface in both themes (TCF-27).
          border: border(colors.text3, compact ? 1 : 0),
          enabledBorder: border(colors.text3, compact ? 1 : 0),
          focusedBorder: border(colors.accent, 2),
          errorBorder: border(colors.dangerSolid, 2),
          focusedErrorBorder: border(colors.dangerSolid, 2),
        ),
      ),
    );
  }
}

/// A start and an end [TimeCodeField] side by side, or one above the other
/// when the system font makes them too wide for the width (TCF-19).
class TimeCodeFieldPair extends StatelessWidget {
  const TimeCodeFieldPair({super.key, required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    final field =
        MediaQuery.textScalerOf(context).scale(CantaeSpacing.timeFieldWidth);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 2 * field + CantaeSpacing.space2) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: start),
            const SizedBox(width: CantaeSpacing.space2),
            Expanded(child: end),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [start, const SizedBox(height: CantaeSpacing.space2), end],
      );
    });
  }
}

/// Keeps `mm:ss.s` like a stopwatch, wherever the cursor is (TCF-03..06,
/// 20, 24): typed digits enter on the right, a deletion removes the last
/// digit, a replaced range takes the new digits; an edit with anything but
/// digits, `:` or `.` is refused. The last five digits show, zero-padded.
class _StopwatchFormatter extends TextInputFormatter {
  const _StopwatchFormatter();

  static String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final before = oldValue.text, after = newValue.text;
    final inRange = _replacedRange(oldValue.selection, before, after);
    final digits = inRange == null
        ? _typed(before, after)
        : _bad(inRange)
            ? null
            : _digits(after);
    if (digits == null) return oldValue;
    return _show(digits);
  }

  /// What replaced a selected range (empty when it was erased), or `null`
  /// when the edit was not on the selection.
  static String? _replacedRange(
      TextSelection sel, String before, String after) {
    if (!sel.isValid || sel.isCollapsed) return null;
    final head = before.substring(0, sel.start);
    final tail = before.substring(sel.end);
    if (after.length < head.length + tail.length ||
        !after.startsWith(head) ||
        !after.endsWith(tail)) {
      return null;
    }
    return after.substring(head.length, after.length - tail.length);
  }

  /// A typed or erased character at the cursor, wherever it is: digits
  /// enter on the right, an erasure removes the last digit. `null` refuses.
  static String? _typed(String before, String after) {
    var start = 0;
    while (start < before.length &&
        start < after.length &&
        before[start] == after[start]) {
      start++;
    }
    var end = 0;
    while (end < before.length - start &&
        end < after.length - start &&
        before[before.length - 1 - end] == after[after.length - 1 - end]) {
      end++;
    }
    final removed = before.substring(start, before.length - end);
    final inserted = after.substring(start, after.length - end);
    if (_bad(inserted)) return null;
    final old = _digits(before);
    if (removed.isEmpty) return old + _digits(inserted);
    if (inserted.isEmpty) return old.substring(0, old.length - 1);
    return _digits(after);
  }

  static bool _bad(String text) => RegExp(r'[^\d:.]').hasMatch(text);

  static TextEditingValue _show(String typed) {
    var digits = typed;
    if (digits.length > 5) digits = digits.substring(digits.length - 5);
    digits = digits.padLeft(5, '0');
    final text = '${digits.substring(0, 2)}:${digits.substring(2, 4)}'
        '.${digits[4]}';
    return TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
