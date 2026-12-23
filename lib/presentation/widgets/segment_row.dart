import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../domain/entities/custom_naipe.dart';
import '../../domain/studio/segment_rules.dart';
import '../../domain/studio/studio_draft.dart';
import '../../domain/studio/time_code.dart';
import '../providers/studio_notifier.dart' show SegmentEdge;
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';
import 'buttons.dart';
import 'naipe_labels.dart';
import 'voice_part_badge.dart';

/// How a segment's target reads: the color key, the letter and the name.
/// A segment without target reads "Escolher naipe" with a "?" badge.
({VoicePart part, String glyph, String name}) describeSegmentTarget(
  AppLocalizations l10n,
  SegmentTarget? target,
  List<CustomNaipe> customNaipes,
) {
  switch (target?.kind) {
    case null:
      return (part: VoicePart.todos, glyph: '?', name: l10n.segmentChooseNaipe);
    case SegmentTargetKind.playback:
      return (part: VoicePart.todos, glyph: 'P', name: l10n.trackPlayback);
    case SegmentTargetKind.custom:
      final name = customNaipes
              .where((c) => c.id == target!.customNaipeId)
              .firstOrNull
              ?.name ??
          l10n.naipeOther;
      return (
        part: VoicePart.todos,
        glyph: name.characters.first.toUpperCase(),
        name: name,
      );
    case SegmentTargetKind.naipe:
      final naipe = target!.naipe!;
      final part = voicePartForNaipe(naipe);
      return (
        part: part,
        glyph: naipeDisplayName(l10n, naipe).characters.first,
        name: naipeLabel(l10n, naipe, division: target.division),
      );
  }
}

/// A segment target's badge: the naipe's color and letter, or the neutral
/// badge with the custom naipe's initial, "P" (Playback) or "?" (none).
class SegmentTargetBadge extends StatelessWidget {
  const SegmentTargetBadge({
    super.key,
    required this.target,
    required this.customNaipes,
  });

  final SegmentTarget? target;
  final List<CustomNaipe> customNaipes;

  @override
  Widget build(BuildContext context) {
    final t = describeSegmentTarget(context.l10n, target, customNaipes);
    final standard = t.part != VoicePart.todos;
    return VoicePartBadge(
      variant: standard
          ? VoicePartBadgeVariant.filled
          : VoicePartBadgeVariant.custom,
      part: standard ? t.part : null,
      division: standard ? target?.division : null,
      glyph: standard ? null : t.glyph,
    );
  }
}

/// One segment of the Studio list (COMPONENTS.md `SegmentRow`, STU-15..21,
/// STU-26): target badge and name (tap to change it), start and end
/// `mm:ss.s` fields in Geist Mono, duration, its problems, "Ouvir"/"Parar"
/// and "Remover".
class SegmentRow extends StatelessWidget {
  const SegmentRow({
    super.key,
    required this.segment,
    required this.customNaipes,
    required this.issues,
    required this.onTarget,
    required this.onType,
    required this.onPreview,
    required this.onStop,
    required this.onRemove,
    this.startInvalid = false,
    this.endInvalid = false,
    this.playing = false,
  });

  final StudioSegment segment;
  final List<CustomNaipe> customNaipes;
  final List<SegmentIssue> issues;
  final bool startInvalid;
  final bool endInvalid;
  final bool playing;
  final VoidCallback onTarget;
  final void Function(SegmentEdge edge, String text) onType;
  final VoidCallback onPreview;
  final VoidCallback onStop;
  final VoidCallback onRemove;

