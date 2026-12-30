import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'package:cantae/infrastructure/audio/audio_mixer.dart';

/// [AudioMixer] on `flutter_soloud` (AD-027). Only this file imports it.
class SoloudMixer implements AudioMixer {
  final SoLoud _soloud = SoLoud.instance;
  final Map<int, AudioSource> _sources = {};
  int _nextSource = 0;
  Future<void>? _opening;

  /// A song has up to 12 naipe voices, extras, the playback and the click;
  /// the library's default of 16 would silence the ones above it.
  static const int _maxVoices = 64;

  @override
  Future<void> open() => _opening ??= _open();

  Future<void> _open() async {
    try {
      await _soloud.init();
      _soloud.setMaxActiveVoiceCount(_maxVoices);
    } catch (_) {
      _opening = null; // the next load tries again
      rethrow;
    }
  }

  @override
  Future<bool> activate() async =>
      (await AudioSession.instance).setActive(true);

  @override
  Future<({int source, Duration length})> load(String path) async {
    final source = await _soloud.loadFile(path, mode: LoadMode.disk);
    final id = _nextSource++;
    _sources[id] = source;
    return (source: id, length: _soloud.getLength(source));
  }

  @override
  Future<void> unload(int source) async {
    final loaded = _sources.remove(source);
    if (loaded != null) await _soloud.disposeSource(loaded);
  }

  @override
  int cue(int source, {required double volume, required Duration position}) {
    final voice = _soloud.play(_sources[source]!, volume: volume, paused: true);
    move(voice.id, position);
    return voice.id;
  }

  @override
  int schedule(
    int source, {
    required double volume,
    required Duration position,
    required Duration at,
  }) {
    final voice = _soloud.playScheduled(_sources[source]!, at, volume: volume);
    if (position > Duration.zero) move(voice.id, position);
    return voice.id;
  }

  @override
  void move(int voice, Duration position) =>
      unawaited(_soloud.seek(SoundHandle(voice), position));

  @override
  void setVolume(int voice, double volume) =>
      _soloud.setVolume(SoundHandle(voice), volume);

  @override
  void setPaused(List<int> voices, bool paused) {
    final alive = [
      for (final voice in voices)
        if (isAlive(voice)) SoundHandle(voice),
    ];
    if (alive.isEmpty) return;
    // A group is paused under one lock of the mixer.
    final group = _soloud.createVoiceGroup();
    _soloud.addVoicesToGroup(group, alive);
    _soloud.setPause(group, paused);
    _soloud.destroyVoiceGroup(group);
  }

  @override
  void stop(int voice) => unawaited(_soloud.stop(SoundHandle(voice)));

  @override
  bool isAlive(int voice) => _soloud.getIsValidVoiceHandle(SoundHandle(voice));

  @override
  Duration positionOf(int voice) => _soloud.getPosition(SoundHandle(voice));

  @override
  Duration get now => _soloud.getEngineTime();

  @override
  void close() {
    if (_opening == null) return;
    _opening = null;
    _sources.clear();
    _soloud.deinit();
  }
}
