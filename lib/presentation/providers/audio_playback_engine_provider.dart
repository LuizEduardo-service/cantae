import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/audio/audio_playback_engine.dart';
import '../../infrastructure/audio/multi_track_audio_engine.dart';

/// The app's one audio engine, shared by the Modo solo and the room. Lock
/// screen and notification controls reach it through `PlaybackRemote`.
final audioPlaybackEngineProvider = Provider<AudioPlaybackEngine>((ref) {
  final engine = MultiTrackAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});
