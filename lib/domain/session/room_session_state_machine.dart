import 'dart:typed_data';

import '../core/failures.dart';
import '../core/result.dart';
import '../core/unit.dart';
import 'envelope.dart';
import 'envelope_authenticator.dart';
import 'ids.dart';
import 'participant_session.dart';
import 'room.dart';
import 'room_entry_rules.dart';

class RoomSessionStateMachine {
  static const maxApprovedParticipants = 8;
  static const pendingApprovalTtl = Duration(seconds: 60);
  static const connectedInactivityTtl = Duration(minutes: 30);
  static const handshakeTtl = Duration(seconds: 10);

  /// How long a dropped participant keeps its slot and may return without
  /// a new approval (REH-47, REH-52).
  static const awayTtl = Duration(minutes: 2);

  Room _room;
  final Map<ParticipantId, ParticipantSession> _participants = {};
  final EnvelopeAuthenticator _authenticator;

  RoomSessionStateMachine(
      {required Room room, EnvelopeAuthenticator? authenticator})
      : _room = room,
        _authenticator = authenticator ?? EnvelopeAuthenticator();

  Room get room => _room;

  ParticipantSession? participant(ParticipantId id) => _participants[id];

  List<ParticipantSession> get allParticipants =>
      List.unmodifiable(_participants.values);

  /// [protocolVersion] defaults to this app's version so callers from before
  /// AD-015 keep compiling; the controller passes the decoded one.
  Result<Unit, Failure> requestJoin(
    DeviceId id,
    String code,
    DateTime now, {
    String displayName = '',
    int protocolVersion = roomProtocolVersion,
    MemberRole memberRole = MemberRole.singer,
  }) {
    if (protocolVersion != roomProtocolVersion) {
      return Result.failure(
        ValidationFailure(code: 'session.protocol-mismatch'),
      );
    }
    if (code != _room.code) {
      return Result.failure(ValidationFailure(code: 'session.invalid-code'));
    }

    final participantId = ParticipantId(id.value);
    final existing = _participants[participantId];
    if (existing != null && !_isRejoinable(existing.state)) {
      // A device already mid-flow or admitted cannot be reset by a fresh,
      // unauthenticated join request for the same id (NET-18's "treat a
      // rejoin as brand new" only applies to disconnected/expired/rejected;
      // anyone else is already holding a slot or awaiting a decision).
      return Result.failure(
        ValidationFailure(code: 'session.already-joined'),
      );
    }

    // An away device asking again holds its own slot: not counted twice.
    if (_admittedCount(excluding: participantId) >= maxApprovedParticipants) {
      return Result.failure(ValidationFailure(code: 'session.room-full'));
    }

    _participants[participantId] = ParticipantSession(
      id: participantId,
      role: ParticipantRole.visitor,
      state: ParticipantState.pendingApproval,
      sessionKey: null,
      lastAcceptedSequence: -1,
      lastActivityAt: now,
      pendingSince: now,
      displayName: displayName,
      memberRole: memberRole,
    );
    return const Result.success(Unit());
  }

