import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/studio/studio_extractor.dart';
import '../../data/studio/studio_source_importer.dart';
import '../../domain/entities/song.dart';
import '../../domain/library/track_file_picker.dart';
import '../../domain/repositories/song_repository.dart';
import '../../domain/studio/extraction_plan.dart';
import '../../domain/studio/segment_rules.dart';
import '../../domain/studio/studio_draft.dart';
import '../../domain/studio/studio_ports.dart';
import '../../domain/studio/time_code.dart';
import 'library_providers.dart';
import 'segment_preview_player.dart';
import 'song_detail_providers.dart';
import 'song_repository_provider.dart';
import 'studio_providers.dart';
import 'track_upload_providers.dart';

/// A toast the screen shows once (STU-05, STU-06, STU-38).
enum StudioToast { unreadable, tooLarge, noSpace }

enum SegmentEdge { start, end }

sealed class StudioState {
  const StudioState();
}

final class StudioLoading extends StudioState {
  const StudioLoading();
}

/// "Importe o áudio com os naipes em sequência." (STU-02).
final class StudioEmpty extends StudioState {
  const StudioEmpty([this.toast]);

  final StudioToast? toast;
}

/// "Lendo o áudio…" (STU-04).
final class StudioReading extends StudioState {
  const StudioReading();
}

/// "O áudio deste corte não está mais disponível." (STU-53).
final class StudioSourceMissing extends StudioState {
  const StudioSourceMissing();
}

const _keep = Object();

final class StudioEditing extends StudioState {
  const StudioEditing({
    required this.source,
    required this.sourcePath,
    required this.segments,
    this.peaks,
    this.playheadMs = 0,
    this.invalid = const {},
    this.playingId,
    this.toast,
  });

  final StudioSource source;
  final String sourcePath;
  final List<StudioSegment> segments;

  /// Null when the waveform could not be drawn (STU-63).
  final Uint8List? peaks;
  final int playheadMs;

  /// Fields showing "Tempo inválido." (STU-17).
  final Set<(String, SegmentEdge)> invalid;

  /// The segment being previewed.
  final String? playingId;
  final StudioToast? toast;

  Map<String, List<SegmentIssue>> get issues =>
      SegmentRules.check(segments, source.durationMs);
  bool get canExtract => SegmentRules.canExtract(segments, source.durationMs);
  bool get canAdd => SegmentRules.canAdd(segments);
  bool isInvalid(String id, SegmentEdge edge) => invalid.contains((id, edge));

  /// Every change clears the toast.
  StudioEditing copyWith({
    List<StudioSegment>? segments,
    int? playheadMs,
    Set<(String, SegmentEdge)>? invalid,
    Object? playingId = _keep,
    StudioToast? toast,
  }) =>
      StudioEditing(
        source: source,
        sourcePath: sourcePath,
        segments: segments ?? this.segments,
        peaks: peaks,
        playheadMs: playheadMs ?? this.playheadMs,
        invalid: invalid ?? this.invalid,
        playingId:
            identical(playingId, _keep) ? this.playingId : playingId as String?,
        toast: toast,
      );
}

/// "Soprano: 40 %" (STU-31). [editing] is where a cancel goes back to.
final class StudioExtracting extends StudioState {
  const StudioExtracting(this.editing, [this.segmentId, this.percent = 0]);

  final StudioEditing editing;
  final String? segmentId;
  final int percent;
}

/// STU-41..46. [sourceKept] is null until the source choice is made.
final class StudioResult extends StudioState {
  const StudioResult({
    required this.editing,
    required this.created,
    required this.failed,
    this.sourceKept,
  });

  /// The draft after the run, for "Tentar de novo".
  final StudioEditing editing;
  final List<StudioSegment> created;
  final List<StudioSegment> failed;
  final bool? sourceKept;
}

/// Whether the song has a Studio draft (banner on the Detalhe, STU-51).
final studioDraftExistsProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, songId) async =>
        (await ref.watch(studioDraftRepositoryProvider).exists(songId))
            .when(success: (e) => e, failure: (_) => false));

