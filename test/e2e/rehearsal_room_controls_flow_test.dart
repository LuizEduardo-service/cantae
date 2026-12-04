// End-to-end flow for rehearsal-room-controls: loop, metronome and the room
// closing itself (CTL-05, CTL-07, CTL-10, CTL-16, CTL-18, CTL-22, CTL-27,
// CTL-29).
//
// Real pieces: Marina's and Ana's RoomSessionControllers on loopback TCP
// with the real handshake, the real RehearsalHost / RehearsalMember and
// their PlaybackAppliers, ActiveRoom, RoomListening and the
// MasterRoomNotifier / SingerRoomNotifier the screens use. Replaced: mDNS
// (an in-memory Wi‑Fi), the audio engines (they record every call), the
// click file (a fake builder) and the clocks: both phones read one test
// clock. It is frozen while the test acts, so "the same instant" is exact,
// and ticks with real time while the loop repeats by itself (the jumps are
// real timers set from that clock).
//
// What can go wrong: a repetition needs a network message, or the two
// phones jump at different instants; "Desligar loop" restarts the song or
// the two phones disagree on where it goes on; the metronome reaches one
// phone only or at another instant; one phone's click volume changes the
// other's; a stopped room never warns or never closes, or a singer is told
// the master ended it.
//
// Artifact: every check prints a `[controls-e2e] ...` line with the
// instants and positions each engine received.
import 'dart:async';
import 'dart:io';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/fake_click_track_builder.dart';
import '../fixtures/room_fakes.dart';
import '../fixtures/room_loopback.dart';
import '../fixtures/room_phones.dart';

const _t0 = 1800000000000;
const _clickId = 'metronome';

void _step(String line) {
  // ignore: avoid_print
  print('[controls-e2e] $line');
}

/// The engine calls that move the timeline (not the per-track volumes),
/// from index [from] on.
List<String> _timeline(RoomPhone phone, [int from = 0]) => phone.engine.calls
    .sublist(from)
    .where((c) => !c.startsWith('volume:'))
    .toList();

/// The instants at which [phone] starts the section again: each `playAt`
/// right after a seek to [loopStartMs].
List<int> _loopStarts(RoomPhone phone, int from, int loopStartMs) {
  final calls = _timeline(phone, from);
  return [
    for (var i = 0; i + 1 < calls.length; i++)
      if (calls[i] == 'seekAllTo:$loopStartMs' &&
          calls[i + 1].startsWith('playAt:'))
        int.parse(calls[i + 1].substring('playAt:'.length)),
  ];
}

int? _lastPlayAt(RoomPhone phone, int from) => _timeline(phone, from)
    .where((c) => c.startsWith('playAt:'))
    .map((c) => int.parse(c.substring('playAt:'.length)))
    .lastOrNull;

String? _lastSeek(RoomPhone phone, int from) =>
    _timeline(phone, from).where((c) => c.startsWith('seekAllTo:')).lastOrNull;

