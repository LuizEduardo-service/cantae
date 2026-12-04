import 'dart:typed_data';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/domain/session/room_session_state_machine.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (VIS-10, VIS-11, VIS-12, VIS-15):
// - a Cantor request approved plain ends up as anything but Cantor;
// - a Cantor request approved "como visitante" stays Cantor;
// - a Visitante request approved plain becomes Cantor (VIS-10);
// - a Visitante request with `asVisitor: false` becomes Cantor;
// - the approved role is lost when the device drops (`away`) and returns;
// - a person seeded after "Passar mestre" loses its role;
// - the role is lost when a later session update (handshake, envelope)
//   rebuilds the participant;
// - a full room lets a 9th person in because the others are Visitantes.
void main() {
  final now = DateTime(2026, 12, 4, 19);
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  const ana = ParticipantId('ana');

  RoomSessionStateMachine newMachine() => RoomSessionStateMachine(
        room: const Room(
          id: RoomId('room-1'),
          code: '4827',
          masterId: DeviceId('master'),
          state: RoomLifecycle.advertising,
        ),
      );

  String? code<T>(Result<T, Failure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  test('a request keeps the role it asked for while pending', () {
    final m = newMachine();

    m.requestJoin(const DeviceId('ana'), '4827', now,
        memberRole: MemberRole.visitor);

    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('a request with no role asks to be a Cantor', () {
    final m = newMachine();

    m.requestJoin(const DeviceId('ana'), '4827', now);

    expect(m.participant(ana)!.memberRole, MemberRole.singer);
  });

  test('a Cantor request approved plain is a Cantor', () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now,
        memberRole: MemberRole.singer);

    m.approve(ana, now);

    expect(m.participant(ana)!.memberRole, MemberRole.singer);
  });

  test('a Cantor request approved as Visitante is a Visitante (VIS-11)', () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now,
        memberRole: MemberRole.singer);

    m.approve(ana, now, asVisitor: true);

    expect(m.participant(ana)!.state, ParticipantState.approved);
    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('a Visitante request approved plain is a Visitante (VIS-10)', () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now,
        memberRole: MemberRole.visitor);

    m.approve(ana, now);

    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('a Visitante request never becomes a Cantor (VIS-10)', () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now,
        memberRole: MemberRole.visitor);

    m.approve(ana, now, asVisitor: false);

    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('the approved role survives the handshake and signed messages (VIS-12)',
      () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now);
    m.approve(ana, now, asVisitor: true);

    m.completeHandshake(ana, key);

    expect(m.participant(ana)!.state, ParticipantState.connected);
    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('the role survives a drop and a return within 2 min (VIS-53)', () {
    final m = newMachine();
    m.requestJoin(const DeviceId('ana'), '4827', now);
    m.approve(ana, now, asVisitor: true);
    m.completeHandshake(ana, key);

    m.disconnect(ana, now);
    expect(m.participant(ana)!.memberRole, MemberRole.visitor);

    final back = now.add(const Duration(minutes: 1));
    m.beginRejoin(ana, roomProtocolVersion, back);
    m.acceptRejoin(ana, back);
    m.completeHandshake(ana, key);

    expect(m.participant(ana)!.state, ParticipantState.connected);
    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
  });

  test('a person seeded after a handover keeps its role (VIS-51)', () {
    final m = newMachine();

    m.seedReturning(ana, 'Ana', key, now, memberRole: MemberRole.visitor);
    m.seedReturning(const ParticipantId('bia'), 'Bia', key, now);

    expect(m.participant(ana)!.memberRole, MemberRole.visitor);
    expect(m.participant(const ParticipantId('bia'))!.memberRole,
        MemberRole.singer);
  });

  test('Visitantes count in the 8-person limit (VIS-15)', () {
    final m = newMachine();
    for (var i = 0; i < RoomSessionStateMachine.maxApprovedParticipants; i++) {
      m.requestJoin(DeviceId('v$i'), '4827', now,
          memberRole: MemberRole.visitor);
      m.approve(ParticipantId('v$i'), now);
    }

    final cantor = m.requestJoin(const DeviceId('cantor'), '4827', now);
    final visitante = m.requestJoin(const DeviceId('visit'), '4827', now,
        memberRole: MemberRole.visitor);

    expect(code(cantor), 'session.room-full');
    expect(code(visitante), 'session.room-full');
  });
}
