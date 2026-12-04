import '../core/result.dart';
import '../core/unit.dart';
import '../session/participant_session.dart';
import 'room_failure.dart';

/// A Visitante's audio on the master: none, asked for, or granted (AD-020).
enum AudioAccess { none, requested, granted }

/// What a person (not the master) sends to the master.
enum RoomRequestKind {
  trackRequest,
  ready,
  loadFailed,
  naipeChoice,
  handoverAnswer,
  audioRequest,
  audioRequestCancel,
  leave,
  probeReply,
}

/// Whether the master accepts a message, given the sender's room role and
/// audio access (VIS-41–44). Master-only commands are refused elsewhere
/// for everyone (REH-15).
abstract final class RoomAccessRules {
  static Result<Unit, RoomFailure> check(
    MemberRole role,
    AudioAccess audio,
    RoomRequestKind kind,
  ) {
    final code = switch ((role, kind)) {
      (MemberRole.singer, RoomRequestKind.audioRequest) ||
      (MemberRole.singer, RoomRequestKind.audioRequestCancel) =>
        'room.not-a-visitor',
      (MemberRole.singer, _) => null,
      (_, RoomRequestKind.trackRequest) =>
        audio == AudioAccess.granted ? null : 'room.visitor-not-allowed',
      (_, RoomRequestKind.naipeChoice) ||
      (_, RoomRequestKind.handoverAnswer) =>
        'room.visitor-not-allowed',
      (_, RoomRequestKind.audioRequest) => switch (audio) {
          AudioAccess.none => null,
          AudioAccess.requested => 'room.audio-request-pending',
          AudioAccess.granted => 'room.audio-already-granted',
        },
      // A cancel arriving after the grant loses the race (Edge Case).
      (_, RoomRequestKind.audioRequestCancel) => switch (audio) {
          AudioAccess.none => 'room.no-audio-request',
          AudioAccess.requested => null,
          AudioAccess.granted => 'room.audio-already-granted',
        },
      _ => null,
    };
    return code == null
        ? const Result.success(Unit())
        : Result.failure(RoomFailure(code: code));
  }
}
