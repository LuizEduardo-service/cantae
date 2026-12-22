import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/entities/naipe.dart';
import '../../l10n/l10n.dart';
import '../providers/lyrics_editor_notifier.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'choice_tile.dart';
import 'track_align_row.dart' show TrackAlignDuration;
import 'voice_part_badge.dart';
import 'naipe_labels.dart';

/// One line in the lyrics editor: collapsed (tempo, texto, selo + dinâmica,
/// "Editar") or expanded inline (texto, naipe, dinâmica). Invalid text or
/// dinâmica reverts on blur instead of showing a modal error, like
/// [TrackAlignRow]'s offset field. See `docs/design/COMPONENTS.md`.
///
/// SPEC_DEVIATION: design.md's interface takes a `LyricLine`; this takes a
/// [LyricDraftLine], because a just-added line has empty text and
/// `LyricLine` rejects that (T5 decision "rascunho na tela").
class LyricLineRow extends StatefulWidget {
  const LyricLineRow({
    super.key,
    required this.line,
    required this.isCurrent,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onTextChanged,
    required this.onNaipeChanged,
    required this.onDynamicsChanged,
  });

  final LyricDraftLine line;
  final bool isCurrent;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<String> onTextChanged;
  final ValueChanged<Naipe?> onNaipeChanged;
  final ValueChanged<String?> onDynamicsChanged;

  @override
  State<LyricLineRow> createState() => _LyricLineRowState();
}

class _LyricLineRowState extends State<LyricLineRow> {
  late final TextEditingController _textController;
  late final TextEditingController _dynamicsController;
  late final FocusNode _textFocus;
  late final FocusNode _dynamicsFocus;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.line.text);
    _dynamicsController =
        TextEditingController(text: widget.line.dynamics ?? '');
    _textFocus = FocusNode()..addListener(_onTextFocusChange);
    _dynamicsFocus = FocusNode()..addListener(_onDynamicsFocusChange);
  }

  @override
  void didUpdateWidget(LyricLineRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.line.text != widget.line.text &&
        _textController.text != widget.line.text) {
      _textController.text = widget.line.text;
    }
    final dynamics = widget.line.dynamics ?? '';
    if (oldWidget.line.dynamics != widget.line.dynamics &&
        _dynamicsController.text != dynamics) {
      _dynamicsController.text = dynamics;
    }
  }

  @override
  void dispose() {
    _textFocus
      ..removeListener(_onTextFocusChange)
      ..dispose();
    _dynamicsFocus
      ..removeListener(_onDynamicsFocusChange)
      ..dispose();
    _textController.dispose();
    _dynamicsController.dispose();
    super.dispose();
  }

  static bool _isValidText(String text) =>
      text.isNotEmpty && text.length <= lyricTextMaxLength;

  static bool _isValidDynamics(String text) =>
      text.length <= lyricDynamicsMaxLength;

  void _onTextFocusChange() {
    if (!_textFocus.hasFocus && !_isValidText(_textController.text)) {
      _textController.text = widget.line.text;
    }
  }

  void _onDynamicsFocusChange() {
    if (!_dynamicsFocus.hasFocus &&
        !_isValidDynamics(_dynamicsController.text)) {
      _dynamicsController.text = widget.line.dynamics ?? '';
    }
  }

  void _handleTextChanged(String value) {
    if (_isValidText(value)) widget.onTextChanged(value);
  }

  void _handleDynamicsChanged(String value) {
    if (!_isValidDynamics(value)) return;
    widget.onDynamicsChanged(value.isEmpty ? null : value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;

    return Semantics(
      container: true,
      label: widget.isCurrent ? context.l10n.lyricCurrentLine : null,
      child: Container(
        key: const ValueKey('lyric-line-card'),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(CantaeRadii.radiusMd),
          border: Border.all(
            color: widget.isCurrent ? colors.accent : colors.divider,
            width: widget.isCurrent ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.all(CantaeSpacing.space3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              line: widget.line,
              isCurrent: widget.isCurrent,
              expanded: widget.expanded,
              onToggleExpanded: widget.onToggleExpanded,
            ),
            if (widget.expanded) ...[
              const SizedBox(height: CantaeSpacing.space3),
              _Field(
                controller: _textController,
                focusNode: _textFocus,
                hint: context.l10n.lyricLineTextHint,
                onChanged: _handleTextChanged,
              ),
              const SizedBox(height: CantaeSpacing.space3),
              Text(
                context.l10n.naipeHeading,
                style: CantaeTypography.caption.copyWith(color: colors.text2),
              ),
              const SizedBox(height: CantaeSpacing.space1),
              _NaipeButton(
                naipe: widget.line.naipe,
                onChanged: widget.onNaipeChanged,
              ),
              const SizedBox(height: CantaeSpacing.space3),
              _Field(
                controller: _dynamicsController,
                focusNode: _dynamicsFocus,
                hint: context.l10n.lyricDynamicsHint,
                onChanged: _handleDynamicsChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.line,
    required this.isCurrent,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final LyricDraftLine line;
  final bool isCurrent;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final onsetMs = line.onsetMs;
    final button = _EditButton(
      label: expanded ? context.l10n.done : context.l10n.edit,
      onTap: onToggleExpanded,
    );

    return LayoutBuilder(builder: (context, constraints) {
      // With a large font the button would leave the text a few pixels:
      // it goes to its own line instead.
      final beside = _EditButton.widthOf(context, button.label) <=
          constraints.maxWidth / 3;
      final content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            onsetMs == null ? '—' : TrackAlignDuration.format(onsetMs),
            style: CantaeTypography.mono.copyWith(color: colors.text2),
          ),
          const SizedBox(width: CantaeSpacing.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (line.hasText)
                  Text(
                    line.text,
                    style: (isCurrent
                            ? CantaeTypography.listTitle
                            : CantaeTypography.body)
                        .copyWith(color: colors.text),
                  )
                else
                  Text(
                    context.l10n.lyricLineEmpty,
                    style: CantaeTypography.body.copyWith(color: colors.text3),
                  ),
                _NaipeLine(naipe: line.naipe, dynamics: line.dynamics),
              ],
            ),
          ),
          if (beside) ...[
            const SizedBox(width: CantaeSpacing.space2),
            button,
          ],
        ],
      );
      if (beside) return content;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          content,
          const SizedBox(height: CantaeSpacing.space2),
          Align(alignment: Alignment.centerRight, child: button),
        ],
      );
    });
  }
}

