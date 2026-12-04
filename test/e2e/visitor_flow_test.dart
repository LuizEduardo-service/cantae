// End-to-end flow for the Visitante (VIS-01, VIS-03, VIS-05, VIS-20,
// VIS-32, VIS-34, VIS-36, VIS-40, VIS-41, VIS-42, VIS-45).
//
// Real pieces: Marina's and Ana's RoomSessionControllers on loopback TCP
// with the real handshake, the real RehearsalHost / RehearsalMember,
// ActiveRoom, JoinRoomNotifier (Ana asks as Visitante), MasterRoomNotifier
// and, on Ana's phone, the real app (router, Tela do Visitante) over an
// in-memory database. Replaced: mDNS (one in-memory Wi‑Fi), the audio
// engines (they record every call) and the clocks (both phones read one
// test clock, so "the same instant" is exact).
//
// What can go wrong: the request goes out as Cantor; Ana lands on the
// Tela do Cantor; without audio Ana's phone asks for a track, receives a
// chunk, loads or saves the song, or its header stays still; a forged track
// request, naipe choice or playback state from Ana changes the room or
// sends a byte; after "Liberar áudio" Ana does not load, or starts at
// another instant than Marina; the next song waits for a new request.
//
// Artifact: every check prints a `[visitor-e2e] ...` line.
import 'dart:io';
import 'dart:math';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/presentation/providers/join_room_notifier.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/room_visitor/visitor_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/room_fakes.dart';
import '../fixtures/room_loopback.dart';
import '../fixtures/room_phones.dart';

const _t0 = 1800000000000;

final _log = <String>[];
void _step(String line) {
  final entry = '[visitor-e2e] $line';
  _log.add(entry);
  // ignore: avoid_print
  print(entry);
}

/// The engine calls that move the timeline (not the per-track volumes).
List<String> _timeline(RoomPhone phone) =>
    phone.engine.calls.where((c) => !c.startsWith('volume:')).toList();

