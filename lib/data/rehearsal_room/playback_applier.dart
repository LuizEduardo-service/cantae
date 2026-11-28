import 'dart:async';

import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/rehearsal_room/playback_alignment.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';

/// Makes this device's engine match a [RoomPlaybackState] (AD-016). Keeps
/// no room state beyond the newest revision applied; the same applier runs
/// on the master (offset 0) and on each singer.
class PlaybackApplier {
  PlaybackApplier({
    required AudioPlaybackEngine engine,
    required int Function() nowMs,
  })  : _engine = engine,
        _nowMs = nowMs {
    _positionSubscription = engine.positionMs.listen(_onPosition);
  }

  final AudioPlaybackEngine _engine;
  final int Function() _nowMs;
  late final StreamSubscription<int> _positionSubscription;
  final _finished = StreamController<Unit>.broadcast();

  int _lastRevision = -1;
  RoomPlaybackState? _waitingForSong;
  bool _playing = false;
  bool _finishedSent = false;
  Future<void> _queue = Future.value();

  /// The engine's timeline position.
  Stream<int> get position => _engine.positionMs;

  /// Fires once each time the room's song reaches its end on this device.
  Stream<Unit> get finished => _finished.stream;

  /// Applies [state] unless a state with the same or a newer revision was
  /// already applied. Before the song is loaded the state waits for
  /// [songLoaded].
  Future<void> apply(RoomPlaybackState state) =>
      _queue = _queue.then((_) => _apply(state));

  // SPEC_DEVIATION: design lists only apply/position/finished.
  // Reason: with no song loaded the duration is unknown and the plan would be
  // Finished (reviews, carried to T17); the owner calls this after loadSong.
  /// The engine finished loading the song: applies the state that waited.
  Future<void> songLoaded() => _queue = _queue.then((_) async {
        final waiting = _waitingForSong;
        _waitingForSong = null;
        if (waiting != null) await _apply(waiting);
      });

  /// Back in the room after a drop: the next state applies even with the
  /// revision already applied, so a playing room realigns (REH-49).
  Future<void> realign() => _queue = _queue.then((_) => _lastRevision = -1);

  Future<void> _apply(RoomPlaybackState state) async {
    if (state.stateRevision <= _lastRevision) return;
    final durationMs = _engine.durationMs ?? 0;
    if (durationMs <= 0) {
      _waitingForSong = state;
      return;
    }
    _lastRevision = state.stateRevision;
    final action = PlaybackAlignment.plan(
      state,
      nowMs: _nowMs(),
      durationMs: durationMs,
    );
    switch (action) {
      case PlayFrom(:final positionMs, :final atEpochMs):
        if (_playing) await _engine.pause();
        await _engine.seekAllTo(positionMs);
        await _engine.playAt(DateTime.fromMillisecondsSinceEpoch(atEpochMs));
        _playing = true;
        _finishedSent = false;
      case HoldAt(:final positionMs):
        await _engine.pause();
        await _engine.seekAllTo(positionMs);
        _playing = false;
      case Finished():
        if (_playing) await _engine.pause();
        _playing = false;
        _sendFinished();
    }
  }

  void _onPosition(int positionMs) {
    final durationMs = _engine.durationMs ?? 0;
    if (!_playing || durationMs <= 0 || positionMs < durationMs) return;
    _playing = false;
    _sendFinished();
  }

  void _sendFinished() {
    if (_finishedSent || _finished.isClosed) return;
    _finishedSent = true;
    _finished.add(const Unit());
  }

  void dispose() {
    unawaited(_positionSubscription.cancel());
    unawaited(_finished.close());
  }
}
