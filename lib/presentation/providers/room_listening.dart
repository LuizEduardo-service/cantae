import 'dart:async';

import '../../domain/audio/audio_playback_engine.dart';
import '../../domain/audio/click_track_builder.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/song_track.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../../l10n/l10n.dart';
import '../widgets/naipe_labels.dart';

/// What this device hears of the room's song.
class RoomListeningState {
  /// The naipe chosen for the current song, if any (REH-30).
  final NaipeKey? naipe;

  /// Share of the person's own voice, 0..1 (REH-32).
  final double mix;

  /// "Silenciar": every track at 0 on this device only (REH-36).
  final bool silenced;

  /// The room metronome is on (set by the master, CTL-16).
  final bool metronomeOn;

  /// The click's volume on this device only, 0..1, 100 % in a new room
  /// (CTL-18).
  final double clickVolume;

  /// The click's M on this device only (CTL-18).
  final bool clickMuted;

  const RoomListeningState({
    this.naipe,
    this.mix = 0.5,
    this.silenced = false,
    this.metronomeOn = false,
    this.clickVolume = 1.0,
    this.clickMuted = false,
  });

  /// What the click plays at here: 0 while the room metronome is off, the
  /// click is muted or the device is silenced (CTL-18, CTL-20).
  double get clickOutput =>
      metronomeOn && !clickMuted && !silenced ? clickVolume : 0;

  RoomListeningState _with({
    NaipeKey? Function()? naipe,
    double? mix,
    bool? silenced,
    bool? metronomeOn,
    double? clickVolume,
    bool? clickMuted,
  }) =>
      RoomListeningState(
        naipe: naipe == null ? this.naipe : naipe(),
        mix: mix ?? this.mix,
        silenced: silenced ?? this.silenced,
        metronomeOn: metronomeOn ?? this.metronomeOn,
        clickVolume: clickVolume ?? this.clickVolume,
        clickMuted: clickMuted ?? this.clickMuted,
      );
}

/// Naipe, mix and silence on this device, applied to the engine with
/// [RoomMixPlan.volumes] without stopping the playback (REH-30..36). Used by
/// the master and the singer rooms (the master sings too, D4). Also the
/// room click's volume here (CTL-18/20); one instance per room.
class RoomListening {
  RoomListening({required AudioPlaybackEngine engine, AppLocalizations? l10n})
      : _engine = engine,
        _l10n = l10n ?? l10nPtBr;

  final AudioPlaybackEngine _engine;
  final AppLocalizations _l10n;
  final _toasts = StreamController<String>.broadcast();

  RoomListeningState _state = const RoomListeningState();
  Song? _song;
  (String, int)? _songKey;

  RoomListeningState get state => _state;

  /// One-shot messages for a toast ("Naipe: Tenor", "Áudio silenciado").
  Stream<String> get toasts => _toasts.stream;

  /// The song now loaded on the engine (`null` while none is). Another
  /// song, or the same one picked again ([revision]), clears the naipe and
  /// brings the mix back to 0,5 (REH-33); silence and the click stay as
  /// they are.
  Future<void> useSong(Song? song, {int revision = 0}) async {
    final key = song == null ? null : (song.id, revision);
    if (key != _songKey) {
      _songKey = key;
      _state = _state._with(naipe: () => null, mix: 0.5);
    }
    _song = song;
    await _apply();
  }

  /// Ignored when the song has no track for [key] (REH-29).
  Future<void> chooseNaipe(NaipeKey key) async {
    final song = _song;
    if (song == null || !RoomMixPlan.options(song).contains(key)) return;
    _state = _state._with(naipe: () => key);
    _toast(_l10n.roomNaipeToast(
      key.customName ?? naipeDisplayName(_l10n, key.naipe),
    ));
    await _apply();
  }

  Future<void> setMix(double mix) async {
    _state = _state._with(mix: mix.clamp(0.0, 1.0));
    await _apply();
  }

  Future<void> toggleSilence() => setSilenced(!_state.silenced);

  Future<void> setSilenced(bool silenced) async {
    if (silenced == _state.silenced) return;
    _state = _state._with(silenced: silenced);
    _toast(silenced ? _l10n.roomAudioSilenced : _l10n.roomAudioBack);
    await _apply();
  }

  /// The room metronome as the master set it (CTL-16).
  Future<void> setRoomMetronome(bool on) async {
    if (on == _state.metronomeOn) return;
    _state = _state._with(metronomeOn: on);
    await _applyClick();
  }

  /// The click's volume here only (CTL-18).
  Future<void> setClickVolume(double volume) async {
    _state = _state._with(clickVolume: volume.clamp(0.0, 1.0));
    await _applyClick();
  }

  /// The click's M here only (CTL-18).
  Future<void> setClickMuted(bool muted) async {
    _state = _state._with(clickMuted: muted);
    await _applyClick();
  }

  Future<void> _apply() async {
    final song = _song;
    if (song == null) return;
    final volumes = RoomMixPlan.volumes(
      <SongTrack>[...song.tracks, if (song.playbackTrack case final p?) p],
      chosen: _state.naipe,
      mix: _state.mix,
      silenced: _state.silenced,
    );
    for (final MapEntry(key: trackId, value: volume) in volumes.entries) {
      await _engine.setTrackVolume(trackId, volume);
    }
    await _applyClick();
  }

  /// The click is loaded only for a song with a tempo (AD-019).
  Future<void> _applyClick() async {
    if (_song?.metronomeConfig == null) return;
    await _engine.setTrackVolume(metronomeTrackId, _state.clickOutput);
  }

  void _toast(String message) {
    if (!_toasts.isClosed) _toasts.add(message);
  }

  void dispose() => unawaited(_toasts.close());
}
