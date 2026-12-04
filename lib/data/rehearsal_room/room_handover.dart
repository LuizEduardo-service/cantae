import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';

/// One person the old master passes on to the new master, with its room
/// role and Visitante audio grant (VIS-51).
typedef HandoverMember = ({
  ParticipantId id,
  String name,
  NaipeKey? naipe,
  MemberRole role,
  bool audioGranted,
});

/// What the old master keeps after building the offer (AD-018).
final class HandoverPlan {
  const HandoverPlan({
    required this.sealedOffer,
    required this.generation,
    required this.nonces,
    required this.formerMasterKey,
  });

  /// The [HandoverOffer] sealed for the new master.
  final Uint8List sealedOffer;

  /// The room generation the new master announces.
  final int generation;

  /// One nonce per other person, sent in its `MasterChanged`; the person
  /// derives its one-time key from it.
  final Map<ParticipantId, Uint8List> nonces;

  /// The old master's own one-time key, for its return as a singer.
  final Uint8List formerMasterKey;
}

/// Builds the "Passar mestre" offer on the old master and opens it on the
/// new master (CTL-34, CTL-42). Keys are derived per person and never sent
/// in clear; the offer travels sealed with the old and new master's
/// session key.
abstract final class RoomHandover {
  /// The offer for [to] (named [toName]): the room, the next generation,
  /// [state] (already in the new master's clock), each of [people] still
  /// connected with a fresh one-time key, and the old master
  /// ([formerMasterName], [formerMasterNaipe]) with a random one.
  static Future<Result<HandoverPlan, Failure>> build({
    required RoomSessionController controller,
    required ParticipantId to,
    required String toName,
    required List<HandoverMember> people,
    required RoomPlaybackState state,
    required String formerMasterName,
    NaipeKey? formerMasterNaipe,
    Random? random,
  }) async {
    final room = controller.currentSnapshot?.room;
    if (room == null) {
      return Result.failure(ValidationFailure(code: 'room.handover-failed'));
    }
    final rng = random ?? Random.secure();
    final newMaster = DeviceId(to.value);
    final nonces = <ParticipantId, Uint8List>{};
    final offered = <HandoverPerson>[];
    for (final person in people) {
      if (person.id == to) continue;
      final nonce = _bytes(rng, HandoverSecrets.handoverNonceLength);
      final key = controller.handoverKeyFor(person.id, nonce, newMaster);
      if (key == null) continue; // dropped meanwhile: no key to give
      nonces[person.id] = nonce;
      offered.add(HandoverPerson(
        deviceId: person.id.value,
        name: person.name,
        naipe: person.naipe,
        key: key,
        memberRole: person.role,
        audioGranted: person.audioGranted,
      ));
    }
    final formerMasterKey = _bytes(rng, HandoverSecrets.oneTimeKeyLength);
    final generation = controller.roomGeneration + 1;
    final offer = HandoverOffer(
      generation: generation,
      roomId: room.id.value,
      code: room.code,
      newMasterName: toName,
      state: state,
      people: offered,
      formerMaster: HandoverPerson(
        deviceId: room.masterId.value,
        name: formerMasterName,
        naipe: formerMasterNaipe,
        key: formerMasterKey,
      ),
    );
    final sealed = await controller.sealFor(to, offer.encode());
    return sealed.when(
      success: (bytes) => Result.success(HandoverPlan(
        sealedOffer: bytes,
        generation: generation,
        nonces: nonces,
        formerMasterKey: formerMasterKey,
      )),
      failure: (f) => Result.failure(f),
    );
  }

  /// The offer the master sealed for this device, or
  /// `session.handover-sealed-invalid` for a tampered or foreign one.
  static Future<Result<HandoverOffer, Failure>> open(
    RoomSessionController controller,
    Uint8List sealed,
  ) async {
    final opened = await controller.openFromMaster(sealed);
    return opened.when(
      success: (bytes) {
        final offer = HandoverOffer.tryDecode(bytes);
        if (offer == null) {
          return Result.failure(
            NetworkFailure(code: 'session.handover-sealed-invalid'),
          );
        }
        return Result.success(offer);
      },
      failure: (f) => Result.failure(f),
    );
  }

  static Uint8List _bytes(Random random, int length) =>
      Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
}
