import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/core/failures.dart';
import '../../../domain/entities/custom_naipe.dart';
import '../../../domain/entities/song.dart';
import '../../../domain/studio/segment_rules.dart';
import '../../../domain/studio/studio_draft.dart';
import '../../../domain/studio/time_code.dart';
import '../../providers/song_detail_providers.dart';
import '../../providers/studio_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/confirm_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/inline_banner.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/segment_row.dart';
import '../../widgets/toast.dart';
import '../../widgets/waveform_view.dart';
import 'segment_target_sheet.dart';
import 'studio_result_view.dart';

const _toasts = {
  StudioToast.unreadable: 'Não deu para ler este áudio. Use MP3, M4A ou WAV.',
  StudioToast.tooLarge: 'Este áudio é grande demais para o Studio.',
  StudioToast.noSpace: 'Falta espaço no celular para extrair as faixas.',
};

/// The Studio of one song (route `studio`, `/studio/:id`; spec STU-01..64):
/// empty, reading, editing, extracting, result and source-missing states;
/// the overlap, replace, leave and discard sheets; toasts for STU-05/06/38.
class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({super.key, required this.songId});

  final String songId;

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  StudioNotifier get _notifier =>
      ref.read(studioProvider(widget.songId).notifier);

  Song? get _song => ref
      .read(songByIdProvider(widget.songId))
      .valueOrNull
      ?.when(success: (s) => s, failure: (_) => null);

  void _leave() =>
      context.goNamed('song-detail', pathParameters: {'id': widget.songId});

  /// "Voltar": with a source imported it asks first (STU-49, STU-50).
  Future<void> _back() async {
    if (ref.read(studioProvider(widget.songId)) is! StudioEditing) {
      return _leave();
    }
    final discard = await ConfirmSheet.show(
      context,
      title: 'Sair do Studio?',
      message: 'Guarde o rascunho para continuar o corte depois.',
      safeLabel: 'Guardar rascunho',
      destructiveLabel: 'Descartar rascunho',
    );
    if (discard) {
      await _notifier.discard();
    } else {
      await _notifier.flush();
    }
    if (mounted) _leave();
  }

  /// "Descartar rascunho" on the missing-source state (STU-53).
  Future<void> _discard() async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: 'Descartar rascunho?',
      message: 'Os trechos deste corte serão apagados. A música não muda.',
      safeLabel: 'Cancelar',
      destructiveLabel: 'Descartar rascunho',
    );
    if (confirmed) await _notifier.discard();
  }

  /// "Extrair faixas": the overlap sheet, then the replace sheet
  /// (STU-28..30), then the extraction.
  Future<void> _extract(StudioEditing editing) async {
    final overlaps = editing.issues.values
        .any((issues) => issues.contains(SegmentIssue.overlap));
    if (overlaps &&
        !await ConfirmSheet.show(
          context,
          title: 'Há trechos sobrepostos',
          message: 'Parte do áudio vai entrar em mais de uma faixa.',
          safeLabel: 'Voltar',
          destructiveLabel: 'Extrair assim mesmo',
        )) {
      return;
    }
    final plan = await _notifier.plan();
    if (plan == null || !mounted) return;
    if (plan.replaced.isNotEmpty) {
      final names = plan.replaced
          .map((t) =>
              describeSegmentTarget(context.l10n, t, _customNaipes(_song)).name)
          .join(', ');
      final replace = await ConfirmSheet.show(
        context,
        title: 'Substituir faixas?',
        message: 'Estes naipes já têm faixa: $names. As faixas novas entram '
            'no lugar delas.',
        safeLabel: 'Cancelar',
        destructiveLabel: 'Substituir faixas',
      );
      if (!replace) return;
    }
    await _notifier.extract();
  }

  Future<void> _chooseTarget(StudioEditing editing, String id) async {
    final segment = editing.segments.firstWhere((s) => s.id == id);
    final target = await SegmentTargetSheet.show(
      context,
      current: segment.target,
      customNaipes: _customNaipes(_song),
    );
    if (target != null) _notifier.setTarget(id, target);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<StudioState>(studioProvider(widget.songId), (_, next) {
      final toast = switch (next) {
        StudioEmpty(:final toast) || StudioEditing(:final toast) => toast,
        _ => null,
      };
      if (toast != null) Toast.show(context, _toasts[toast]!);
    });
    final state = ref.watch(studioProvider(widget.songId));
    final songResult = ref.watch(songByIdProvider(widget.songId)).valueOrNull;
    final song = songResult?.when(success: (s) => s, failure: (_) => null);
    if (songResult?.when(
          success: (_) => false,
          failure: (f) => f is NotFoundFailure,
        ) ??
        false) {
      return const _NotFound();
    }
    final customs = _customNaipes(song);

    return PopScope(
      canPop: false,
      // System back = "Voltar" (STU-49); ignored while reading (STU-04) and
      // extracting, where "Cancelar extração" is the way out (STU-31).
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || state is StudioReading || state is StudioExtracting) {
          return;
        }
        unawaited(_back());
      },
      child: CantaeScaffold(
        // "Lendo o áudio…" shows no other action (STU-04).
        topLeft: state is StudioReading
            ? null
            : NavPill(
                variant: NavPillVariant.back,
                label: song?.name ?? 'Música',
                onTap: () => unawaited(_back()),
              ),
        body: switch (state) {
          StudioLoading() => const _Busy(text: null),
          StudioReading() => const _Busy(text: 'Lendo o áudio…'),
          StudioEmpty() => EmptyState(
              icon: Icons.content_cut,
              title: 'Nenhum áudio ainda',
              message: 'Importe o áudio com os naipes em sequência.',
              primaryLabel: 'Importar áudio',
              onPrimary: () => unawaited(_notifier.importSource()),
            ),
          StudioSourceMissing() => EmptyState(
              icon: Icons.error_outline,
              title: 'Áudio indisponível',
              message: 'O áudio deste corte não está mais disponível.',
              primaryLabel: 'Importar outro áudio',
              onPrimary: () => unawaited(_notifier.importSource()),
              secondaryLabel: 'Descartar rascunho',
              onSecondary: () => unawaited(_discard()),
            ),
          StudioEditing() => _EditingBody(
              editing: state,
              customNaipes: customs,
              notifier: _notifier,
              onTarget: (id) => unawaited(_chooseTarget(state, id)),
            ),
          StudioExtracting() => _ExtractingBody(
              extracting: state,
              customNaipes: customs,
            ),
          StudioResult() => StudioResultView(
              created: state.created,
              failed: state.failed,
              customNaipes: customs,
              sourceKept: state.sourceKept,
              onAlign: () => context.goNamed(
                'track-align',
                pathParameters: {'id': widget.songId},
              ),
              onDeleteSource: () => unawaited(_notifier.deleteSource()),
              onKeepSource: () => unawaited(_notifier.keepSource()),
              onRetry: _notifier.retry,
            ),
        },
        footer: switch (state) {
          StudioEditing() => PrimaryButton(
              label: 'Extrair faixas',
              onPressed:
                  state.canExtract ? () => unawaited(_extract(state)) : null,
            ),
          StudioExtracting() => SecondaryButton(
              label: 'Cancelar extração',
              onPressed: _notifier.cancelExtraction,
            ),
          _ => null,
        },
      ),
    );
  }
}

