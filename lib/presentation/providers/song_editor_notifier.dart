import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../data/library/song_tracks_saver.dart';
import '../../data/library/track_file_inspector.dart';
import '../../domain/core/failures.dart';
import '../../domain/core/result.dart';
import '../../domain/entities/custom_naipe.dart';
import '../../domain/entities/naipe.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/song_origin.dart';
import '../../domain/entities/song_track.dart';
import '../../domain/library/song_rules.dart';
import 'library_providers.dart';
import 'song_detail_providers.dart';
import 'track_upload_providers.dart';

enum SongEditorStatus { loading, notFound, error, readOnly, ready }

/// Where a track goes: a standard naipe, the Playback, or a custom naipe.
class TrackSlot {
  const TrackSlot.standard(this.naipe, {this.division})
      : isPlayback = false,
        customNaipe = null;
  const TrackSlot.playback()
      : naipe = Naipe.custom,
        isPlayback = true,
        customNaipe = null,
        division = null;
  const TrackSlot.custom(CustomNaipe this.customNaipe)
      : naipe = Naipe.custom,
        isPlayback = false,
        division = null;

  final Naipe naipe;
  final bool isPlayback;
  final CustomNaipe? customNaipe;

  /// 1 or 2 for a division of a standard naipe (DIV-02).
  final int? division;

  bool get isStandard => !isPlayback && customNaipe == null;

  @override
  bool operator ==(Object other) =>
      other is TrackSlot &&
      other.naipe == naipe &&
      other.isPlayback == isPlayback &&
      other.customNaipe == customNaipe &&
      other.division == division;

  @override
  int get hashCode => Object.hash(naipe, isPlayback, customNaipe, division);
}

/// One row of the editor. [current] is what saving would keep.
class TrackSlotState {
  const TrackSlotState({
    required this.slot,
    this.saved,
    this.chosen,
    this.removed = false,
    this.checking = false,
    this.error,
  });

  final TrackSlot slot;

  /// The track stored for this slot when the screen opened.
  final SongTrack? saved;

  /// A newly picked file that passed the check.
  final InspectedTrackFile? chosen;

  /// The saved track was removed (confirmed) and not replaced.
  final bool removed;
  final bool checking;

  /// Why the last picked file was refused.
  final String? error;

  /// A new file, the kept saved track, or null.
  Object? get current => chosen ?? (removed ? null : saved);

  bool get changed => chosen != null || removed;

  /// The same row under another [slot] (dividing or joining moves it).
  TrackSlotState movedTo(TrackSlot slot) => TrackSlotState(
        slot: slot,
        saved: saved,
        chosen: chosen,
        removed: removed,
        checking: checking,
        error: error,
      );

  TrackSlotState copyWith({
    InspectedTrackFile? chosen,
    bool clearChosen = false,
    bool? removed,
    bool? checking,
    String? error,
    bool clearError = false,
  }) =>
      TrackSlotState(
        slot: slot,
        saved: saved,
        chosen: clearChosen ? null : (chosen ?? this.chosen),
        removed: removed ?? this.removed,
        checking: checking ?? this.checking,
        error: clearError ? null : (error ?? this.error),
      );
}

class SongEditorState {
  const SongEditorState({
    required this.status,
    required this.isNew,
    this.songName = '',
    this.name = '',
    this.author = '',
    this.nameError,
    this.authorError,
    this.slots = const [],
    this.deviceCustomNaipes = const [],
    this.customNaipesLoaded = false,
    this.pickerError,
    this.saving = false,
    this.saveError,
    this.isDirty = false,
  });

  final SongEditorStatus status;
  final bool isNew;

  /// The stored name (for the back pill), unaffected by edits.
  final String songName;
  final String name;
  final String author;
  final String? nameError;
  final String? authorError;
  final List<TrackSlotState> slots;
  final List<CustomNaipe> deviceCustomNaipes;
  final bool customNaipesLoaded;
  final String? pickerError;
  final bool saving;
  final String? saveError;
  final bool isDirty;

  List<TrackSlotState> get customSlots =>
      slots.where((s) => s.slot.customNaipe != null).toList();

  bool get canAddCustomNaipe => customSlots.length < maxCustomNaipesPerSong;

  /// Standard naipes with no row yet, whole or divided, in display order
  /// (NAI-09, DIV-05).
  List<Naipe> get addableStandardNaipes {
    final used = {
      for (final s in slots)
        if (s.slot.isStandard) s.slot.naipe,
    };
    return standardNaipes.where((n) => !used.contains(n)).toList();
  }

  /// Whether [naipe]'s divisions may join: division 2 has no file (DIV-04).
  bool canJoin(Naipe naipe) {
    final two = slots
        .where((s) => s.slot == TrackSlot.standard(naipe, division: 2))
        .firstOrNull;
    return two != null && two.current == null;
  }

