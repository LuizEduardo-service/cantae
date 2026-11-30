class MetronomeConfig {
  static const minBpm = 30;
  static const maxBpm = 300;
  static const minBeatsPerMeasure = 2;
  static const maxBeatsPerMeasure = 16;

  final int bpm;
  final int beatsPerMeasure;
  final bool downbeatAccent;
  final bool enabledByDefault;

  const MetronomeConfig({
    required this.bpm,
    required this.beatsPerMeasure,
    this.downbeatAccent = true,
    this.enabledByDefault = false,
  })  : assert(bpm >= minBpm && bpm <= maxBpm,
            'MetronomeConfig.bpm must be in [30, 300]'),
        assert(
          beatsPerMeasure >= minBeatsPerMeasure &&
              beatsPerMeasure <= maxBeatsPerMeasure,
          'MetronomeConfig.beatsPerMeasure must be in [2, 16]',
        );
}