/// Messages Ana received from the room, apart from the clock probes.
int _roomMessages(ReceivedMessages messages) =>
    messages.all.where((e) => e.$2 is! ClockProbeMessage).length;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'Marina loops 0:10–0:20 with Ana: three repetitions at the same '
      'instants with no message, "Desligar loop" goes on from the room '
      'position, the metronome reaches both, each click volume stays on its '
      'phone, and the stopped room warns at 25 min and closes at 30 min',
      () async {
    final bus = RoomBus();
    final tmp = Directory.systemTemp.createTempSync('controls_e2e_');
    final base = aveVerumIn(tmp);
    final aveVerum = Song(
      id: base.id,
      name: base.name,
      author: base.author,
      tracks: base.tracks,
      playbackTrack: base.playbackTrack,
      lyrics: base.lyrics,
      metronomeConfig: const MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
    );
    Future<RoomPhone> phone(String id) => RoomPhone.start(
          bus,
          id,
          tmp,
          rehearsalClock: true,
          // Frequent ticks: probes and the inactivity check run on them.
          probeInterval: const Duration(milliseconds: 100),
          probeTimeout: const Duration(seconds: 2),
          clickBuilder: FakeClickTrackBuilder(),
        );
    final marina = await phone('marina');
    final ana = await phone('ana');
    Timer? ticker;
    ReceivedMessages? received;
    addTearDown(() async {
      ticker?.cancel();
      await received?.cancel();
      await ana.dispose();
      await marina.dispose();
      await bus.close();
      await deleteSoon(tmp);
    });
    void setClock(int ms) {
      marina.nowMs = ms;
      ana.nowMs = ms;
    }

    /// Both clocks follow real time from [fromMs] on.
    void tickFrom(int fromMs) {
      final watch = Stopwatch()..start();
      ticker = Timer.periodic(const Duration(milliseconds: 2), (_) {
        setClock(fromMs + watch.elapsedMilliseconds);
      });
    }

    /// Stops the clocks. The master shifts each singer's state by a clock
    /// offset taken from its last 5 probes; while the clock ticked that can
    /// be 1 ms off, so a few probe rounds on the stopped clock bring it back
    /// to 0 and "the same instant" can be compared exactly.
    Future<void> freeze() async {
      ticker?.cancel();
      ticker = null;
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }

    setClock(_t0);

    // Marina hosts Ave Verum (72 BPM); Ana joins and loads it.
    await marina.host(song: aveVerum);
    marina.container.listen(masterRoomProvider, (_, __) {});
    final master = marina.container.read(masterRoomProvider.notifier);
    final toasts = <String>[];
    final toastSub = master.toasts.listen(toasts.add);
    addTearDown(toastSub.cancel);
    final host = marina.room!.host!;
    await until(() => host.current.localReady,
        reason: 'Marina never loaded the song');
    await ana.joinRoom(marina, 'Ana');
    ana.container.listen(singerRoomProvider, (_, __) {});
    final singer = ana.container.read(singerRoomProvider.notifier);
    RehearsalMember anaMember() => ana.room!.member!;
    await until(() => anaMember().current.load == MemberLoad.ready,
        reason: 'Ana never loaded the song');
    await until(() => host.current.people.single.status == PersonStatus.ready);
    received = ReceivedMessages(ana.room!.controller);
    _step('Marina hosts room ${marina.room!.code} with "${aveVerum.name}" '
        '(72 BPM); Ana joined and loaded it');

    // The click is in both engines from the start, silent (CTL-16).
    expect(marina.engine.calls, contains('add:$_clickId'));
    expect(ana.engine.calls, contains('add:$_clickId'));
    expect(marina.engine.volumes[_clickId], 0.0);
    expect(ana.engine.volumes[_clickId], 0.0);
    _step('click track loaded silent on both engines: '
        'Marina ${marina.engine.volumes[_clickId]}, '
        'Ana ${ana.engine.volumes[_clickId]}');

    // "Iniciar para todos", then the room reaches 0:10.
    expect(master.start().isSuccess, isTrue);
    await until(() => anaMember().current.state?.phase == RoomPhase.playing);
    final anchor =
        host.current.state.anchorEpochMs - host.current.state.anchorPositionMs;
    setClock(anchor + 10000);
    expect(master.loopAction().isSuccess, isTrue);
    expect(host.current.pendingLoopStartMs, 10000);
    await until(() => master.state.loop.label == 'Marcar fim do loop',
        reason: 'the button never read "Marcar fim do loop"');
    _step('Marina marks the start at 0:10 '
        '(button now "${master.state.loop.label}")');

    // At 0:20 "Marcar fim do loop": one state for everyone (CTL-02).
    final loopSetAt = anchor + 20000;
    setClock(loopSetAt);
    final marinaFrom = marina.engine.calls.length;
    final anaFrom = ana.engine.calls.length;
    expect(master.loopAction().isSuccess, isTrue);
    await until(() => anaMember().current.loopStartMs == 10000,
        reason: 'Ana never got the loop');
    await until(() => _loopStarts(ana, anaFrom, 10000).isNotEmpty);
    await until(() => _loopStarts(marina, marinaFrom, 10000).isNotEmpty);
    final messagesAtLoop = _roomMessages(received);
    await until(() => master.state.loop.caption != null);
    await until(
        () => ana.container.read(singerRoomProvider).loopCaption != null);
    expect(master.state.loop.caption, 'Repetindo trecho 0:10–0:20');
    expect(ana.container.read(singerRoomProvider).loopCaption,
        'Repetindo trecho 0:10–0:20 · Mestre: Marina');
    _step('loop 0:10–0:20 set at $loopSetAt; captions "'
        '${master.state.loop.caption}" / "'
        '${ana.container.read(singerRoomProvider).loopCaption}"');

    // The loop repeats by itself on each phone (CTL-05): the wrap at the
    // mark, then a jump every 10 s + 0.5 s breath.
    tickFrom(loopSetAt);
    const cycle = 10000 + RoomPlaybackState.loopBreathMs;
    final expected = [
      for (var k = 0; k < 3; k++)
        loopSetAt + k * cycle + RoomPlaybackState.loopBreathMs,
    ];
    await until(
      () =>
          _loopStarts(marina, marinaFrom, 10000).length >= 3 &&
          _loopStarts(ana, anaFrom, 10000).length >= 3,
      timeout: const Duration(seconds: 40),
      reason: 'the loop did not repeat three times on both phones',
    );
    await freeze();
    final marinaStarts = _loopStarts(marina, marinaFrom, 10000).take(3);
    final anaStarts = _loopStarts(ana, anaFrom, 10000).take(3);
    expect(marinaStarts, expected);
    expect(anaStarts, expected);
    expect(_roomMessages(received), messagesAtLoop,
        reason: 'a repetition needed a network message');
    _step('three repetitions: Marina starts the section at $marinaStarts, '
        'Ana at $anaStarts (expected $expected); Ana received '
        '${_roomMessages(received) - messagesAtLoop} room messages meanwhile');

    // "Desligar loop" 1 s into the section: both go on from 0:11, not from
    // the start of the song (CTL-07).
    final clearAt = expected[2] + 1000;
    setClock(clearAt);
    final marinaClear = marina.engine.calls.length;
    final anaClear = ana.engine.calls.length;
    expect(master.loopAction().isSuccess, isTrue);
    await until(() => anaMember().current.loopStartMs == null,
        reason: 'Ana never got the loop off');
    await until(() => _lastPlayAt(ana, anaClear) != null);
    await until(() => _lastPlayAt(marina, marinaClear) != null);
    expect(host.current.state.hasLoop, isFalse);
    expect(host.current.state.anchorPositionMs, 11000);
    // Each phone seeks to where the room will be when it starts again.
    final resumeAt = _lastPlayAt(marina, marinaClear)!;
    final resumeFrom =
        host.current.state.positionAt(resumeAt, host.current.durationMs);
    expect(resumeFrom, greaterThan(10000), reason: 'not back to 0:00');
    expect(_lastPlayAt(ana, anaClear), resumeAt);
    expect(_lastSeek(marina, marinaClear), 'seekAllTo:$resumeFrom');
    expect(_lastSeek(ana, anaClear), 'seekAllTo:$resumeFrom');
    await until(() => master.state.loop.caption == null);
    expect(master.state.loop.label, 'Marcar início do loop');
    _step(
        '"Desligar loop" at $clearAt: Marina ${_timeline(marina, marinaClear)}'
        ', Ana ${_timeline(ana, anaClear)}; room goes on from '
        '${host.current.state.anchorPositionMs} ms');

    // "Metrônomo ♩ 72": on for everyone, at one instant (CTL-15, CTL-16).
    final metronomeAt = clearAt + 2000;
    setClock(metronomeAt);
    final marinaClick = marina.engine.calls.length;
    final anaClick = ana.engine.calls.length;
    expect(master.toggleMetronome().isSuccess, isTrue);
    await until(() => ana.engine.volumes[_clickId] == 1.0,
        reason: 'the click never sounded on Ana');
    await until(() => marina.engine.volumes[_clickId] == 1.0,
        reason: 'the click never sounded on Marina');
    await until(() => _lastPlayAt(ana, anaClick) != null);
    await until(() => _lastPlayAt(marina, marinaClick) != null);
    expect(_lastPlayAt(ana, anaClick), _lastPlayAt(marina, marinaClick));
    expect(toasts, contains('Metrônomo ligado para todos'));
    await until(() => master.state.showClickRow);
    await until(() => ana.container.read(singerRoomProvider).showClickRow);
    _step('metronome on at $metronomeAt: playAt Marina '
        '${_lastPlayAt(marina, marinaClick)}, Ana ${_lastPlayAt(ana, anaClick)}'
        '; click volume Marina ${marina.engine.volumes[_clickId]}, Ana '
        '${ana.engine.volumes[_clickId]}; toast "${toasts.last}"');

    // Ana turns her click down; Marina's stays at 100 % (CTL-18).
    await singer.setClickVolume(0.3);
    await until(() => ana.engine.volumes[_clickId] == 0.3);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(marina.engine.volumes[_clickId], 1.0);
    expect(master.state.listening.clickVolume, 1.0);
    _step('Ana sets her click to 30 %: Ana '
        '${ana.engine.volumes[_clickId]}, Marina '
        '${marina.engine.volumes[_clickId]}');

    // "Pausar para todos": from here the room is stopped.
    final pausedAt = metronomeAt + 1000;
    setClock(pausedAt);
    expect(master.pause().isSuccess, isTrue);
    await until(() => anaMember().current.state?.phase == RoomPhase.paused);
    expect(master.state.closingSoonText, isNull);

    // 25 min without activity: only the master is warned (CTL-27).
    setClock(pausedAt + const Duration(minutes: 25).inMilliseconds + 100);
    await until(() => master.state.closingSoonText != null,
        reason: 'no warning at 25 min');
    expect(master.state.closingSoonText, 'A sala fecha em 5 min sem atividade');
    expect(ana.container.read(singerRoomProvider).inRoom, isTrue);
    expect(anaMember().current.connection, MemberConnection.synced);
    _step('25 min without activity: Marina sees '
        '"${master.state.closingSoonText}"; Ana still in the room');

    // 30 min: the room closes for everyone, with the inactivity text
    // (CTL-29).
    setClock(pausedAt + const Duration(minutes: 30).inMilliseconds + 100);
    await until(() => marina.room == null,
        reason: 'the room did not close at 30 min');
    await until(() => !ana.container.read(singerRoomProvider).inRoom,
        reason: 'Ana stayed in a closed room');
    final anaState = ana.container.read(singerRoomProvider);
    expect(anaState.endedForInactivity, isTrue);
    expect(anaState.endedText, roomIdleClosedNotice);
    expect(marina.container.read(roomExitNoticeProvider), roomIdleClosedNotice);
    expect(master.state.inRoom, isFalse);
    _step('30 min without activity: room closed; Marina\'s Biblioteca says '
        '"${marina.container.read(roomExitNoticeProvider)}", Ana is told '
        '"${anaState.endedText}"');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