  /// Device custom naipes this song does not use yet.
  List<CustomNaipe> get addableCustomNaipes {
    final used = {for (final s in customSlots) s.slot.customNaipe!};
    return deviceCustomNaipes.where((n) => !used.contains(n)).toList();
  }

  bool get canSave =>
      status == SongEditorStatus.ready &&
      !saving &&
      validateSongFields(name: name, author: author).isSuccess &&
      !slots.any((s) => s.checking);

  SongEditorState copyWith({
    SongEditorStatus? status,
    String? songName,
    String? name,
    String? author,
    String? nameError,
    bool clearNameError = false,
    String? authorError,
    bool clearAuthorError = false,
    List<TrackSlotState>? slots,
    List<CustomNaipe>? deviceCustomNaipes,
    bool? customNaipesLoaded,
    String? pickerError,
    bool clearPickerError = false,
    bool? saving,
    String? saveError,
    bool clearSaveError = false,
    bool? isDirty,
  }) =>
      SongEditorState(
        status: status ?? this.status,
        isNew: isNew,
        songName: songName ?? this.songName,
        name: name ?? this.name,
        author: author ?? this.author,
        nameError: clearNameError ? null : (nameError ?? this.nameError),
        authorError:
            clearAuthorError ? null : (authorError ?? this.authorError),
        slots: slots ?? this.slots,
        deviceCustomNaipes: deviceCustomNaipes ?? this.deviceCustomNaipes,
        customNaipesLoaded: customNaipesLoaded ?? this.customNaipesLoaded,
        pickerError:
            clearPickerError ? null : (pickerError ?? this.pickerError),
        saving: saving ?? this.saving,
        saveError: clearSaveError ? null : (saveError ?? this.saveError),
        isDirty: isDirty ?? this.isDirty,
      );
}

/// pt-BR text for each failure code (the domain never knows the language).
String _messageFor(AppLocalizations t, String code) => switch (code) {
      'song_name_empty' => t.songNameEmpty,
      'song_name_too_long' => t.useUpTo80,
      'song_author_too_long' => t.useUpTo80,
      'track_file_unsupported' => t.trackFileUnsupported,
      'track_file_too_large' => t.trackFileTooLarge,
      'picker_failed' => t.pickerFailed,
      'naipe_name_empty' => t.naipeNameEmpty,
      'naipe_name_too_long' => t.useUpTo24,
      'naipe_name_reserved' => t.naipeNameReserved,
      'naipe_name_duplicate' => t.naipeNameDuplicate,
      _ => t.fileReadFailed,
    };

/// The editor for a new song (`null`) or an existing one (its id).
final songEditorProvider = StateNotifierProvider.autoDispose
    .family<SongEditorNotifier, SongEditorState, String?>(
  (ref, songId) => SongEditorNotifier(ref, songId),
);

class SongEditorNotifier extends StateNotifier<SongEditorState> {
  SongEditorNotifier(this._ref, this._songId)
      : super(SongEditorState(
          status: _songId == null
              ? SongEditorStatus.ready
              : SongEditorStatus.loading,
          isNew: _songId == null,
          slots: _songId == null ? _emptySlots() : const [],
        )) {
    final songId = _songId;
    if (songId != null) {
      _ref.listen<AsyncValue<Result<Song, Failure>>>(
        songByIdProvider(songId),
        (_, next) => _onSong(next),
        fireImmediately: true,
      );
    }
    _loadCustomNaipes();
  }

  final Ref _ref;

  String _message(String code) => _messageFor(_ref.read(l10nProvider), code);
  final String? _songId;
  Song? _base;

  /// Saved tracks the editor has no row for (e.g. a custom track without a
  /// name); always kept as they are.
  List<SongTrack> _untouched = const [];
  final Map<TrackSlot, int> _pickTokens = {};

  static List<TrackSlotState> _emptySlots() =>
      [const TrackSlotState(slot: TrackSlot.playback())];

  Future<void> _loadCustomNaipes() async {
    final result = await _ref.read(customNaipeRepositoryProvider).getAll();
    if (!mounted) return;
    state = state.copyWith(
      deviceCustomNaipes: result.when(success: (l) => l, failure: (_) => []),
      customNaipesLoaded: true,
    );
  }

  void _onSong(AsyncValue<Result<Song, Failure>> async) {
    async.when(
      loading: () => state = state.copyWith(status: SongEditorStatus.loading),
      error: (_, __) => state = state.copyWith(status: SongEditorStatus.error),
      data: (result) => result.when(
        success: _onSongLoaded,
        failure: (f) => state = state.copyWith(
          status: f is NotFoundFailure
              ? SongEditorStatus.notFound
              : SongEditorStatus.error,
        ),
      ),
    );
  }