  String _message(AppLocalizations l10n, SegmentIssue issue, String name) =>
      switch (issue) {
        SegmentIssue.noTarget => l10n.segmentIssueNoTarget,
        SegmentIssue.tooShort => l10n.segmentIssueTooShort,
        SegmentIssue.duplicateTarget => l10n.segmentIssueDuplicate(name),
        SegmentIssue.outOfBounds => l10n.invalidTime,
        SegmentIssue.overlap => l10n.segmentIssueOverlap,
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final target =
        describeSegmentTarget(context.l10n, segment.target, customNaipes);

    return Container(
      padding: const EdgeInsets.all(CantaeSpacing.space3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: context.l10n.segmentTarget(target.name),
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onTarget,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                          minHeight: CantaeSpacing.minTouchTarget),
                      child: Row(
                        children: [
                          SegmentTargetBadge(
                            target: segment.target,
                            customNaipes: customNaipes,
                          ),
                          const SizedBox(width: CantaeSpacing.space2),
                          Flexible(
                            child: Text(
                              target.name,
                              style: CantaeTypography.listTitle
                                  .copyWith(color: colors.text),
                            ),
                          ),
                          Icon(Icons.expand_more, color: colors.text2),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space2),
              Text(
                TimeCode.format(segment.endMs - segment.startMs),
                semanticsLabel: context.l10n.durationSpoken(
                  TimeCode.format(segment.endMs - segment.startMs),
                ),
                style: CantaeTypography.mono.copyWith(color: colors.text2),
              ),
            ],
          ),
          const SizedBox(height: CantaeSpacing.space2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TimeField(
                  key: ValueKey('${segment.id}-start'),
                  label: context.l10n.segmentStart,
                  ms: segment.startMs,
                  invalid: startInvalid,
                  onSubmit: (text) => onType(SegmentEdge.start, text),
                ),
              ),
              const SizedBox(width: CantaeSpacing.space2),
              Expanded(
                child: _TimeField(
                  key: ValueKey('${segment.id}-end'),
                  label: context.l10n.segmentEnd,
                  ms: segment.endMs,
                  invalid: endInvalid,
                  onSubmit: (text) => onType(SegmentEdge.end, text),
                ),
              ),
            ],
          ),
          for (final issue in issues) ...[
            const SizedBox(height: CantaeSpacing.space1),
            Text(
              _message(context.l10n, issue, target.name),
              style: CantaeTypography.bodySmall.copyWith(
                color: issue == SegmentIssue.overlap
                    ? colors.warningInline
                    : colors.onDanger,
              ),
            ),
          ],
          const SizedBox(height: CantaeSpacing.space2),
          Wrap(
            spacing: CantaeSpacing.space2,
            runSpacing: CantaeSpacing.space2,
            children: [
              TonalButton(
                label: playing ? context.l10n.stop : context.l10n.listen,
                semanticLabel: playing
                    ? context.l10n.stopSegmentOf(target.name)
                    : context.l10n.listenSegmentOf(target.name),
                positive: playing,
                onPressed: playing ? onStop : onPreview,
              ),
              TonalButton(
                label: context.l10n.remove,
                semanticLabel: context.l10n.removeSegmentOf(target.name),
                onPressed: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A `mm:ss.s` field: sends the text when submitted or left, and follows
/// the segment when it changes elsewhere (a drag) while not being edited.
class _TimeField extends StatefulWidget {
  const _TimeField({
    super.key,
    required this.label,
    required this.ms,
    required this.invalid,
    required this.onSubmit,
  });

  final String label;
  final int ms;
  final bool invalid;
  final ValueChanged<String> onSubmit;

  @override
  State<_TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<_TimeField> {
  late final _controller =
      TextEditingController(text: TimeCode.format(widget.ms));
  final _focus = FocusNode();

  // Submitting also unfocuses: the same text is sent once.
  String? _sent;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _submit(_controller.text);
    });
  }

  @override
  void didUpdateWidget(_TimeField old) {
    super.didUpdateWidget(old);
    final text = TimeCode.format(widget.ms);
    // A refusal (invalid flips) lets the same text be sent again (#1).
    if (old.ms != widget.ms || old.invalid != widget.invalid) _sent = null;
    if (old.ms != widget.ms && !_focus.hasFocus) _controller.text = text;
  }

  void _submit(String text) {
    if (text == _sent) return;
    if (text != TimeCode.format(widget.ms) || widget.invalid) {
      _sent = text;
      widget.onSubmit(text);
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
    final radius = BorderRadius.circular(CantaeRadii.radiusMd);
    return TextField(
      controller: _controller,
      focusNode: _focus,
      keyboardType: TextInputType.datetime,
      onSubmitted: _submit,
      style: CantaeTypography.mono.copyWith(color: colors.text),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: CantaeTypography.body.copyWith(color: colors.text2),
        errorText: widget.invalid ? context.l10n.invalidTime : null,
        errorStyle: CantaeTypography.caption.copyWith(color: colors.onDanger),
        filled: true,
        fillColor: colors.fillField,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.dangerSolid, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.dangerSolid, width: 2),
        ),
      ),
    );
  }
}
