import '../../data/rehearsal_room/rehearsal_host.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../formatting/rehearsal_format.dart';

/// The master's loop button (UI_SPEC §6.9): "Marcar início do loop" →
/// "Marcar fim do loop" → "Desligar loop" (CTL-01..04, CTL-07, CTL-08).
class MasterLoopControl {
  final String label;

  /// "Desligar loop" shows as positive while the loop is on.
  final bool positive;
  final bool enabled;

  /// Why the button is off; `null` while it is on.
  final String? blockedReason;

  /// "Repetindo trecho 0:41–1:12" while the loop is on.
  final String? caption;

  const MasterLoopControl._({
    required this.label,
    required this.positive,
    required this.enabled,
    this.blockedReason,
    this.caption,
  });

  /// Marking only works while the room plays; a loop already set can be
  /// cleared at any time.
  /// While the room is being passed on the button is off (CTL-38); the
  /// screen says why once, for every control.
  factory MasterLoopControl.of(RehearsalHostView? view) {
    final state = view?.state;
    final locked = view?.handingOverTo != null;
    if (state != null && state.hasLoop) {
      return MasterLoopControl._(
        label: 'Desligar loop',
        positive: true,
        enabled: !locked,
        caption: 'Repetindo trecho ${formatDuration(state.loopStartMs!)}–'
            '${formatDuration(state.loopEndMs!)}',
      );
    }
    final playing = state?.phase == RoomPhase.playing;
    return MasterLoopControl._(
      label: view?.pendingLoopStartMs == null
          ? 'Marcar início do loop'
          : 'Marcar fim do loop',
      positive: false,
      enabled: playing && !locked,
      blockedReason:
          playing || locked ? null : 'Inicie a música para marcar o loop.',
    );
  }
}
