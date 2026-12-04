import 'dart:typed_data';

import 'ids.dart';

/// `visitor` here means "not the master"; the room role is [MemberRole].
enum ParticipantRole { master, visitor }

/// The room role the master approved (AD-020).
enum MemberRole { singer, visitor }

enum ParticipantState {
  pendingApproval,
  approved,
  connected,

  /// The connection dropped; the slot and the previous key are held for
  /// [RoomSessionStateMachine.awayTtl] so the device can return (REH-47/51).
  away,
  rejected,
  disconnected,
  expired,
}

class ParticipantSession {
  final ParticipantId id;
  final ParticipantRole role;
  final ParticipantState state;
  final Uint8List? sessionKey;
  final int lastAcceptedSequence;
  final DateTime lastActivityAt;
  final DateTime? pendingSince;
  final DateTime? approvedSince;

  /// When the connection dropped; set only while [state] is `away`.
  final DateTime? awaySince;

  /// The key of the dropped connection, kept only to check a return proof.
  /// Never used to sign or verify envelopes (AD-017).
  final Uint8List? previousSessionKey;

  /// Name the person typed for the room, already made safe by the
  /// controller. Display only; never an identity (ROOM-48).
  final String displayName;

  /// The requested role while pending; the approved one afterwards.
  final MemberRole memberRole;

  const ParticipantSession({
    required this.id,
    required this.role,
    required this.state,
    required this.sessionKey,
    required this.lastAcceptedSequence,
    required this.lastActivityAt,
    required this.pendingSince,
    this.approvedSince,
    this.awaySince,
    this.previousSessionKey,
    this.displayName = '',
    this.memberRole = MemberRole.singer,
  });

  ParticipantSession copyWith({
    ParticipantState? state,
    Uint8List? sessionKey,
    int? lastAcceptedSequence,
    DateTime? lastActivityAt,
    DateTime? pendingSince,
    DateTime? approvedSince,
    DateTime? awaySince,
    Uint8List? previousSessionKey,
    MemberRole? memberRole,
    bool clearPendingSince = false,
    bool clearSessionKey = false,
    bool clearApprovedSince = false,
    bool clearAway = false,
  }) {
    return ParticipantSession(
      id: id,
      role: role,
      state: state ?? this.state,
      sessionKey: clearSessionKey ? null : (sessionKey ?? this.sessionKey),
      lastAcceptedSequence: lastAcceptedSequence ?? this.lastAcceptedSequence,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      pendingSince:
          clearPendingSince ? null : (pendingSince ?? this.pendingSince),
      approvedSince:
          clearApprovedSince ? null : (approvedSince ?? this.approvedSince),
      awaySince: clearAway ? null : (awaySince ?? this.awaySince),
      previousSessionKey:
          clearAway ? null : (previousSessionKey ?? this.previousSessionKey),
      displayName: displayName,
      memberRole: memberRole ?? this.memberRole,
    );
  }
}
