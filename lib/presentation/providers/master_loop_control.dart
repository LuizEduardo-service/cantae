import '../../data/rehearsal_room/rehearsal_host.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../../l10n/l10n.dart';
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
        label: l10nPtBr.loopOff,
        positive: true,
        enabled: !locked,
        caption: l10nPtBr.loopRepeating(
          formatDuration(state.loopStartMs!),
          formatDuration(state.loopEndMs!),
        ),
      );
    }
    final playing = state?.phase == RoomPhase.playing;
    return MasterLoopControl._(
      label: view?.pendingLoopStartMs == null
          ? l10nPtBr.markLoopStart
          : l10nPtBr.markLoopEnd,
      positive: false,
      enabled: playing && !locked,
      blockedReason: playing || locked ? null : l10nPtBr.roomLoopStartFirst,
    );
  }
}