/// Builds the preview player when the first segment is heard. Overridden
/// in tests.
final segmentPreviewFactoryProvider = Provider<SegmentPreviewPlayer Function()>(
    (ref) => SegmentPreviewPlayer.new);

/// The Studio of one song.
final studioProvider = StateNotifierProvider.autoDispose
    .family<StudioNotifier, StudioState, String>(
  (ref, songId) => StudioNotifier(
    songId: songId,
    drafts: ref.watch(studioDraftRepositoryProvider),
    importer: ref.watch(studioSourceImporterProvider),
    extractor: ref.watch(studioExtractorProvider),
    picker: ref.watch(trackFilePickerProvider),
    songs: ref.watch(songRepositoryProvider),
    resolveStudioRoot: ref.watch(studioRootProvider),
    createPreview: ref.watch(segmentPreviewFactoryProvider),
    newId: ref.watch(newIdProvider),
    onPublished: () {
      ref.invalidate(songsProvider);
      ref.invalidate(songByIdProvider(songId));
    },
    onDraftChanged: () => ref.invalidate(studioDraftExistsProvider(songId)),
  ),
);

class StudioNotifier extends StateNotifier<StudioState> {
  StudioNotifier({
    required this.songId,
    required StudioDraftRepository drafts,
    required StudioSourceImporter importer,
    required StudioExtractor extractor,
    required TrackFilePicker picker,
    required SongRepository songs,
    required Future<Directory> Function() resolveStudioRoot,
    required SegmentPreviewPlayer Function() createPreview,
    required String Function() newId,
    required void Function() onPublished,
    required void Function() onDraftChanged,
  })  : _drafts = drafts,
        _importer = importer,
        _extractor = extractor,
        _picker = picker,
        _songs = songs,
        _resolveStudioRoot = resolveStudioRoot,
        _createPreview = createPreview,
        _newId = newId,
        _onPublished = onPublished,
        _onDraftChanged = onDraftChanged,
        super(const StudioLoading()) {
    unawaited(_load());
  }

  final String songId;
  final StudioDraftRepository _drafts;
  final StudioSourceImporter _importer;
  final StudioExtractor _extractor;
  final TrackFilePicker _picker;
  final SongRepository _songs;
  final Future<Directory> Function() _resolveStudioRoot;
  final SegmentPreviewPlayer Function() _createPreview;
  final String Function() _newId;
  final void Function() _onPublished;
  final void Function() _onDraftChanged;

  SegmentPreviewPlayer? _preview;
  StreamSubscription<String?>? _previewSub;
  Timer? _saveTimer;

  // The last refused text of each flagged field, retried when the other end
  // of its segment moves (#1).
  final _refused = <(String, SegmentEdge), String>{};
  bool _extracting = false;

  static const _saveDelay = Duration(milliseconds: 300);

  Future<void> _load() async {
    final draft = (await _drafts.load(songId))
        .when<StudioDraft?>(success: (d) => d, failure: (_) => null);
    if (!mounted) return;
    if (draft == null) {
      state = const StudioEmpty();
      return;
    }
    final editing = await _editing(draft);
    if (!mounted) return;
    state = editing ?? const StudioSourceMissing();
  }

  /// Null when the source file is gone (STU-53).
  Future<StudioEditing?> _editing(StudioDraft draft) async {
    final root = await _resolveStudioRoot();
    final path =
        StudioSourceImporter.sourcePath(root, songId, draft.source.format);
    if (!await File(path).exists()) return null;
    Uint8List? peaks;
    if (draft.source.hasWaveform) {
      try {
        peaks = await File(StudioSourceImporter.waveformPath(root, songId))
            .readAsBytes();
      } on FileSystemException {
        peaks = null;
      }
    }
    return StudioEditing(
      source: draft.source,
      sourcePath: path,
      segments: draft.segments,
      peaks: peaks,
    );
  }

