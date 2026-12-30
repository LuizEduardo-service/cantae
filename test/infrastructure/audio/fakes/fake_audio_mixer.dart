import 'dart:async';

import 'package:cantae/infrastructure/audio/audio_mixer.dart';
import 'package:path/path.dart' as p;

/// An [AudioMixer] with no sound and a clock the test moves with [advance],
/// so a test can ask what would be heard. Tracks are named after their file:
/// `/tmp/soprano.mp3` is `soprano`.
class FakeAudioMixer implements AudioMixer {
  Duration defaultLength = const Duration(minutes: 3);
  final Map<String, Duration> lengths = {};
  final Set<String> unreadable = {};
  bool focus = true;

  /// While set, [load] answers only when the test completes it.
  Completer<void>? loadGate;

  final List<String> loads = [];
  final List<String> unloads = [];

  /// The voices of each resume, and every voice moved.
  final List<List<int>> resumes = [];
  final List<int> moves = [];

  final Map<int, String> _names = {};
  final Map<int, _Voice> _voices = {};
  int _nextId = 1;
  Duration _now = Duration.zero;

  /// Lets [by] of audio play.
  void advance(Duration by) {
    _now += by;
    for (final voice in _voices.values.where((v) => !v.paused).toList()) {
      final waited = voice.wait < by ? voice.wait : by;
      voice.wait -= waited;
      voice.position += by - waited;
    }
    _voices.removeWhere((_, v) => v.position >= v.length);
  }

  _Voice _named(String name) => _voices.values.lastWhere((v) => v.name == name);

  Set<String> get sounding => {
        for (final v in _voices.values)
          if (!v.paused && v.wait == Duration.zero) v.name,
      };
  int heardMs(String name) => _named(name).position.inMilliseconds;
  double volumeOf(String name) => _named(name).volume;

  @override
  Future<void> open() async {}

  @override
  Future<bool> activate() async => focus;

  @override
  Future<({int source, Duration length})> load(String path) async {
    final name = p.basenameWithoutExtension(path);
    await loadGate?.future;
    if (unreadable.contains(name)) throw Exception('unreadable');
    loads.add(name);
    final id = _nextId++;
    _names[id] = name;
    return (source: id, length: lengths[name] ?? defaultLength);
  }

  @override
  Future<void> unload(int source) async => unloads.add(_names.remove(source)!);

  @override
  int cue(int source, {required double volume, required Duration position}) =>
      _add(source, volume, position, Duration.zero, paused: true);

  @override
  int schedule(
    int source, {
    required double volume,
    required Duration position,
    required Duration at,
  }) =>
      _add(source, volume, position, at - _now, paused: false);

  int _add(int source, double volume, Duration position, Duration wait,
      {required bool paused}) {
    final name = _names[source]!;
    final length = lengths[name] ?? defaultLength;
    _voices[_nextId] = _Voice(
      name: name,
      // A file with no known length never ends here.
      length: length == Duration.zero ? const Duration(days: 1) : length,
      volume: volume,
      position: position,
      wait: wait,
      paused: paused,
    );
    return _nextId++;
  }

  @override
  void move(int voice, Duration position) {
    moves.add(voice);
    _voices[voice]!.position = position;
  }

  @override
  void setVolume(int voice, double volume) => _voices[voice]?.volume = volume;

  @override
  void setPaused(List<int> voices, bool paused) {
    if (!paused) resumes.add(voices);
    for (final voice in voices) {
      _voices[voice]?.paused = paused;
    }
  }

  @override
  void stop(int voice) => _voices.remove(voice);

  @override
  bool isAlive(int voice) => _voices.containsKey(voice);

  @override
  Duration positionOf(int voice) => _voices[voice]?.position ?? Duration.zero;

  @override
  Duration get now => _now;

  @override
  void close() => _voices.clear();
}

class _Voice {
  _Voice({
    required this.name,
    required this.length,
    required this.volume,
    required this.position,
    required this.wait,
    required this.paused,
  });

  final String name;
  final Duration length;
  double volume;
  Duration position;
  Duration wait;
  bool paused;
}