  /// A Visitante request is always approved as Visitante (VIS-10); a Cantor
  /// request becomes Visitante with [asVisitor] (VIS-11).
  Result<ParticipantId, Failure> approve(
    ParticipantId id,
    DateTime now, {
    bool asVisitor = false,
  }) {
    final session = _participants[id];
    if (session == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    if (session.state != ParticipantState.pendingApproval) {
      return Result.failure(
        ValidationFailure(code: 'session.participant-not-pending'),
      );
    }
    if (_admittedCount() >= maxApprovedParticipants) {
      return Result.failure(ValidationFailure(code: 'session.room-full'));
    }

    _participants[id] = session.copyWith(
      state: ParticipantState.approved,
      lastActivityAt: now,
      clearPendingSince: true,
      approvedSince: now,
      memberRole: asVisitor ? MemberRole.visitor : null,
    );
    return Result.success(id);
  }

  Result<Unit, Failure> reject(ParticipantId id) {
    final session = _participants[id];
    if (session == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    if (session.state != ParticipantState.pendingApproval) {
      return Result.failure(
        ValidationFailure(code: 'session.participant-not-pending'),
      );
    }

    _participants[id] = session.copyWith(
      state: ParticipantState.rejected,
      clearPendingSince: true,
    );
    return const Result.success(Unit());
  }

  Result<Unit, Failure> completeHandshake(
      ParticipantId id, Uint8List sessionKey) {
    final session = _participants[id];
    if (session == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    if (session.state != ParticipantState.approved) {
      return Result.failure(
        ValidationFailure(code: 'session.participant-not-approved'),
      );
    }

    // A returning device's new channel restarts its sequence at 0.
    _participants[id] = session.copyWith(
      state: ParticipantState.connected,
      sessionKey: sessionKey,
      lastAcceptedSequence: -1,
      clearApprovedSince: true,
    );
    return const Result.success(Unit());
  }

  Result<Unit, Failure> acceptEnvelope(
    Envelope envelope,
    DateTime now, {
    bool requiresMasterRole = false,
  }) {
    final session = _participants[envelope.senderId];
    final sessionKey = session?.sessionKey;
    if (session == null ||
        session.state != ParticipantState.connected ||
        sessionKey == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }

    final verifyResult = _authenticator.verify(
      envelope,
      sessionKey,
      session.lastAcceptedSequence,
    );
    if (verifyResult.isFailure) {
      return verifyResult;
    }

    if (requiresMasterRole && session.role != ParticipantRole.master) {
      return Result.failure(
        ValidationFailure(code: 'session.unauthorized-role'),
      );
    }

    _participants[envelope.senderId] = session.copyWith(
      lastAcceptedSequence: envelope.sequence,
      lastActivityAt: now,
    );
    return const Result.success(Unit());
  }

  /// The connection of [id] dropped. A connected participant becomes
  /// `away`, holding its slot and its key for [awayTtl] (REH-51); anyone
  /// else is out.
  Result<Unit, Failure> disconnect(ParticipantId id, DateTime now) {
    final session = _participants[id];
    if (session == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    if (session.state == ParticipantState.connected) {
      _participants[id] = session.copyWith(
        state: ParticipantState.away,
        previousSessionKey: session.sessionKey,
        awaySince: now,
        clearSessionKey: true,
      );
      return const Result.success(Unit());
    }

    _participants[id] = session.copyWith(
      state: ParticipantState.disconnected,
      clearSessionKey: true,
      clearPendingSince: true,
      clearAway: true,
    );
    return const Result.success(Unit());
  }

  /// [id] left on purpose: out at once, slot free, no return (REH-48/57).
  Result<Unit, Failure> leave(ParticipantId id) {
    final session = _participants[id];
    if (session == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    _participants[id] = session.copyWith(
      state: ParticipantState.disconnected,
      clearSessionKey: true,
      clearPendingSince: true,
      clearApprovedSince: true,
      clearAway: true,
    );
    return const Result.success(Unit());
  }

  /// Starts the return of [id] (REH-47): an `away` participant within
  /// [awayTtl], or one still `connected` here whose socket went stale (a
  /// Wi‑Fi drop often sends no close), on this protocol version. Gives the
  /// key the proof must use: the previous one, or the current one.
  Result<Uint8List, Failure> beginRejoin(
    ParticipantId id,
    int protocolVersion,
    DateTime now,
  ) {
    final session = _participants[id];
    final previousKey = session?.state == ParticipantState.connected
        ? session?.sessionKey
        : session?.previousSessionKey;
    if (!_canReturn(id, now) ||
        protocolVersion != roomProtocolVersion ||
        previousKey == null) {
      return Result.failure(ValidationFailure(code: 'session.rejoin-refused'));
    }
    return Result.success(previousKey);
  }

  /// The proof matched: [id] goes on to the normal handshake, with no new
  /// approval. The previous key is forgotten (AD-017).
  Result<Unit, Failure> acceptRejoin(ParticipantId id, DateTime now) {
    final session = _participants[id];
    if (session == null || !_canReturn(id, now)) {
      return Result.failure(ValidationFailure(code: 'session.rejoin-refused'));
    }
    _participants[id] = session.copyWith(
      state: ParticipantState.approved,
      approvedSince: now,
      lastActivityAt: now,
      clearAway: true,
      clearSessionKey: true,
    );
    return const Result.success(Unit());
  }

  /// The new master after "Passar mestre" (AD-018): [id] was in the room and
  /// returns by proving its one-time [key], within [awayTtl], holding a slot.
  Result<Unit, Failure> seedReturning(
    ParticipantId id,
    String displayName,
    Uint8List key,
    DateTime now, {
    MemberRole memberRole = MemberRole.singer,
  }) {
    final existing = _participants[id];
    if (existing != null && !_isRejoinable(existing.state)) {
      return Result.failure(ValidationFailure(code: 'session.already-joined'));
    }
    if (_admittedCount(excluding: id) >= maxApprovedParticipants) {
      return Result.failure(ValidationFailure(code: 'session.room-full'));
    }
    _participants[id] = ParticipantSession(
      id: id,
      role: ParticipantRole.visitor,
      state: ParticipantState.away,
      sessionKey: null,
      lastAcceptedSequence: -1,
      lastActivityAt: now,
      pendingSince: null,
      awaySince: now,
      previousSessionKey: key,
      displayName: displayName,
      memberRole: memberRole,
    );
    return const Result.success(Unit());
  }

  bool _canReturn(ParticipantId id, DateTime now) {
    final session = _participants[id];
    if (session?.state == ParticipantState.connected) return true;
    final awaySince = session?.awaySince;
    return session != null &&
        session.state == ParticipantState.away &&
        awaySince != null &&
        now.difference(awaySince) <= awayTtl;
  }

  Unit endRoom() {
    for (final entry in _participants.entries.toList()) {
      _participants[entry.key] = entry.value.copyWith(
        state: ParticipantState.disconnected,
        clearSessionKey: true,
        clearPendingSince: true,
        clearAway: true,
      );
    }
    _room = _room.copyWith(state: RoomLifecycle.ended);
    return const Unit();
  }

  Unit tick(DateTime now) {
    for (final entry in _participants.entries.toList()) {
      final session = entry.value;
      final pendingSince = session.pendingSince;
      if (session.state == ParticipantState.pendingApproval &&
          pendingSince != null &&
          now.difference(pendingSince) > pendingApprovalTtl) {
        _participants[entry.key] = session.copyWith(
          state: ParticipantState.rejected,
          clearPendingSince: true,
        );
        continue;
      }
      final approvedSince = session.approvedSince;
      if (session.state == ParticipantState.approved &&
          approvedSince != null &&
          now.difference(approvedSince) > handshakeTtl) {
        // NET-07 / spec Edge Case 2: a handshake that never completes must
        // not hold the slot forever — abort the join, same as a failed
        // handshake, instead of leaving it silently "approved".
        _participants[entry.key] = session.copyWith(
          state: ParticipantState.rejected,
          clearApprovedSince: true,
        );
        continue;
      }
      final awaySince = session.awaySince;
      if (session.state == ParticipantState.away &&
          awaySince != null &&
          now.difference(awaySince) > awayTtl) {
        // REH-52: the return window is over; the slot is free.
        _participants[entry.key] = session.copyWith(
          state: ParticipantState.disconnected,
          clearAway: true,
        );
        continue;
      }
      if (session.state == ParticipantState.connected &&
          now.difference(session.lastActivityAt) > connectedInactivityTtl) {
        _participants[entry.key] = session.copyWith(
          state: ParticipantState.expired,
        );
      }
    }
    return const Unit();
  }

  bool _isRejoinable(ParticipantState state) =>
      state == ParticipantState.rejected ||
      state == ParticipantState.disconnected ||
      state == ParticipantState.expired ||
      state == ParticipantState.away;

  /// Away participants hold their slot (REH-51/65).
  int _admittedCount({ParticipantId? excluding}) => _participants.values
      .where(
        (p) =>
            p.id != excluding &&
            (p.state == ParticipantState.approved ||
                p.state == ParticipantState.connected ||
                p.state == ParticipantState.away),
      )
      .length;
}