/// An unknown song id: the same not-found state as the Detalhe.
class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    void library() => context.goNamed('library');
    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: 'Biblioteca',
        onTap: library,
      ),
      body: EmptyState(
        icon: Icons.search_off,
        title: 'Música não encontrada',
        message:
            'Essa música não existe mais ou nunca existiu na sua biblioteca.',
        primaryLabel: 'Voltar à Biblioteca',
        onPrimary: library,
      ),
    );
  }
}

/// The song's own naipes, the custom targets a segment can take.
List<CustomNaipe> _customNaipes(Song? song) => [
      for (final t in song?.tracks ?? const [])
        if (t.customNaipe case final c?) c,
    ];

/// A spinner with an optional status, announced as a live region.
class _Busy extends StatelessWidget {
  const _Busy({required this.text});

  static const double _spinner = 28;

  final String? text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Center(
      child: Semantics(
        liveRegion: text != null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _spinner,
              height: _spinner,
              child: CircularProgressIndicator(color: colors.accent),
            ),
            if (text != null) ...[
              const SizedBox(height: CantaeSpacing.space4),
              Text(
                text!,
                textAlign: TextAlign.center,
                style: CantaeTypography.body.copyWith(color: colors.text),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditingBody extends StatelessWidget {
  const _EditingBody({
    required this.editing,
    required this.customNaipes,
    required this.notifier,
    required this.onTarget,
  });

  final StudioEditing editing;
  final List<CustomNaipe> customNaipes;
  final StudioNotifier notifier;
  final ValueChanged<String> onTarget;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final issues = editing.issues;
    final source = editing.source;

    return ListView(
      children: [
        const SizedBox(height: CantaeSpacing.space4),
        Text(
          'Studio',
          style: CantaeTypography.titlePage.copyWith(color: colors.text),
        ),
        const SizedBox(height: CantaeSpacing.space1),
        Text(
          source.fileName,
          style: CantaeTypography.body.copyWith(color: colors.text),
        ),
        MonoNumbersText(
          'Duração ${TimeCode.format(source.durationMs)}',
          style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
        ),
        const SizedBox(height: CantaeSpacing.space4),
        if (editing.peaks == null) ...[
          const InlineBanner(
            variant: InlineBannerVariant.warning,
            title: 'Não deu para desenhar a forma de onda.',
          ),
          const SizedBox(height: CantaeSpacing.space3),
        ],
        WaveformView(
          durationMs: source.durationMs,
          peaks: editing.peaks,
          playheadMs: editing.playheadMs,
          regions: [
            for (final s in editing.segments)
              _region(context.l10n, s.id, s.startMs, s.endMs, s.target),
          ],
          onMove: notifier.move,
          onSeek: notifier.setPlayhead,
        ),
        const SizedBox(height: CantaeSpacing.space6),
        Text(
          'Trechos',
          style: CantaeTypography.caption.copyWith(color: colors.text2),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        for (final s in editing.segments) ...[
          SegmentRow(
            key: ValueKey(s.id),
            segment: s,
            customNaipes: customNaipes,
            issues: issues[s.id] ?? const [],
            startInvalid: editing.isInvalid(s.id, SegmentEdge.start),
            endInvalid: editing.isInvalid(s.id, SegmentEdge.end),
            playing: editing.playingId == s.id,
            onTarget: () => onTarget(s.id),
            onType: (edge, text) => notifier.type(s.id, edge, text),
            onPreview: () => unawaited(notifier.preview(s.id)),
            onStop: () => unawaited(notifier.stopPreview()),
            onRemove: () => notifier.remove(s.id),
          ),
          const SizedBox(height: CantaeSpacing.space2),
        ],
        TonalButton(
          label: 'Adicionar trecho',
          onPressed: editing.canAdd ? notifier.addSegment : null,
        ),
        if (!editing.canAdd) ...[
          const SizedBox(height: CantaeSpacing.space1),
          MonoNumbersText(
            'Máximo de 16 trechos.',
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
        const SizedBox(height: CantaeSpacing.space4),
      ],
    );
  }

  WaveformRegion _region(
    AppLocalizations l10n,
    String id,
    int start,
    int end,
    SegmentTarget? target,
  ) {
    final t = describeSegmentTarget(l10n, target, customNaipes);
    return WaveformRegion(
      id: id,
      startMs: start,
      endMs: end,
      part: t.part,
      glyph: t.glyph,
      name: t.name,
    );
  }
}

/// "Soprano: 40 %" as a live region while the segments are cut (STU-31).
class _ExtractingBody extends StatelessWidget {
  const _ExtractingBody({
    required this.extracting,
    required this.customNaipes,
  });

  final StudioExtracting extracting;
  final List<CustomNaipe> customNaipes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final segment = extracting.editing.segments
        .where((s) => s.id == extracting.segmentId)
        .firstOrNull;
    final text = segment == null
        ? 'Extraindo faixas…'
        : '${describeSegmentTarget(context.l10n, segment.target, customNaipes).name}: '
            '${extracting.percent} %';
    return Center(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: segment == null ? null : extracting.percent / 100,
              color: colors.accent,
              backgroundColor: colors.fillSecondary,
            ),
            const SizedBox(height: CantaeSpacing.space4),
            MonoNumbersText(
              text,
              textAlign: TextAlign.center,
              style: CantaeTypography.body.copyWith(color: colors.text),
            ),
          ],
        ),
      ),
    );
  }
}
