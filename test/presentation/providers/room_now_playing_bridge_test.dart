import 'dart:async';
import 'dart:io';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/audio/playback_remote.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/background_audio_providers.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_now_playing_bridge.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:cantae/presentation/providers/visitor_room_notifier.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

// Failure modes (REH-59, REH-60, REH-61, REH-62, REH-63):
// - nothing is published once the song is loaded, or it lacks the song
//   name, "Sala de <Mestre>", the duration or whether it plays;
// - something is published before the song is loaded;
// - the master's Pausar / Tocar acts only on the master's phone instead of
//   the whole room;
// - the singer's Pausar / Tocar pauses the singer's engine or sends
//   anything to the room, instead of silencing this phone only;
// - a seek from the lock screen moves the room;
// - the notification stays after leaving or ending the room.
// - (VIS-39) a Visitante without audio gets a notification; a Visitante
//   with audio gets none, or its Pausar / Tocar moves the room instead of
//   silencing this phone;
// - (CTL-43) after "Passar mestre" the lock screen still names the old
//   master, or Tocar / Pausar still act for everyone on the old master's
//   phone (or only on this phone on the new master's).
class _FakeRemote implements PlaybackRemote {
  final published = <NowPlaying>[];
  var clears = 0;
  final _commands = StreamController<RemoteCommand>.broadcast();

  NowPlaying get last => published.last;