  /// "Importar áudio" / "Importar outro áudio" (STU-03, STU-09).
  Future<void> importSource() async {
    if (state is! StudioEmpty && state is! StudioSourceMissing) return;
    final picked = (await _picker.pick())
        .when<PickedTrackFile?>(success: (f) => f, failure: (_) => null);
    if (picked == null || !mounted) return;
    state = const StudioReading();
    final result = await _importer.import(songId, picked);
    if (!mounted) return;
    _onDraftChanged();
    final source =
        result.when<StudioSource?>(success: (s) => s, failure: (_) => null);
    if (source == null) {
      final code = result.when(success: (_) => '', failure: (f) => f.code);
      state = StudioEmpty(code == 'studio.too_large'
          ? StudioToast.tooLarge
          : StudioToast.unreadable);
      return;
    }
    state = await _editing(StudioDraft(source: source)) ??
        const StudioSourceMissing();
  }

  /// Where a tap on the waveform puts the playhead.
  void setPlayhead(int ms) {
    final s = state;
    if (s is StudioEditing) state = s.copyWith(playheadMs: ms);
  }

  /// "Adicionar trecho" (STU-10, STU-22).
  void addSegment() {
    final s = state;
    if (s is! StudioEditing || !s.canAdd) return;
    final order = s.segments.fold(-1, (m, x) => x.order > m ? x.order : m) + 1;
    final segment = SegmentRules.newAt(
        s.playheadMs, s.source.durationMs, _newId(),
        order: order);
    _change(s.copyWith(segments: [...s.segments, segment]));
  }

  /// A handle drag (STU-11); an impossible position is ignored.
  void move(String id, SegmentEdge edge, int ms) {
    final s = state;
    if (s is! StudioEditing) return;
    _moveTo(s, id, edge, ms);
  }

  /// A typed `mm:ss.s` (STU-12, STU-17).
  void type(String id, SegmentEdge edge, String text) {
    final s = state;
    if (s is! StudioEditing) return;
    final ms = TimeCode.parse(text)
        .when<int?>(success: (v) => v, failure: (_) => null);
    if (ms == null || !_moveTo(s, id, edge, ms)) {
      _refused[(id, edge)] = text;
      state = s.copyWith(invalid: {...s.invalid, (id, edge)});
    }
  }

  bool _moveTo(StudioEditing s, String id, SegmentEdge edge, int ms) {
    final segment = s.segments.where((x) => x.id == id).firstOrNull;
    if (segment == null) return false;
    final moved = (edge == SegmentEdge.start
            ? SegmentRules.moveStart(segment, ms, s.source.durationMs)
            : SegmentRules.moveEnd(segment, ms, s.source.durationMs))
        .when<StudioSegment?>(success: (m) => m, failure: (_) => null);
    if (moved == null) return false;
    _change(s.copyWith(
      segments: [for (final x in s.segments) x.id == id ? moved : x],
      invalid: {...s.invalid}..remove((id, edge)),
    ));
    if (s.playingId == id) {
      unawaited(_preview?.updateClip(id, moved.startMs, moved.endMs));
    }
    _refused.remove((id, edge));
    final other =
        edge == SegmentEdge.start ? SegmentEdge.end : SegmentEdge.start;
    final pending = _refused.remove((id, other));
    if (pending != null) type(id, other, pending);
    return true;
  }

  /// The destination sheet (STU-14).
  void setTarget(String id, SegmentTarget target) {
    final s = state;
    if (s is! StudioEditing) return;
    _change(s.copyWith(segments: [
      for (final x in s.segments)
        x.id == id
            ? StudioSegment(
                id: x.id,
                startMs: x.startMs,
                endMs: x.endMs,
                target: target,
                status: x.status,
                order: x.order,
              )
            : x,
    ]));
  }

  /// "Remover" (STU-20).
  void remove(String id) {
    final s = state;
    if (s is! StudioEditing) return;
    if (s.playingId == id) unawaited(_preview?.stop());
    _refused.removeWhere((f, _) => f.$1 == id);
    _change(s.copyWith(
      segments: s.segments.where((x) => x.id != id).toList(),
      invalid: {...s.invalid}..removeWhere((f) => f.$1 == id),
    ));
  }

