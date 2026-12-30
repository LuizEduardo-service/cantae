/// The single audio output [MultiTrackAudioEngine] plays every track
/// through. One player per track let Android start two tracks one hardware
/// packet (21 ms) apart; voices mixed here share the same output (AD-027).
///
/// A *source* is a loaded file. A *voice* is one playing instance of it and
/// dies when it reaches the end of the file.
abstract class AudioMixer {
  Future<void> open();

  /// Asks the OS for audio focus. False: another app keeps it.
  Future<bool> activate();

  /// Loads [path]. Throws when the file is missing or unreadable.
  Future<({int source, Duration length})> load(String path);

  Future<void> unload(int source);

  /// A paused voice at [position].
  int cue(int source, {required double volume, required Duration position});

  /// A voice at [position] that starts by itself, on the exact sample, when
  /// [now] reaches [at]. Pausing it before that also holds the wait.
  int schedule(
    int source, {
    required double volume,
    required Duration position,
    required Duration at,
  });

  void move(int voice, Duration position);

  void setVolume(int voice, double volume);

  /// Pauses or resumes all [voices] in the same mixing step, so none gets
  /// ahead of another. Voices that already ended are skipped.
  void setPaused(List<int> voices, bool paused);

  void stop(int voice);

  bool isAlive(int voice);

  /// Zero until a scheduled voice starts.
  Duration positionOf(int voice);

  /// The mixer's own clock; it only runs while something plays or waits.
  Duration get now;

  void close();
}