Song _ubiCaritasIn(Directory tmp) {
  final random = Random(7);
  final file = File('${tmp.path}/library/ubi.mp3')
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.generate(2500, (_) => random.nextInt(256)));
  return Song(
    id: 'song-ubi-caritas',
    name: 'Ubi Caritas',
    author: 'Maurice Duruflé',
    tracks: [
      SongTrack(id: 't-ubi-soprano', filePath: file.path, naipe: Naipe.soprano),
    ],
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Ana follows Marina as Visitante without audio, forged messages do '
      'nothing, she asks for audio, plays with Marina and gets the next '
      'song without asking', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('visitor_e2e_');
    final aveVerum = aveVerumIn(tmp);
    final ubiCaritas = _ubiCaritasIn(tmp);
    const anaId = ParticipantId('ana');

    late RoomPhone marina;
    late RoomPhone ana;
    late MasterRoomNotifier master;
    late ReceivedMessages atAna;
    late ReceivedMessages atMarina;
    final masterToasts = <String>[];
    await tester.runAsync(() async {
      marina = await RoomPhone.start(
        bus,
        'marina',
        tmp,
        rehearsalClock: true,
        probeInterval: const Duration(milliseconds: 500),
        probeTimeout: const Duration(seconds: 3),
      );
      ana = await RoomPhone.start(bus, 'ana', tmp, rehearsalClock: true);
      marina.nowMs = _t0;
      ana.nowMs = _t0;
      await marina.host(song: aveVerum);
      marina.container.listen(masterRoomProvider, (_, __) {});
      master = marina.container.read(masterRoomProvider.notifier);
      master.toasts.listen(masterToasts.add);
      await until(() => marina.room!.host!.current.localReady);
      atMarina = ReceivedMessages(marina.room!.controller);

      // Entrar em sala: "Entrar como" starts on Cantor; Ana picks
      // Visitante (VIS-01, VIS-03).
      ana.container.listen(joinRoomProvider, (_, __) {});
      final join = ana.container.read(joinRoomProvider.notifier);
      await join.start(displayName: 'Ana');
      await until(() => ana.container.read(joinRoomProvider).rooms.isNotEmpty);
      expect(
          ana.container.read(joinRoomProvider).memberRole, MemberRole.singer);
      join
        ..setMemberRole(MemberRole.visitor)
        ..setCode(marina.room!.code!);
      final submitting = join.submitCode();
      ParticipantSession? pending() =>
          marina.room!.controller.currentSnapshot?.participants
              .where((p) => p.state == ParticipantState.pendingApproval)
              .firstOrNull;
      await until(() => pending() != null);
      expect(pending()!.memberRole, MemberRole.visitor);
      _step('Ana asked to enter as ${pending()!.memberRole.name} '
          '("Entrar como" started on Cantor)');
      await master.approve(pending()!.id);
      await submitting;
      expect(ana.container.read(joinRoomProvider).outcome, JoinOutcome.joined);
      atAna = ReceivedMessages(ana.room!.controller);
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await atAna.cancel();
        await atMarina.cancel();
        await ana.dispose();
        await marina.dispose();
        await bus.close();
        await deleteSoon(tmp);
      });
    });

    // Ana's phone opens the Tela do Visitante (VIS-05).
    final router = ana.container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: ana.container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
    router.goNamed('room-member');
    await _settle(tester, () => find.text('Ave Verum Corpus'));
    expect(find.text('Você está sem áudio'), findsOneWidget);
    expect(find.byType(VisitorRoomScreen), findsOneWidget);
    expect(find.text('Visitante'), findsOneWidget);
    _step('Ana is on the Tela do Visitante: "Visitante", "Ave Verum '
        'Corpus", "Você está sem áudio"');

    // Marina starts: Ana's header and lyrics follow the room clock, and
    // her engine and library get nothing (VIS-20, VIS-40, VIS-45).
    marina.engine.clear();
    expect(master.start().isSuccess, isTrue);
    await _until(
        tester, () => marina.engine.calls.any((c) => c.startsWith('playAt:')));
    final marinaStart = _instant(marina);
    marina.nowMs = ana.nowMs = marinaStart + 52000;
    await _until(tester,
        () => ana.room!.member!.current.state?.phase == RoomPhase.playing);
    // The header ticks on the screen's timer.
    for (var i = 0;
        i < 100 &&
            find.text('Sala de Marina · tocando 0:52').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    final header = find.byWidgetPredicate((w) =>
        w is Text &&
        (w.data ?? w.textSpan?.toPlainText() ?? '')
            .startsWith('Sala de Marina'));
    expect(find.text('Sala de Marina · tocando 0:52'), findsOneWidget,
        reason:
            'header: ${header.evaluate().map((e) => (e.widget as Text).textSpan?.toPlainText() ?? (e.widget as Text).data).toList()}, '
            'state ${ana.room!.member!.current.state?.anchorEpochMs} '
            '${ana.room!.member!.current.state?.anchorPositionMs}, marina $marinaStart');
    expect(find.text('natum de Maria virgine'), findsOneWidget);
    expect(_timeline(ana), isEmpty);
    expect(atMarina.of<TrackRequestMessage>(), isEmpty);
    expect(atAna.of<ChunkDataMessage>(), isEmpty);
    expect(ana.root.listSync(recursive: true), isEmpty);
    _step('Marina started at playAt=$marinaStart; 52 s later Ana shows '
        '"Sala de Marina · tocando 0:52" with the second line; Ana engine '
        '${_timeline(ana)}, track requests ${atMarina.of<TrackRequestMessage>().length}, '
        'chunks received ${atAna.of<ChunkDataMessage>().length}, files '
        '${ana.root.listSync(recursive: true).length}');

    // Forged messages from Ana's phone change nothing (VIS-41, VIS-42).
    await tester.runAsync(() async {
      final controller = ana.room!.controller;
      final revision = ana.room!.member!.current.manifest!.songRevision;
      for (final forged in <RoomApplicationMessage>[
        TrackRequestMessage(
          songId: aveVerum.id,
          songRevision: revision,
          trackIds: const ['t-soprano', 't-tenor', 't-playback'],
        ),
        NaipeChoiceMessage(songId: aveVerum.id, naipe: Naipe.tenor),
        RoomPlaybackStateMessage(RoomPlaybackState(
          songId: aveVerum.id,
          songRevision: revision,
          stateRevision: 999,
        )),
      ]) {
        await controller.sendEnvelope(forged.encode());
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    final anaRow =
        marina.room!.host!.current.people.singleWhere((p) => p.id == anaId);
    expect(marina.room!.host!.current.state.phase, RoomPhase.playing);
    expect(anaRow.naipe, isNull);
    expect(atAna.of<ChunkDataMessage>(), isEmpty);
    expect(ana.root.listSync(recursive: true), isEmpty);
    _step('Ana sent a track request, a naipe choice and a "stopped" state: '
        'room still ${marina.room!.host!.current.state.phase.name}, Ana '
        'naipe ${anaRow.naipe}, chunks received '
        '${atAna.of<ChunkDataMessage>().length}');

    // "Pedir áudio" → "Liberar áudio": Ana loads the song (VIS-32).
    await tester.tap(find.text('Pedir áudio'));
    await _settle(tester, () => find.text('Pedido enviado'));
    await _until(tester, () => masterToasts.contains('Ana pediu áudio.'));
    expect(master.grantAudio(anaId).isSuccess, isTrue);
    await _settle(tester, () => find.text('Silenciar'));
    expect(find.text('Áudio liberado'), findsOneWidget);
    await _until(
      tester,
      () =>
          marina.room!.host!.current.people
              .singleWhere((p) => p.id == anaId)
              .status
              .name ==
          'ready',
    );
    expect(ana.engine.calls, contains('load:song-ave-verum'));
    expect(atAna.of<ChunkDataMessage>(), isNotEmpty);
    _step('Ana asked ("Ana pediu áudio." on Marina), Marina granted: Ana '
        'received ${atAna.of<ChunkDataMessage>().length} chunks and loaded '
        'the song');

    // Same start instant on both engines, every track at full volume
    // (VIS-34).
    marina.nowMs = ana.nowMs = marinaStart + 60000;
    expect(master.pause().isSuccess, isTrue);
    await _until(tester,
        () => ana.room!.member!.current.state?.phase == RoomPhase.paused);
    marina.engine.clear();
    ana.engine.clear();
    expect(master.start().isSuccess, isTrue);
    await _until(
      tester,
      () =>
          marina.engine.calls.any((c) => c.startsWith('playAt:')) &&
          ana.engine.calls.any((c) => c.startsWith('playAt:')),
    );
    expect(_instant(ana), _instant(marina));
    expect(ana.engine.volumes.values.every((v) => v == 1), isTrue);
    _step('start again: Marina playAt=${_instant(marina)}, Ana '
        'playAt=${_instant(ana)} (difference '
        '${_instant(ana) - _instant(marina)} ms); Ana volumes '
        '${ana.engine.volumes}');

    // Ana's engine follows the master's pause and loop (VIS-34).
    final room = marina.room!.host!;
    final zero =
        room.current.state.anchorEpochMs - room.current.state.anchorPositionMs;
    marina.nowMs = ana.nowMs = zero + 70000;
    ana.engine.clear();
    expect(master.pause().isSuccess, isTrue);
    await _until(tester, () => ana.engine.calls.contains('pause'));
    _step('Marina paused: Ana engine ${_timeline(ana)}');

    expect(master.start().isSuccess, isTrue);
    await _until(
        tester, () => ana.engine.calls.any((c) => c.startsWith('playAt:')));
    final playing = room.current.state;
    final zeroAgain = playing.anchorEpochMs - playing.anchorPositionMs;
    final loopStart = playing.anchorPositionMs + 2000;
    marina.nowMs = ana.nowMs = zeroAgain + loopStart;
    expect(master.loopAction().isSuccess, isTrue);
    marina.nowMs = ana.nowMs = zeroAgain + loopStart + 10000;
    marina.engine.clear();
    ana.engine.clear();
    expect(master.loopAction().isSuccess, isTrue);
    bool loops(RoomPhone p) {
      final calls = _timeline(p);
      final at = calls.indexOf('seekAllTo:$loopStart');
      return at >= 0 &&
          at + 1 < calls.length &&
          calls[at + 1].startsWith('playAt:');
    }

    await _until(tester, () => loops(ana) && loops(marina));
    expect(_instant(ana), _instant(marina));
    _step('Marina looped from $loopStart ms: Ana engine ${_timeline(ana)}, '
        'playAt=${_instant(ana)} (Marina ${_instant(marina)})');
    expect(master.loopAction().isSuccess, isTrue); // clears the loop

    // The next song loads without a new request (VIS-36).
    expect(master.pause().isSuccess, isTrue);
    await tester.runAsync(() async {
      expect((await master.chooseSong(ubiCaritas)).isSuccess, isTrue);
    });
    await _until(
        tester, () => ana.engine.calls.contains('load:song-ubi-caritas'));
    await _settle(tester, () => find.text('Ubi Caritas'));
    expect(find.text('Áudio liberado'), findsOneWidget);
    expect(atMarina.of<AudioRequestMessage>(), hasLength(1));
    final songs = (await tester.runAsync(
            () => ana.container.read(songRepositoryProvider).getAll()))!
        .when(success: (s) => s, failure: (f) => fail(f.code));
    _step('Marina chose "Ubi Caritas": Ana loaded it with '
        '${atMarina.of<AudioRequestMessage>().length} audio request in '
        'total; Ana library ${songs.map((s) => s.name).toList()}');

    // ignore: avoid_print
    print(['visitor e2e artifact', ..._log].join('\n'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}

/// The last `playAt:<epochMs>` the engine received.
int _instant(RoomPhone phone) => int.parse(phone.engine.calls
    .lastWhere((c) => c.startsWith('playAt:'))
    .substring('playAt:'.length));

/// Lets real sockets run, pumping frames until [finder] shows something.
Future<void> _settle(WidgetTester tester, Finder Function() finder) async {
  for (var i = 0; i < 750 && finder().evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(finder(), findsWidgets);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _until(WidgetTester tester, bool Function() test) async {
  for (var i = 0; i < 750 && !test(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(test(), isTrue);
}
