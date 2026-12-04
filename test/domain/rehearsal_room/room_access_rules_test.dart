import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (VIS-41, VIS-42, VIS-43, VIS-44, Edge Case cancelar × liberar):
// - a Visitante without audio gets a track request served (VIS-41);
// - a Visitante whose request is only pending gets a track request served;
// - a Visitante chooses a naipe or answers a handover offer (VIS-42), with
//   or without audio;
// - a Visitante asks for audio twice and the master shows two requests
//   (VIS-43);
// - a Visitante with audio asks again and the grant is reset (VIS-44);
// - a cancel arriving after the grant takes the audio away (Edge Case);
// - a cancel with no pending request changes something;
// - a Visitante cannot say it is ready, report a load failure, leave or
//   answer a clock probe, so it hangs in the room;
// - a Cantor is blocked from anything it could do before this feature;
// - a Cantor's audio request or cancel changes its state;
// - a refusal comes back with an empty or wrong code.
void main() {
  String? code(Result<Unit, RoomFailure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  const allowed = null;
  const notAllowed = 'room.visitor-not-allowed';
  const pending = 'room.audio-request-pending';
  const granted = 'room.audio-already-granted';
  const notAVisitor = 'room.not-a-visitor';
  const noRequest = 'room.no-audio-request';

  // Expected code per kind, for [AudioAccess.none, requested, granted].
  const visitor = <RoomRequestKind, List<String?>>{
    RoomRequestKind.trackRequest: [notAllowed, notAllowed, allowed],
    RoomRequestKind.ready: [allowed, allowed, allowed],
    RoomRequestKind.loadFailed: [allowed, allowed, allowed],
    RoomRequestKind.naipeChoice: [notAllowed, notAllowed, notAllowed],
    RoomRequestKind.handoverAnswer: [notAllowed, notAllowed, notAllowed],
    RoomRequestKind.audioRequest: [allowed, pending, granted],
    RoomRequestKind.audioRequestCancel: [noRequest, allowed, granted],
    RoomRequestKind.leave: [allowed, allowed, allowed],
    RoomRequestKind.probeReply: [allowed, allowed, allowed],
  };

  const singer = <RoomRequestKind, String?>{
    RoomRequestKind.trackRequest: allowed,
    RoomRequestKind.ready: allowed,
    RoomRequestKind.loadFailed: allowed,
    RoomRequestKind.naipeChoice: allowed,
    RoomRequestKind.handoverAnswer: allowed,
    RoomRequestKind.audioRequest: notAVisitor,
    RoomRequestKind.audioRequestCancel: notAVisitor,
    RoomRequestKind.leave: allowed,
    RoomRequestKind.probeReply: allowed,
  };

  test('the tables cover every kind', () {
    expect(visitor.keys.toSet(), RoomRequestKind.values.toSet());
    expect(singer.keys.toSet(), RoomRequestKind.values.toSet());
  });

  for (final kind in RoomRequestKind.values) {
    for (final audio in AudioAccess.values) {
      final expected = visitor[kind]![audio.index];
      test(
          'Visitante, audio ${audio.name}, ${kind.name} → '
          '${expected ?? 'allowed'}', () {
        expect(
          code(RoomAccessRules.check(MemberRole.visitor, audio, kind)),
          expected,
        );
      });

      final singerExpected = singer[kind];
      test(
          'Cantor, audio ${audio.name}, ${kind.name} → '
          '${singerExpected ?? 'allowed'}', () {
        expect(
          code(RoomAccessRules.check(MemberRole.singer, audio, kind)),
          singerExpected,
        );
      });
    }
  }
}