/// Selo + "Naipe · dinâmica" (spec P2 AC6): selo alone when there is no
/// dinâmica; dinâmica alone when there is no naipe.
class _NaipeLine extends StatelessWidget {
  const _NaipeLine({required this.naipe, required this.dynamics});

  final Naipe? naipe;
  final String? dynamics;

  @override
  Widget build(BuildContext context) {
    final naipe = this.naipe;
    final dynamics = this.dynamics;
    if (naipe == null && dynamics == null) return const SizedBox.shrink();

    final colors = Theme.of(context).extension<CantaeColors>()!;
    final style = CantaeTypography.caption.copyWith(color: colors.text2);

    return Padding(
      padding: const EdgeInsets.only(top: CantaeSpacing.space1),
      child: Row(
        children: [
          if (naipe != null)
            VoicePartBadge(
              variant: VoicePartBadgeVariant.filled,
              part: voicePartForNaipe(naipe),
              size: 18,
            ),
          if (naipe != null && dynamics != null)
            const SizedBox(width: CantaeSpacing.space1),
          if (dynamics != null)
            Flexible(
              child: Text(
                naipe == null
                    ? dynamics
                    : context.l10n.naipeWithDynamics(
                        naipeDisplayName(context.l10n, naipe),
                        dynamics,
                      ),
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  /// The width [label] takes with the system font, padding included.
  static double widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: CantaeTypography.label),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = math.max(
      painter.width + CantaeSpacing.space2 * 2,
      CantaeSpacing.minTouchTarget,
    );
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;

    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusXs),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: CantaeSpacing.minTouchTarget,
            minHeight: CantaeSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: CantaeSpacing.space2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.fillField,
            borderRadius: BorderRadius.circular(CantaeRadii.radiusXs),
          ),
          child: Text(
            label,
            style: CantaeTypography.label.copyWith(color: colors.text),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = BorderRadius.circular(CantaeRadii.radiusSm);

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      style: CantaeTypography.body.copyWith(color: colors.text),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: CantaeTypography.body.copyWith(color: colors.text3),
        filled: true,
        fillColor: colors.fillField,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: CantaeSpacing.space3,
          vertical: CantaeSpacing.space3,
        ),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.accent, width: 2),
        ),
      ),
    );
  }
}

/// The line's naipe: badge and name, opening [_pickNaipe] (NAI-14). Seven
/// options do not fit a segmented control on a 320 dp phone.
class _NaipeButton extends StatelessWidget {
  const _NaipeButton({required this.naipe, required this.onChanged});

  final Naipe? naipe;
  final ValueChanged<Naipe?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final naipe = this.naipe;
    final name = naipe == null
        ? context.l10n.naipeNone
        : naipeDisplayName(context.l10n, naipe);
    return Semantics(
      container: true,
      button: true,
      label: context.l10n.naipeOfLine(name),
      child: InkWell(
        onTap: () async {
          final picked = await _pickNaipe(context, naipe);
          if (picked != null) onChanged(picked.naipe);
        },
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: CantaeSpacing.minTouchTarget),
          child: ExcludeSemantics(
            child: Row(
              children: [
                if (naipe != null) ...[
                  NaipeBadge(naipe: naipe),
                  const SizedBox(width: CantaeSpacing.space3),
                ],
                Expanded(
                  child: Text(
                    name,
                    style: CantaeTypography.body.copyWith(color: colors.text),
                  ),
                ),
                Icon(Icons.expand_more, color: colors.text2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The six standard naipes and "Nenhum" as radios (NAI-15). Null when the
/// sheet was closed without a choice.
Future<({Naipe? naipe})?> _pickNaipe(BuildContext context, Naipe? current) {
  final colors = Theme.of(context).extension<CantaeColors>()!;
  return showModalBottomSheet<({Naipe? naipe})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: colors.scrim,
    builder: (context) {
      Widget tile(String label, Naipe? naipe) => Padding(
            padding: const EdgeInsets.only(bottom: CantaeSpacing.space2),
            child: ChoiceTile(
              label: label,
              voicePart: naipe == null ? null : voicePartForNaipe(naipe),
              selected: naipe == current,
              onChanged: (_) => Navigator.of(context).pop((naipe: naipe)),
            ),
          );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(CantaeRadii.radiusSheet),
          ),
        ),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.8,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(CantaeSpacing.space5),
              children: [
                Text(
                  context.l10n.naipeHeading,
                  style:
                      CantaeTypography.titleSheet.copyWith(color: colors.text),
                ),
                const SizedBox(height: CantaeSpacing.space3),
                for (final n in standardNaipes)
                  tile(naipeDisplayName(context.l10n, n), n),
                tile(context.l10n.naipeNone, null),
              ],
            ),
          ),
        ),
      );
    },
  );
}