  void _onSongLoaded(Song song) {
    _base = song;
    final slots = <TrackSlotState>[];
    final untouched = <SongTrack>[];
    for (final naipe in standardNaipes) {
      final mine = song.tracks.where((t) => t.naipe == naipe).toList();
      // A divided naipe always shows both rows (DIV-07).
      final divided = mine.any((t) => t.division != null);
      for (final division in divided ? const [1, 2] : const [null]) {
        final saved = mine.where((t) => t.division == division).firstOrNull;
        if (saved != null || divided) {
          slots.add(TrackSlotState(
            slot: TrackSlot.standard(naipe, division: division),
            saved: saved,
          ));
        }
      }
    }
    slots.add(TrackSlotState(
      slot: const TrackSlot.playback(),
      saved: song.playbackTrack,
    ));
    for (final track in song.tracks.where((t) => t.naipe == Naipe.custom)) {
      final custom = track.customNaipe;
      if (custom == null) {
        untouched.add(track);
      } else {
        slots.add(TrackSlotState(slot: TrackSlot.custom(custom), saved: track));
      }
    }
    _untouched = untouched;
    state = state.copyWith(
      status: song.origin == SongOrigin.received
          ? SongEditorStatus.readOnly
          : SongEditorStatus.ready,
      songName: song.name,
      name: song.name,
      author: song.author,
      slots: slots,
      isDirty: false,
    );
  }

  void retry() {
    final songId = _songId;
    if (songId != null) _ref.invalidate(songByIdProvider(songId));
  }

  void _updateSlot(TrackSlot slot, TrackSlotState Function(TrackSlotState) f,
      {bool dirty = false}) {
    state = state.copyWith(
      slots: [for (final s in state.slots) s.slot == slot ? f(s) : s],
      isDirty: dirty ? true : null,
    );
  }

  /// Opens the picker for [slot] and checks the chosen file (UPL-03, 07-09,
  /// 11). A newer pick for the same slot wins over a slower older one.
  /// A standard naipe without a row gets one while its file is picked, and
  /// loses it again when no file comes (NAI-10, NAI-11).
  Future<void> pickFor(TrackSlot slot) async {
    state = state.copyWith(clearPickerError: true);
    _addStandardRow(slot);
    final picked = await _ref.read(trackFilePickerProvider).pick();
    if (!mounted) return;
    final failure = picked.when(success: (_) => null, failure: (f) => f);
    if (failure != null) {
      state = state.copyWith(pickerError: _message(failure.code));
      _dropEmptyStandardRow(slot);
      return;
    }
    final file = picked.when(success: (f) => f, failure: (_) => null);
    if (file == null) {
      _dropEmptyStandardRow(slot);
      return;
    }

    final token = (_pickTokens[slot] ?? 0) + 1;
    _pickTokens[slot] = token;
    _updateSlot(slot, (s) => s.copyWith(checking: true, clearError: true));

    final inspected = await _ref.read(trackFileInspectorProvider).inspect(file);
    if (!mounted || _pickTokens[slot] != token) return;
    inspected.when(
      success: (f) => _updateSlot(
        slot,
        (s) => s.copyWith(chosen: f, removed: false, checking: false),
        dirty: true,
      ),
      failure: (f) => _updateSlot(
        slot,
        (s) => s.copyWith(checking: false, error: _message(f.code)),
      ),
    );
  }

  /// A whole standard naipe, the only row that comes and goes by itself.
  bool _isWholeStandard(TrackSlot slot) =>
      slot.isStandard && slot.division == null;

  void _addStandardRow(TrackSlot slot) {
    if (!_isWholeStandard(slot) || state.slots.any((s) => s.slot == slot)) {
      return;
    }
    final rank = standardNaipes.indexOf(slot.naipe);
    final at = state.slots.indexWhere((s) =>
        !s.slot.isStandard || standardNaipes.indexOf(s.slot.naipe) > rank);
    final slots = [...state.slots]
      ..insert(at < 0 ? state.slots.length : at, TrackSlotState(slot: slot));
    state = state.copyWith(slots: slots);
  }

  void _dropEmptyStandardRow(TrackSlot slot) {
    final row = state.slots.where((s) => s.slot == slot).firstOrNull;
    if (row == null || !_isWholeStandard(slot) || row.current != null) return;
    state = state.copyWith(
        slots: state.slots.where((s) => s.slot != slot).toList());
  }

  /// Leaves [slot] without a track (a saved one is removed on save). A
  /// whole standard naipe's row goes away (NAI-11); a division row stays.
  void removeTrack(TrackSlot slot) {
    if (_isWholeStandard(slot)) {
      removeCustomSlot(slot);
      return;
    }
    _removeFile(slot);
  }