  Future<void> send(RemoteCommand command) async {
    _commands.add(command);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  @override
  void publish(NowPlaying info) => published.add(info);

  @override
  void clear() => clears++;

  @override
  Stream<RemoteCommand> get commands => _commands.stream;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RoomBus bus;
  late Directory tmp;
  late Song aveVerum;
  late _FakeRemote marinaRemote;
  late _FakeRemote anaRemote;
  late RoomPhone marina;
  late RoomPhone ana;

  setUp(() async {
    bus = RoomBus();
    tmp = await Directory.systemTemp.createTemp('room_now_playing_');
    aveVerum = aveVerumIn(tmp);
    marinaRemote = _FakeRemote();
    anaRemote = _FakeRemote();
    marina = await RoomPhone.start(bus, 'marina', tmp, overrides: [
      playbackRemoteProvider.overrideWithValue(marinaRemote),
    ]);
    ana = await RoomPhone.start(bus, 'ana', tmp, overrides: [
      playbackRemoteProvider.overrideWithValue(anaRemote),
    ]);
  });

  tearDown(() async {
    await ana.dispose();
    await marina.dispose();
    await bus.close();
    await deleteSoon(tmp);
  });

  void bridge(RoomPhone p) =>
      p.container.listen(roomNowPlayingBridgeProvider, (_, __) {});

  RoomPhase masterPhase() => marina.room!.host!.current.state.phase;

  group('on the master', () {
    test(
        'publishes the song, "Sala de Marina", the duration and the phase '
        'once loaded (REH-59)', () async {
      await marina.host(song: aveVerum);
      bridge(marina);

      await until(() => marinaRemote.published.isNotEmpty);
      expect(marinaRemote.last.title, 'Ave Verum Corpus');
      expect(marinaRemote.last.subtitle, 'Sala de Marina');
      expect(marinaRemote.last.durationMs, 178000);
      expect(marinaRemote.last.playing, isFalse);
    });

    test('publishes nothing before a song is loaded', () async {
      await marina.host();
      bridge(marina);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(marinaRemote.published, isEmpty);
    });

    test('Tocar / Pausar run for everyone (REH-60)', () async {
      final room = await marina.host(song: aveVerum);
      bridge(marina);
      await until(() => room.host!.current.localReady);
      final pedro = await HandSinger.join(bus, room, 'Pedro');
      addTearDown(pedro.dispose);
      await pedro.ready();
      await until(() => room.host!.current.readyCount == 2);

      await marinaRemote.send(const RemotePlay());
      await until(() => masterPhase() == RoomPhase.playing);
      await until(() => marinaRemote.last.playing);

      await marinaRemote.send(const RemotePause());
      await until(() => masterPhase() == RoomPhase.paused);
      await until(() => pedro.messages
          .of<RoomPlaybackStateMessage>()
          .any((m) => m.state.phase == RoomPhase.paused));
      await until(() => !marinaRemote.last.playing);
    });

    test('a seek is ignored (REH-62)', () async {
      final room = await marina.host(song: aveVerum);
      bridge(marina);
      await until(() => room.host!.current.localReady);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final before = room.host!.current.state;
      marina.engine.clear();

      await marinaRemote.send(const RemoteSeek(60000));

      final after = room.host!.current.state;
      expect(after.stateRevision, before.stateRevision);
      expect(after.anchorPositionMs, 0);
      expect(marina.engine.calls.where((c) => c.startsWith('seek')), isEmpty);
    });

    test('ending the room clears the notification (REH-63)', () async {
      final room = await marina.host(song: aveVerum);
      bridge(marina);
      await until(() => room.host!.current.localReady);

      await marina.container.read(masterRoomProvider.notifier).end();

      await until(() => marinaRemote.clears > 0);
    });
  });

  group('on the singer', () {
    Future<void> joinedAndReady() async {
      final room = await marina.host(song: aveVerum);
      await until(() => room.host!.current.localReady);
      await ana.joinRoom(marina, 'Ana');
      bridge(ana);
      await until(() => anaRemote.published.isNotEmpty,
          reason: 'nothing published on the singer');
    }

    test('publishes the song and "Sala de Marina" (REH-59)', () async {
      await joinedAndReady();

      expect(anaRemote.last.title, 'Ave Verum Corpus');
      expect(anaRemote.last.subtitle, 'Sala de Marina');
      expect(anaRemote.last.durationMs, 178000);
    });

    test(
        'Pausar / Tocar silence and bring back this phone only, the room '
        'keeps playing (REH-61)', () async {
      await joinedAndReady();
      marina.room!.host!.start();
      await until(
          () => ana.room!.member!.current.state?.phase == RoomPhase.playing);
      await until(() => anaRemote.last.playing);
      ana.engine.clear();

      await anaRemote.send(const RemotePause());
      await until(
          () => ana.container.read(singerRoomProvider).listening.silenced);
      expect(ana.engine.volumes.values.every((v) => v == 0), isTrue);
      expect(ana.engine.calls.every((c) => c.startsWith('volume:')), isTrue);
      expect(masterPhase(), RoomPhase.playing);
      await until(() => !anaRemote.last.playing);

      await anaRemote.send(const RemotePlay());
      await until(
          () => !ana.container.read(singerRoomProvider).listening.silenced);
      expect(ana.engine.volumes.values.every((v) => v == 1), isTrue);
      expect(masterPhase(), RoomPhase.playing);
      await until(() => anaRemote.last.playing);
    });

    test('a seek is ignored (REH-62)', () async {
      await joinedAndReady();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      ana.engine.clear();

      await anaRemote.send(const RemoteSeek(60000));

      expect(ana.engine.calls, isEmpty);
    });

    test('leaving clears the notification (REH-63)', () async {
      await joinedAndReady();

      await ana.container.read(singerRoomProvider.notifier).leave();

      await until(() => anaRemote.clears > 0);
    });
  });

  group('on a Visitante', () {
    Future<void> joinedAsVisitor() async {
      final room = await marina.host(song: aveVerum);
      await until(() => room.host!.current.localReady);
      await ana.joinRoom(marina, 'Ana', memberRole: MemberRole.visitor);
      await until(() => ana.room!.member!.current.load == MemberLoad.noAudio);
      ana.container.listen(visitorRoomProvider, (_, __) {});
      bridge(ana);
    }

    test('without audio nothing is published (VIS-39)', () async {
      await joinedAsVisitor();
      marina.room!.host!.start();
      await until(
          () => ana.room!.member!.current.state?.phase == RoomPhase.playing);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(anaRemote.published, isEmpty);
    });

    test(
        'with audio: the song and "Sala de Marina"; Pausar / Tocar silence '
        'and bring back this phone only (VIS-39)', () async {
      await joinedAsVisitor();
      final host = marina.room!.host!;
      expect(host.grantAudio(host.current.people.single.id).isSuccess, isTrue);
      await until(() => ana.room!.member!.current.load == MemberLoad.ready);
      await until(
          () => host.current.people.single.status == PersonStatus.ready);
      host.start();
      await until(
          () => anaRemote.published.isNotEmpty && anaRemote.last.playing,
          reason: 'nothing published on the Visitante with audio');
      expect(anaRemote.last.title, 'Ave Verum Corpus');
      expect(anaRemote.last.subtitle, 'Sala de Marina');
      ana.engine.clear();

      await anaRemote.send(const RemotePause());
      // The Tela do Visitante shows "Voltar o áudio" at once.
      expect(
          ana.container.read(visitorRoomProvider).listening.silenced, isTrue);
      expect(ana.engine.volumes.values.every((v) => v == 0), isTrue);
      expect(ana.engine.calls.every((c) => c.startsWith('volume:')), isTrue);
      expect(masterPhase(), RoomPhase.playing);
      await until(() => !anaRemote.last.playing);

      await anaRemote.send(const RemotePlay());
      expect(
          ana.container.read(visitorRoomProvider).listening.silenced, isFalse);
      expect(ana.engine.volumes.values.every((v) => v == 1), isTrue);
      expect(masterPhase(), RoomPhase.playing);
      await until(() => anaRemote.last.playing);
    });

    test(
        'a Cantor request approved as Visitante: Pausar silences this phone '
        'only (VIS-06, VIS-39)', () async {
      final room = await marina.host(song: aveVerum);
      await until(() => room.host!.current.localReady);
      // The bridge follows Ana as a Cantor first, then switches (VIS-06).
      bridge(ana);
      await ana.joinRoom(marina, 'Ana', asVisitor: true); // a Cantor request
      await until(() => ana.room!.member!.current.load == MemberLoad.noAudio);
      ana.container.listen(visitorRoomProvider, (_, __) {});
      final host = marina.room!.host!;
      expect(host.grantAudio(host.current.people.single.id).isSuccess, isTrue);
      await until(() => ana.room!.member!.current.load == MemberLoad.ready);
      await until(
          () => host.current.people.single.status == PersonStatus.ready);
      host.start();
      await until(
          () => anaRemote.published.isNotEmpty && anaRemote.last.playing,
          reason: 'nothing published on the Visitante with audio');

      await anaRemote.send(const RemotePause());
      expect(
          ana.container.read(visitorRoomProvider).listening.silenced, isTrue);
      expect(masterPhase(), RoomPhase.playing);
    });
  });

  test(
      'after "Passar mestre" both say "Sala de Ana"; Tocar / Pausar act for '
      'everyone only on Ana, and only on this phone on Marina (CTL-43)',
      () async {
    final room = await marina.host(song: aveVerum);
    await until(() => room.host!.current.localReady);
    await ana.joinRoom(marina, 'Ana');
    await until(() => ana.room!.member!.current.load == MemberLoad.ready);
    await until(
        () => room.host!.current.people.single.status == PersonStatus.ready);
    bridge(marina);
    bridge(ana);
    expect(room.host!.start().isSuccess, isTrue);
    await until(() =>
        marinaRemote.published.isNotEmpty &&
        marinaRemote.last.playing &&
        anaRemote.published.isNotEmpty &&
        anaRemote.last.playing);

    expect((await marina.rooms.handOver(const ParticipantId('ana'))).isSuccess,
        isTrue);

    await until(() => anaRemote.last.subtitle == 'Sala de Ana',
        reason: 'the new master still shows the old room name');
    await until(() => marinaRemote.last.subtitle == 'Sala de Ana',
        reason: 'the old master still shows its own room');
    final atAna = ana.room!.host!;
    expect(marina.room!.role, RoomRole.member);

    await marinaRemote.send(const RemotePause());
    await until(() => marina.room!.listening!.state.silenced);
    expect(atAna.current.state.phase, RoomPhase.playing,
        reason: 'the old master paused the room');

    await anaRemote.send(const RemotePause());
    await until(() => atAna.current.state.phase == RoomPhase.paused,
        reason: 'the new master did not pause for everyone');
  });
}
