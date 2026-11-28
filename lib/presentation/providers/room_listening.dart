import 'dart:async';

import '../../domain/audio/audio_playback_engine.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/song_track.dart';
import '../../domain/rehearsal_room/room_mix_plan.dart';
import '../widgets/naipe_labels.dart';

/// What this device hears of the room's song.
class RoomListeningState {
  /// The naipe chosen for the current song, if any (REH-30).
  final NaipeKey? naipe;

  /// Share of the person's own voice, 0..1 (REH-32).
  final double mix;

  /// "Silenciar": every track at 0 on this device only (REH-36).
  final bool silenced;

  const RoomListeningState({
    this.naipe,
    this.mix = 0.5,
    this.silenced = false,
  });
}

/// Naipe, mix and silence on this device, applied to the engine with
/// [RoomMixPlan.volumes] without stopping the playback (REH-30..36). Used by
/// the master and the singer rooms (the master sings too, D4).
class RoomListening {
  RoomListening({required AudioPlaybackEngine engine}) : _engine = engine;

  final AudioPlaybackEngine _engine;
  final _toasts = StreamController<String>.broadcast();

  RoomListeningState _state = const RoomListeningState();
  Song? _song;
  (String, int)? _songKey;

  RoomListeningState get state => _state;

  /// One-shot messages for a toast ("Naipe: Tenor", "Áudio silenciado").
  Stream<String> get toasts => _toasts.stream;

  /// The song now loaded on the engine (`null` while none is). Another
  /// song, or the same one picked again ([revision]), clears the naipe and
  /// brings the mix back to 0,5 (REH-33); silence stays as it is.
  Future<void> useSong(Song? song, {int revision = 0}) async {
    final key = song == null ? null : (song.id, revision);
    if (key != _songKey) {
      _songKey = key;
      _state = RoomListeningState(silenced: _state.silenced);
    }
    _song = song;
    await _apply();
  }

  /// Ignored when the song has no track for [key] (REH-29).
  Future<void> chooseNaipe(NaipeKey key) async {
    final song = _song;
    if (song == null || !RoomMixPlan.options(song).contains(key)) return;
    _state = RoomListeningState(
      naipe: key,
      mix: _state.mix,
      silenced: _state.silenced,
    );
    _toast('Naipe: ${key.customName ?? naipeDisplayName(key.naipe)}');
    await _apply();
  }

  Future<void> setMix(double mix) async {
    _state = RoomListeningState(
      naipe: _state.naipe,
      mix: mix.clamp(0.0, 1.0),
      silenced: _state.silenced,
    );
    await _apply();
  }

  Future<void> toggleSilence() => setSilenced(!_state.silenced);

  Future<void> setSilenced(bool silenced) async {
    if (silenced == _state.silenced) return;
    _state = RoomListeningState(
      naipe: _state.naipe,
      mix: _state.mix,
      silenced: silenced,
    );
    _toast(silenced ? 'Áudio silenciado' : 'Áudio de volta');
    await _apply();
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
  }

  void _toast(String message) {
    if (!_toasts.isClosed) _toasts.add(message);
  }

  void dispose() => unawaited(_toasts.close());
}
