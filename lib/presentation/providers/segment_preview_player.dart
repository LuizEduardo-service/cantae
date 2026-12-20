import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Plays one segment of the Studio source with a clipped `just_audio`
/// player (STU-23..27). One segment at a time.
class SegmentPreviewPlayer {
  SegmentPreviewPlayer([AudioPlayer? player])
      : _player = player ?? AudioPlayer() {
    _completion = _player.processingStateStream
        .where((s) => s == ProcessingState.completed)
        .listen((_) => _rewind());
  }

  final AudioPlayer _player;
  late final StreamSubscription<ProcessingState> _completion;
  final _playing = StreamController<String?>.broadcast();
  String? _playingId;
  String? _source;
  int _startMs = 0;
  bool _disposed = false;

  /// The segment being heard, or null.
  String? get playingId => _playingId;

  /// Every change of [playingId], including null when the preview stops.
  Stream<String?> get playingIds => _playing.stream;

  /// The playhead in source milliseconds.
  Stream<int> get positionMs =>
      _player.positionStream.map((d) => _startMs + d.inMilliseconds);

  /// Plays `[startMs, endMs)` of [source]; another segment stops first
  /// (STU-26).
  Future<void> play(
    String segmentId,
    String source,
    int startMs,
    int endMs,
  ) async {
    if (_disposed) return;
    if (_playingId != null) await stop();
    if (_source != source) {
      await _player.setFilePath(source, preload: false);
      _source = source;
    }
    await _clip(startMs, endMs);
    _set(segmentId);
    unawaited(_player.play());
  }

  /// New limits of the segment being heard (STU-25); others are ignored.
  Future<void> updateClip(String segmentId, int startMs, int endMs) async {
    if (_disposed || segmentId != _playingId) return;
    await _clip(startMs, endMs);
  }

  Future<void> stop() async {
    _set(null);
    if (!_disposed) await _player.pause();
  }

  /// Leaving the Studio (STU-27).
  Future<void> dispose() async {
    if (_disposed) return;
    _set(null);
    _disposed = true;
    await _completion.cancel();
    await _playing.close();
    await _player.dispose();
  }

  Future<void> _clip(int startMs, int endMs) async {
    _startMs = startMs;
    await _player.setClip(
      start: Duration(milliseconds: startMs),
      end: Duration(milliseconds: endMs),
    );
  }

  /// At the clip end: stop, back at the segment start (STU-24).
  Future<void> _rewind() async {
    if (_disposed) return;
    _set(null);
    await _player.pause();
    await _player.seek(Duration.zero);
  }

  void _set(String? id) {
    if (_playingId == id) return;
    _playingId = id;
    if (!_playing.isClosed) _playing.add(id);
  }
}
