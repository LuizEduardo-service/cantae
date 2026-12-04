import 'dart:io';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

// Failure modes, the master's notifier with Visitantes (VIS-08, VIS-11,
// VIS-14, VIS-16, VIS-31, VIS-32, VIS-33):
// - a request does not say which role it asks for;
// - "Aprovar como visitante" admits the person as Cantor;
// - an audio request shows no toast, or a repeated one shows two;
// - "Liberar áudio" / "Recusar" never reach the Visitante;
// - a Visitante is offered in "Passar mestre";
// - a Visitante without audio reads as "ainda carregando" in the header.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RoomBus bus;
  late Directory tmp;
  late Song aveVerum;
  final phones = <RoomPhone>[];
  final singers = <HandSinger>[];

  setUp(() async {
    bus = RoomBus();
    tmp = await Directory.systemTemp.createTemp('master_room_visitor_');
    aveVerum = aveVerumIn(tmp);
  });

  tearDown(() async {
    for (final s in singers) {
      await s.dispose();
    }
    singers.clear();
    for (final p in phones) {
      await p.dispose();
    }
    phones.clear();
    await bus.close();
    await deleteSoon(tmp);
  });

  Future<RoomPhone> phone() async {
    final p = await RoomPhone.start(
      bus,
      'marina',
      tmp,
      probeTimeout: const Duration(milliseconds: 20),
      overrides: [
        masterRoomProvider.overrideWith(
          (ref) =>
              MasterRoomNotifier(ref, tick: const Duration(milliseconds: 10)),
        ),
      ],
    );
    phones.add(p);
    return p;
  }

  MasterRoomNotifier notifier(RoomPhone p) {
    p.container.listen(masterRoomProvider, (_, __) {});
    return p.container.read(masterRoomProvider.notifier);
  }

  MasterRoomState state(RoomPhone p) => p.container.read(masterRoomProvider);

  Future<HandSinger> join(
    RoomPhone p,
    String name, {
    MemberRole memberRole = MemberRole.singer,
    Future<void> Function(ParticipantId id)? approve,
  }) async {
    final s = await HandSinger.join(bus, p.room!, name,
        memberRole: memberRole, approve: approve);
    singers.add(s);
    return s;
  }

  RehearsalPerson? row(RoomPhone p, String name) =>
      state(p).view?.people.where((x) => x.name == name).firstOrNull;

  test(
      'each request carries its role; "Aprovar como visitante" admits a '
      'Cantor request as Visitante (VIS-08, VIS-11)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final roles = <MemberRole>[];

    await join(p, 'Ana', approve: (id) async {
      await until(() => state(p).requests.isNotEmpty);
      roles.add(state(p).requests.single.memberRole);
      await n.approve(id, asVisitor: true);
    });
    await join(p, 'Bia', memberRole: MemberRole.visitor, approve: (id) async {
      await until(() => state(p).requests.isNotEmpty);
      roles.add(state(p).requests.single.memberRole);
      await n.approve(id);
    });

    expect(roles, [MemberRole.singer, MemberRole.visitor]);
    await until(() => row(p, 'Ana') != null && row(p, 'Bia') != null);
    expect(row(p, 'Ana')!.role, MemberRole.visitor);
    expect(row(p, 'Bia')!.role, MemberRole.visitor);
    expect(
        p.room!.controller.currentSnapshot!.participants
            .firstWhere((s) => s.id == const ParticipantId('ana'))
            .memberRole,
        MemberRole.visitor);
  });

  test(
      'an audio request shows "Ana pediu áudio." once; "Liberar áudio" '
      'reaches Ana (VIS-31, VIS-32)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final toasts = <String>[];
    n.toasts.listen(toasts.add);
    final ana = await join(p, 'Ana', memberRole: MemberRole.visitor);

    await ana.send(const AudioRequestMessage());
    await ana.send(const AudioRequestMessage());
    await until(() => row(p, 'Ana')?.audio == AudioAccess.requested);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(toasts.where((t) => t == 'Ana pediu áudio.'), hasLength(1));

    expect(n.grantAudio(ana.id).isSuccess, isTrue);
    await until(() => row(p, 'Ana')?.audio == AudioAccess.granted);
    await until(() => ana.messages
        .of<RoomAccessMessage>()
        .any((m) => m.audio == AudioAccessGrant.granted));
  });

  test('"Recusar" tells Ana and the row goes back to no audio (VIS-33)',
      () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final ana = await join(p, 'Ana', memberRole: MemberRole.visitor);
    await ana.send(const AudioRequestMessage());
    await until(() => row(p, 'Ana')?.audio == AudioAccess.requested);

    expect(n.refuseAudio(ana.id).isSuccess, isTrue);

    await until(() => row(p, 'Ana')?.audio == AudioAccess.none);
    await until(() => ana.messages
        .of<RoomAccessMessage>()
        .any((m) => m.audio == AudioAccessGrant.refused));
  });

  test(
      'Visitantes are never offered in "Passar mestre", and the header '
      'counts only Mestre and Cantores (VIS-14, VIS-16)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    await until(() => state(p).view?.localReady ?? false);
    final pedro = await join(p, 'Pedro');
    final ana = await join(p, 'Ana', memberRole: MemberRole.visitor);
    await join(p, 'Bia', memberRole: MemberRole.visitor);
    await pedro.ready();
    // Ana has audio and the song ready; Bia has no audio.
    await ana.send(const AudioRequestMessage());
    await until(() => row(p, 'Ana')?.audio == AudioAccess.requested);
    expect(n.grantAudio(ana.id).isSuccess, isTrue);
    await ana.ready();
    await until(() => row(p, 'Ana')?.status == PersonStatus.ready);
    await until(() => state(p).passMasterCandidates.isNotEmpty);

    expect(state(p).passMasterCandidates.map((c) => c.name), ['Pedro']);
    expect(state(p).summaryAt(0), '2 de 2 prontos');
    expect(row(p, 'Bia')!.status, PersonStatus.loading);
  });
}
