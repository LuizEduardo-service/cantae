import 'dart:convert';
import 'dart:typed_data';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/envelope_authenticator.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/domain/session/room_session_state_machine.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (REH-47, REH-48, REH-51, REH-52, REH-65):
// - a device returns more than 2 min after its drop and is let back in;
// - a device that left on purpose returns without a new approval;
// - a device that never got in "returns" and skips the approval;
// - a device on another protocol version returns;
// - a device the master still sees connected (its socket half-open after a
//   Wi‑Fi drop) cannot return until the master notices the drop;
// - a 9th request gets in while one of the 8 is away for < 2 min;
// - an away device is never freed: the slot stays held after 2 min;
// - after the return the new channel restarts its sequence at 0 and the
//   master refuses it as a replay (completeHandshake kept the old counter);
// - the old session key keeps working after the return;
// - an away device asking to join again (no proof) counts twice.
void main() {
  final now = DateTime(2026, 11, 28, 19);
  final oldKey = Uint8List.fromList(List.generate(32, (i) => i));
  final newKey = Uint8List.fromList(List.generate(32, (i) => 100 + i));
  final authenticator = EnvelopeAuthenticator();
  const ana = ParticipantId('ana');

  RoomSessionStateMachine newMachine() => RoomSessionStateMachine(
        room: const Room(
          id: RoomId('room-1'),
          code: '4827',
          masterId: DeviceId('master'),
          state: RoomLifecycle.advertising,
        ),
      );

  void connect(RoomSessionStateMachine m, String id, Uint8List key) {
    m.requestJoin(DeviceId(id), '4827', now);
    m.approve(ParticipantId(id), now);
    m.completeHandshake(ParticipantId(id), key);
  }

  String? code<T>(Result<T, Failure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  RoomSessionStateMachine awayMachine() {
    final m = newMachine();
    connect(m, 'ana', oldKey);
    m.disconnect(ana, now);
    return m;
  }

  test('a dropped connected participant is away and keeps its key', () {
    final m = awayMachine();

    final s = m.participant(ana)!;
    expect(s.state, ParticipantState.away);
    expect(s.sessionKey, isNull);
    expect(s.previousSessionKey, oldKey);
    expect(s.awaySince, now);
  });

  test('the away TTL is 2 minutes', () {
    expect(RoomSessionStateMachine.awayTtl, const Duration(minutes: 2));
  });

  test('a return within 2 min hands back the previous key (REH-47)', () {
    final m = awayMachine();

    final result = m.beginRejoin(
        ana, roomProtocolVersion, now.add(const Duration(minutes: 2)));

    expect(result.when(success: (k) => k, failure: (_) => null), oldKey);
  });

  test('a return after 2 min is refused (REH-48)', () {
    final m = awayMachine();

    final result = m.beginRejoin(ana, roomProtocolVersion,
        now.add(const Duration(minutes: 2, milliseconds: 1)));

    expect(code(result), 'session.rejoin-refused');
  });

  test('a return of a device that left on purpose is refused (REH-48)', () {
    final m = newMachine();
    connect(m, 'ana', oldKey);
    m.leave(ana);

    expect(code(m.beginRejoin(ana, roomProtocolVersion, now)),
        'session.rejoin-refused');
    final s = m.participant(ana)!;
    expect(s.state, ParticipantState.disconnected);
    expect(s.sessionKey, isNull);
    expect(s.previousSessionKey, isNull);
  });

  test('leave of an away device clears the held key', () {
    final m = awayMachine();
    m.leave(ana);

    final s = m.participant(ana)!;
    expect(s.state, ParticipantState.disconnected);
    expect(s.previousSessionKey, isNull);
    expect(code(m.beginRejoin(ana, roomProtocolVersion, now)),
        'session.rejoin-refused');
  });

  test('a return of a device that never got in is refused', () {
    final m = newMachine();
    expect(code(m.beginRejoin(ana, roomProtocolVersion, now)),
        'session.rejoin-refused');

    m.requestJoin(const DeviceId('ana'), '4827', now);
    m.disconnect(ana, now);
    expect(m.participant(ana)!.state, ParticipantState.disconnected);
    expect(code(m.beginRejoin(ana, roomProtocolVersion, now)),
        'session.rejoin-refused');
  });

  test('a return on another protocol version is refused', () {
    final m = awayMachine();
    expect(code(m.beginRejoin(ana, roomProtocolVersion + 1, now)),
        'session.rejoin-refused');
  });

  test('a v2 return is refused (CTL-46)', () {
    final m = awayMachine();
    expect(code(m.beginRejoin(ana, 2, now)), 'session.rejoin-refused');
    expect(m.participant(ana)!.state, ParticipantState.away);
  });

  // Test updated per user decision 2026-11-28 (ponytail review, phase 3): a
  // Wi‑Fi drop often leaves the master's socket open, so the master still
  // sees the singer connected. A return proving the CURRENT key is the same
  // device and must not wait for the master to notice the drop.
  test(
      'a return of a device the master still sees connected hands back the '
      'current key', () {
    final m = newMachine();
    connect(m, 'ana', oldKey);

    final result = m.beginRejoin(ana, roomProtocolVersion, now);
    expect(result.when(success: (k) => k, failure: (_) => null), oldKey);

    expect(code(m.acceptRejoin(ana, now)), isNull);
    final s = m.participant(ana)!;
    expect(s.state, ParticipantState.approved);
    expect(s.sessionKey, isNull, reason: 'the stale key stops working');
  });

  test('a still-connected return on another protocol version is refused', () {
    final m = newMachine();
    connect(m, 'ana', oldKey);
    expect(code(m.beginRejoin(ana, roomProtocolVersion + 1, now)),
        'session.rejoin-refused');
    expect(m.participant(ana)!.state, ParticipantState.connected);
  });

  test('acceptRejoin moves away to approved and forgets the old key', () {
    final m = awayMachine();

    expect(code(m.acceptRejoin(ana, now)), isNull);

    final s = m.participant(ana)!;
    expect(s.state, ParticipantState.approved);
    expect(s.previousSessionKey, isNull);
    expect(s.approvedSince, now);
  });

  test('acceptRejoin after 2 min is refused', () {
    final m = awayMachine();
    expect(
        code(m.acceptRejoin(
            ana, now.add(const Duration(minutes: 2, milliseconds: 1)))),
        'session.rejoin-refused');
  });

  test(
      'after the return sequence 0 on the new key is accepted and the old '
      'key is refused', () {
    final m = newMachine();
    connect(m, 'ana', oldKey);
    final payload = Uint8List.fromList(utf8.encode('oi'));
    for (var seq = 0; seq < 5; seq++) {
      expect(
          code(m.acceptEnvelope(
              authenticator.sign(ana, seq, payload, oldKey), now)),
          isNull);
    }
    m.disconnect(ana, now);
    m.beginRejoin(ana, roomProtocolVersion, now);
    m.acceptRejoin(ana, now);
    m.completeHandshake(ana, newKey);

    expect(m.participant(ana)!.lastAcceptedSequence, -1);
    expect(
        code(
            m.acceptEnvelope(authenticator.sign(ana, 0, payload, newKey), now)),
        isNull);
    expect(
        code(
            m.acceptEnvelope(authenticator.sign(ana, 7, payload, oldKey), now)),
        'session.hmac-mismatch');
  });

  test('a 9th request with one of the 8 away gets room-full (REH-51/65)', () {
    final m = newMachine();
    for (var i = 0; i < 8; i++) {
      connect(m, 'p$i', oldKey);
    }
    m.disconnect(const ParticipantId('p3'), now);

    expect(code(m.requestJoin(const DeviceId('nona'), '4827', now)),
        'session.room-full');
  });

  test('approve with one of the 8 away gets room-full (REH-51)', () {
    final m = newMachine();
    for (var i = 0; i < 7; i++) {
      connect(m, 'p$i', oldKey);
    }
    m.requestJoin(const DeviceId('nona'), '4827', now);
    connect(m, 'p7', oldKey);
    m.disconnect(const ParticipantId('p7'), now);

    expect(
        code(m.approve(const ParticipantId('nona'), now)), 'session.room-full');
  });

  test('tick past 2 min frees the away slot (REH-52)', () {
    final m = newMachine();
    for (var i = 0; i < 8; i++) {
      connect(m, 'p$i', oldKey);
    }
    m.disconnect(const ParticipantId('p3'), now);

    m.tick(now.add(const Duration(minutes: 2)));
    expect(
        m.participant(const ParticipantId('p3'))!.state, ParticipantState.away);

    m.tick(now.add(const Duration(minutes: 2, milliseconds: 1)));
    final s = m.participant(const ParticipantId('p3'))!;
    expect(s.state, ParticipantState.disconnected);
    expect(s.previousSessionKey, isNull);
    expect(code(m.requestJoin(const DeviceId('nona'), '4827', now)), isNull);
  });

  test(
      'an away device asking to join again needs approval and is not '
      'counted twice', () {
    final m = newMachine();
    for (var i = 0; i < 8; i++) {
      connect(m, 'p$i', oldKey);
    }
    m.disconnect(const ParticipantId('p3'), now);

    expect(code(m.requestJoin(const DeviceId('p3'), '4827', now)), isNull);
    final s = m.participant(const ParticipantId('p3'))!;
    expect(s.state, ParticipantState.pendingApproval);
    expect(s.previousSessionKey, isNull);
    expect(code(m.approve(const ParticipantId('p3'), now)), isNull);
  });

  // Failure modes (CTL-35, CTL-40, CTL-42): the new master seeds everyone who
  // was in the room as `away` with their one-time handover key.
  // - a proof with the seeded key is still refused (no return);
  // - the return checks a key other than the seeded one;
  // - a seeded person never expires: a return after 2 min is let in, or the
  //   slot stays held;
  // - seeding goes past 8 people;
  // - a seeded id gets in through a normal join without the master's approval;
  // - seeding the same id twice resets a person already back in the room.
  group('seedReturning', () {
    final seededKey = Uint8List.fromList(List.generate(32, (i) => 200 - i));

    test('a seeded person is away with the key, the name and the time', () {
      final m = newMachine();

      expect(code(m.seedReturning(ana, 'Ana', seededKey, now)), isNull);

      final s = m.participant(ana)!;
      expect(s.state, ParticipantState.away);
      expect(s.previousSessionKey, seededKey);
      expect(s.sessionKey, isNull);
      expect(s.awaySince, now);
      expect(s.displayName, 'Ana');
      expect(s.role, ParticipantRole.visitor);
    });

    test('a proof with the seeded key returns without approval', () {
      final m = newMachine()..seedReturning(ana, 'Ana', seededKey, now);

      final key = m.beginRejoin(ana, roomProtocolVersion, now);
      expect(key.when(success: (k) => k, failure: (_) => null), seededKey);
      expect(code(m.acceptRejoin(ana, now)), isNull);
      expect(m.participant(ana)!.state, ParticipantState.approved);
      expect(code(m.completeHandshake(ana, newKey)), isNull);
      expect(m.participant(ana)!.state, ParticipantState.connected);
      expect(m.participant(ana)!.sessionKey, newKey);
    });

    test('a seeded person who does not return in 2 min is refused', () {
      final m = newMachine()..seedReturning(ana, 'Ana', seededKey, now);
      final late = now.add(const Duration(minutes: 2, milliseconds: 1));

      expect(code(m.beginRejoin(ana, roomProtocolVersion, late)),
          'session.rejoin-refused');
      expect(code(m.acceptRejoin(ana, late)), 'session.rejoin-refused');
    });

    test('after 2 min the seeded slots are free', () {
      final m = newMachine();
      for (var i = 0; i < 8; i++) {
        m.seedReturning(ParticipantId('p$i'), 'P$i', seededKey, now);
      }
      expect(code(m.requestJoin(const DeviceId('nona'), '4827', now)),
          'session.room-full');

      m.tick(now.add(const Duration(minutes: 2, milliseconds: 1)));

      final s = m.participant(const ParticipantId('p3'))!;
      expect(s.state, ParticipantState.disconnected);
      expect(s.previousSessionKey, isNull);
      expect(code(m.requestJoin(const DeviceId('nona'), '4827', now)), isNull);
    });

    test('seeding a 9th person is refused', () {
      final m = newMachine();
      for (var i = 0; i < 8; i++) {
        expect(
            code(m.seedReturning(ParticipantId('p$i'), 'P$i', seededKey, now)),
            isNull);
      }

      expect(code(m.seedReturning(ana, 'Ana', seededKey, now)),
          'session.room-full');
      expect(m.participant(ana), isNull);
    });

    test('a seeded id asking to join normally waits for approval', () {
      final m = newMachine()..seedReturning(ana, 'Ana', seededKey, now);

      expect(code(m.requestJoin(const DeviceId('ana'), '4827', now)), isNull);

      final s = m.participant(ana)!;
      expect(s.state, ParticipantState.pendingApproval);
      expect(s.previousSessionKey, isNull,
          reason: 'a normal join drops the seeded key');
      expect(code(m.completeHandshake(ana, newKey)),
          'session.participant-not-approved');
      expect(code(m.beginRejoin(ana, roomProtocolVersion, now)),
          'session.rejoin-refused');
    });

    test('seeding an id that is already in the room is refused', () {
      final m = newMachine()..seedReturning(ana, 'Ana', seededKey, now);
      m.beginRejoin(ana, roomProtocolVersion, now);
      m.acceptRejoin(ana, now);
      m.completeHandshake(ana, newKey);

      expect(code(m.seedReturning(ana, 'Ana', seededKey, now)),
          'session.already-joined');
      expect(m.participant(ana)!.state, ParticipantState.connected);
      expect(m.participant(ana)!.sessionKey, newKey);
    });
  });
}