  void _change(StudioEditing next) {
    state = next;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, () => unawaited(_save(next.segments)));
  }

  Future<void> _save(List<StudioSegment> segments) async {
    await _drafts.saveSegments(songId, segments);
  }

  /// Writes a pending change now.
  Future<void> flush() async {
    final timer = _saveTimer;
    final s = state;
    if (timer == null || !timer.isActive) return;
    timer.cancel();
    if (s is StudioEditing) await _save(s.segments);
  }

  /// "Ouvir" (STU-23, STU-26).
  Future<void> preview(String id) async {
    final s = state;
    if (s is! StudioEditing) return;
    final segment = s.segments.where((x) => x.id == id).firstOrNull;
    if (segment == null) return;
    final player = _preview ??= _createPreview();
    _previewSub ??= player.playingIds.listen((playing) {
      final now = state;
      if (now is StudioEditing) state = now.copyWith(playingId: playing);
    });
    await player.play(id, s.sourcePath, segment.startMs, segment.endMs);
  }

  /// "Parar" (STU-26).
  Future<void> stopPreview() async => _preview?.stop();

  /// The current song's plan, for the replace sheet (STU-29, STU-61).
  Future<ExtractionPlan?> plan() async {
    final s = state;
    if (s is! StudioEditing) return null;
    final song = await _currentSong();
    return song == null ? null : ExtractionPlan.build(song, s.segments);
  }

  Future<Song?> _currentSong() async => (await _songs.getById(songId))
      .when<Song?>(success: (s) => s, failure: (_) => null);

  /// "Extrair faixas", after the sheets (STU-31..38). Runs once at a time.
  Future<void> extract() async {
    final s = state;
    if (_extracting || s is! StudioEditing || !s.canExtract) return;
    _extracting = true;
    try {
      await flush();
      await _preview?.stop();
      final song = await _currentSong();
      if (song == null || !mounted) return;
      final editing = state is StudioEditing ? state as StudioEditing : s;
      state = StudioExtracting(editing);
      final draft = StudioDraft(source: s.source, segments: editing.segments);
      await for (final event in _extractor.run(song, draft)) {
        if (!mounted) return;
        await _onEvent(editing, event);
      }
    } finally {
      _extracting = false;
    }
  }

  Future<void> _onEvent(StudioEditing editing, ExtractionEvent event) async {
    switch (event) {
      case ExtractionProgress(:final segmentId, :final percent):
        state = StudioExtracting(editing, segmentId, percent);
      case ExtractionRefused():
        state = editing.copyWith(toast: StudioToast.noSpace);
      case ExtractionCancelled():
        state = editing;
      case ExtractionFinished(:final song, :final created, :final failed):
        if (song != null) _onPublished();
        final segments = (await _drafts.load(songId)).when(
            success: (d) => d?.segments ?? editing.segments,
            failure: (_) => editing.segments);
        if (!mounted) return;
        state = StudioResult(
          editing: editing.copyWith(segments: segments),
          created: created,
          failed: failed,
        );
    }
  }

  /// "Cancelar extração" (STU-36).
  void cancelExtraction() {
    if (state is StudioExtracting) _extractor.cancel();
  }

  /// "Guardar para recortar depois" (STU-45).
  Future<void> keepSource() async {
    final s = state;
    if (s is StudioResult) {
      state = StudioResult(
          editing: s.editing,
          created: s.created,
          failed: s.failed,
          sourceKept: true);
    }
  }

  /// "Apagar arquivo-fonte" (STU-44): the draft goes, the tracks stay.
  Future<void> deleteSource() async {
    final s = state;
    if (s is! StudioResult) return;
    await _drafts.discard(songId);
    _onDraftChanged();
    if (!mounted) return;
    state = StudioResult(
        editing: s.editing,
        created: s.created,
        failed: s.failed,
        sourceKept: false);
  }

  /// "Tentar de novo" (STU-46).
  void retry() {
    final s = state;
    if (s is StudioResult) state = s.editing;
  }

  /// "Descartar rascunho" (STU-50, STU-53).
  Future<void> discard() async {
    _saveTimer?.cancel();
    await _preview?.stop();
    await _drafts.discard(songId);
    _onDraftChanged();
    if (mounted) state = const StudioEmpty();
  }

  @override
  void dispose() {
    final s = state;
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      if (s is StudioEditing) unawaited(_save(s.segments));
    }
    if (_extracting) _extractor.cancel();
    unawaited(_previewSub?.cancel());
    unawaited(_preview?.dispose());
    super.dispose();
  }
}