  /// Turns the whole [slot] row into "<Naipe> 1" and "<Naipe> 2" in its
  /// place; its file goes to division 1 (DIV-02, DIV-03).
  void divide(TrackSlot slot) {
    if (!_isWholeStandard(slot)) return;
    state = state.copyWith(
      slots: [
        for (final s in state.slots)
          if (s.slot == slot) ...[
            s.movedTo(TrackSlot.standard(slot.naipe, division: 1)),
            TrackSlotState(slot: TrackSlot.standard(slot.naipe, division: 2)),
          ] else
            s,
      ],
      isDirty: true,
    );
  }

  /// Turns [naipe]'s two division rows back into one whole row with
  /// division 1's file, when division 2 has none (DIV-04).
  void join(Naipe naipe) {
    if (!state.canJoin(naipe)) return;
    final one = TrackSlot.standard(naipe, division: 1);
    final two = TrackSlot.standard(naipe, division: 2);
    state = state.copyWith(
      slots: [
        for (final s in state.slots)
          if (s.slot == one)
            s.movedTo(TrackSlot.standard(naipe))
          else if (s.slot != two)
            s,
      ],
      isDirty: true,
    );
  }

  void _removeFile(TrackSlot slot) => _updateSlot(
        slot,
        (s) => s.copyWith(
          clearChosen: true,
          removed: s.saved != null,
          clearError: true,
        ),
        dirty: true,
      );

  void addCustomNaipe(CustomNaipe naipe) {
    if (!state.canAddCustomNaipe ||
        state.customSlots.any((s) => s.slot.customNaipe == naipe)) {
      return;
    }
    state = state.copyWith(
      slots: [...state.slots, TrackSlotState(slot: TrackSlot.custom(naipe))],
      isDirty: true,
    );
  }

  /// Creates a custom naipe for this song; returns why not, or null.
  String? createCustomNaipe(String raw) {
    if (!state.canAddCustomNaipe) {
      return _ref.read(l10nProvider).customNaipeLimit;
    }
    final known = {
      ...state.deviceCustomNaipes,
      for (final s in state.customSlots) s.slot.customNaipe!,
    };
    final result = validateCustomNaipeName(raw, existing: known);
    return result.when(
      success: (name) {
        addCustomNaipe(CustomNaipe(id: _ref.read(newIdProvider)(), name: name));
        return null;
      },
      failure: (f) => _message(f.code),
    );
  }

  /// Takes a naipe row out of this song; the device list keeps a custom
  /// naipe.
  void removeCustomSlot(TrackSlot slot) {
    state = state.copyWith(
      slots: state.slots.where((s) => s.slot != slot).toList(),
      isDirty: true,
    );
  }

  void setName(String value) {
    final code = validateSongFields(name: value, author: '')
        .when(success: (_) => null, failure: (f) => f.code);
    state = state.copyWith(
      name: value,
      nameError: code == null ? null : _message(code),
      clearNameError: code == null,
      isDirty: true,
    );
  }

  void setAuthor(String value) {
    final tooLong = value.trim().length > maxAuthorLength;
    state = state.copyWith(
      author: value,
      authorError: tooLong ? _message('song_author_too_long') : null,
      clearAuthorError: !tooLong,
      isDirty: true,
    );
  }

  /// Saves the song; returns its id, or null when it could not be saved.
  Future<String?> save() async {
    if (!state.canSave) return null;
    final fields = validateSongFields(name: state.name, author: state.author)
        .when(success: (f) => f, failure: (_) => null)!;
    state = state.copyWith(saving: true, clearSaveError: true);

    final songId = _songId ?? _ref.read(newIdProvider)();
    final request = SongSaveRequest(
      songId: songId,
      name: fields.name,
      author: fields.author,
      base: _base,
      tracks: [
        for (final s in state.slots)
          if (_choiceFor(s) case final choice?) choice,
        for (final t in _untouched) TrackChoice.kept(t),
      ],
    );
    final result = await _ref.read(songTracksSaverProvider).save(request);
    if (!mounted) return null;
    if (result.isFailure) {
      state = state.copyWith(
          saving: false, saveError: _ref.read(l10nProvider).songSaveFailed);
      return null;
    }
    _ref.invalidate(songsProvider);
    _ref.invalidate(songByIdProvider(songId));
    await _ref.read(trackFilePickerProvider).releaseTemporaryFiles();
    if (mounted) state = state.copyWith(saving: false, isDirty: false);
    return songId;
  }

  TrackChoice? _choiceFor(TrackSlotState s) {
    final chosen = s.chosen;
    if (chosen != null) {
      return TrackChoice.newFile(
        naipe: s.slot.naipe,
        isPlayback: s.slot.isPlayback,
        customNaipe: s.slot.customNaipe,
        division: s.slot.division,
        file: chosen,
      );
    }
    final saved = s.saved;
    // The row decides the division: dividing or joining moves a saved file.
    if (saved != null && !s.removed) {
      return TrackChoice.kept(saved.withDivision(s.slot.division));
    }
    return null;
  }
}
