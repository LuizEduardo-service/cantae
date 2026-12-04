import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_loopback.dart';

// Failure modes (CTL-34, CTL-42; Phase 2 handoff on the nonce length):
// - the offer opened by the new master lacks a person, a naipe, the state,
//   the room id, the code or the generation, so the room changes;
// - the new master itself is in the list of returning people;
// - a person's one-time key in the offer differs from what that person
//   derives from its own nonce, so its return is refused;
// - two people get the same nonce (one key would open the other's return);
// - the nonce is not 16 bytes, so every `MasterChanged` decodes to null;
// - a tampered offer, or one opened with another person's key, opens.
void main() {
  late RoomLoopback loop;
  late RoomSessionController pedro;
  late RoomSessionController ana;
  late RoomSessionController bia;
  const pedroId = ParticipantId('pedro');
  const anaId = ParticipantId('ana');
  const biaId = ParticipantId('bia');
  const state = RoomPlaybackState(
    songId: 'song-ave-verum',
    songRevision: 2,
    phase: RoomPhase.playing,
    anchorPositionMs: 41000,
    anchorEpochMs: 1764529200000,
    stateRevision: 9,
    loopStartMs: 41000,
    loopEndMs: 72000,
    metronomeOn: true,
  );
  const tenor = NaipeKey(Naipe.tenor);

  setUp(() async {
    loop = await RoomLoopback.start();
    pedro = loop.singer('pedro');
    ana = loop.singer('ana');
    bia = loop.singer('bia');
    await loop.join(pedro, 'pedro', 'Pedro');
    await loop.join(ana, 'ana', 'Ana');
    await loop.join(bia, 'bia', 'Bia');
  });

  tearDown(() => loop.close());

  Future<HandoverPlan> build({
    List<HandoverMember>? people,
  }) async {
    final built = await RoomHandover.build(
      controller: loop.master,
      to: pedroId,
      toName: 'Pedro',
      people: people ??
          const [
            (
              id: pedroId,
              name: 'Pedro',
              naipe: null,
              role: MemberRole.singer,
              audioGranted: false,
            ),
            (
              id: anaId,
              name: 'Ana',
              naipe: NaipeKey(Naipe.soprano),
              role: MemberRole.singer,
              audioGranted: false,
            ),
            (
              id: biaId,
              name: 'Bia',
              naipe: null,
              role: MemberRole.singer,
              audioGranted: false,
            ),
          ],
      state: state,
      formerMasterName: 'Marina',
      formerMasterNaipe: tenor,
      random: Random(7),
    );
    return built.when(success: (p) => p, failure: (f) => fail(f.code));
  }

  String? code<T>(Result<T, Failure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  test('the new master opens the room, the state and the generation', () async {
    final plan = await build();

    final offer = (await RoomHandover.open(pedro, plan.sealedOffer))
        .when(success: (o) => o, failure: (f) => fail(f.code));

    expect(plan.generation, 1);
    expect(offer.generation, 1);
    expect(offer.roomId, loop.room.id.value);
    expect(offer.code, loop.master.roomCode);
    expect(offer.newMasterName, 'Pedro');
    expect(offer.state.stateRevision, 9);
    expect(offer.state.anchorEpochMs, state.anchorEpochMs);
    expect(offer.state.loopStartMs, 41000);
    expect(offer.state.loopEndMs, 72000);
    expect(offer.state.metronomeOn, isTrue);
  });

  test('each other person comes with its naipe and the key it derives',
      () async {
    final plan = await build();

    final offer = (await RoomHandover.open(pedro, plan.sealedOffer))
        .when(success: (o) => o, failure: (f) => fail(f.code));

    expect(offer.people.map((p) => (p.deviceId, p.name, p.naipe)), [
      ('ana', 'Ana', const NaipeKey(Naipe.soprano)),
      ('bia', 'Bia', null),
    ]);
    const newMaster = DeviceId('pedro');
    expect(
        offer.people[0].key, ana.handoverKey(plan.nonces[anaId]!, newMaster));
    expect(
        offer.people[1].key, bia.handoverKey(plan.nonces[biaId]!, newMaster));
    expect(plan.nonces.keys, unorderedEquals([anaId, biaId]));
    expect(plan.nonces[anaId], isNot(plan.nonces[biaId]));
  });

  test('the old master comes with its name, naipe and its own key', () async {
    final plan = await build();

    final offer = (await RoomHandover.open(pedro, plan.sealedOffer))
        .when(success: (o) => o, failure: (f) => fail(f.code));

    expect(offer.formerMaster.deviceId, 'marina');
    expect(offer.formerMaster.name, 'Marina');
    expect(offer.formerMaster.naipe, tenor);
    expect(offer.formerMaster.key, plan.formerMasterKey);
    expect(plan.formerMasterKey.length, 32);
  });

  test('the nonce of each MasterChanged decodes', () async {
    final plan = await build();

    final sent = MasterChangedMessage(
      newMasterDeviceId: 'pedro',
      newMasterName: 'Pedro',
      generation: plan.generation,
      nonce: plan.nonces[anaId]!,
    );
    final decoded = RoomApplicationMessage.tryDecode(sent.encode());

    expect(decoded, isA<MasterChangedMessage>());
    expect((decoded! as MasterChangedMessage).nonce, plan.nonces[anaId]);
  });

  test('someone who dropped is left out of the offer', () async {
    loop.proxies['bia']!.cut();
    await until(() => loop.atMaster('bia')?.sessionKey == null);
    final plan = await build();

    final offer = (await RoomHandover.open(pedro, plan.sealedOffer))
        .when(success: (o) => o, failure: (f) => fail(f.code));

    expect(offer.people.map((p) => p.deviceId), ['ana']);
    expect(plan.nonces.keys, [anaId]);
  });

  test('a tampered offer does not open', () async {
    final plan = await build();
    final tampered = Uint8List.fromList(plan.sealedOffer)..[30] ^= 0x01;

    expect(code(await RoomHandover.open(pedro, tampered)),
        'session.handover-sealed-invalid');
  });

  test('the offer does not open on another person', () async {
    final plan = await build();

    expect(code(await RoomHandover.open(ana, plan.sealedOffer)),
        'session.handover-sealed-invalid');
  });

  test('sealed bytes that are not an offer do not open', () async {
    final junk = (await loop.master.sealFor(pedroId, Uint8List(10)))
        .when(success: (s) => s, failure: (f) => fail(f.code));

    expect(code(await RoomHandover.open(pedro, junk)),
        'session.handover-sealed-invalid');
  });
}
