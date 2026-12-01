import 'dart:async';
import 'dart:io';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/recording_audio_engine.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

// Failure modes (REH-07, 11, 12, 13, 16, 17, 21, 23, 39, 43, 53, 54, 57, 70):
// - with no hosted room the screen still shows a room;
// - with no song the start is offered, or nothing says to pick one;
// - "Iniciar para todos" works before this phone loaded the song, or does
//   not say why it is off; or stays off while a singer is still loading;
// - the header counts wrong (the master not counted, a dropped person
//   counted) or does not name who is loading;
// - the primary action and header disagree with the room phase, or the
//   position does not follow the clock while playing ("Tocando · 0:52 de
//   2:58") or keeps ticking while paused;
// - "Trocar música" offered while playing, or a song change goes through
//   while playing;
// - a track that does not open here leaves the start on, with no message;
// - a weak connection shows no banner, or the banner names nobody;
// - a person who left stays, or no toast says who left;
// - the master's own naipe / mix / silence never reach the engine;
// - the Pessoas / Letra tab does not switch;
// - join requests are not listed, or approving does not let them in;
// - "Encerrar" leaves the room open, the audio playing or the singers
//   uninformed.
// - (CTL-36) the naipe and mix chosen on one room screen are lost when the
//   screen is built again on the same room (each screen kept its own
//   listening), or the room's listening outlives the room.
class _GatedEngine extends RecordingAudioEngine {
  final gate = Completer<void>();

  @override
  Future<void> loadSong(Song song) async {
    await gate.future;
    return super.loadSong(song);
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RoomBus bus;
  late Directory tmp;
  late Song aveVerum;
  final phones = <RoomPhone>[];
  final singers = <HandSinger>[];

  setUp(() async {
    bus = RoomBus();
    tmp = await Directory.systemTemp.createTemp('master_room_');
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

  Future<RoomPhone> phone({
    RecordingAudioEngine? engine,
    Duration probeInterval = const Duration(hours: 1),
  }) async {
    final p = await RoomPhone.start(
      bus,
      'marina',
      tmp,
      engine: engine,
      probeInterval: probeInterval,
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

  Future<HandSinger> singer(RoomPhone p, String name) async {
    final s = await HandSinger.join(bus, p.room!, name);
    singers.add(s);
    return s;
  }

  MasterRoomNotifier notifier(RoomPhone p) {
    p.container.listen(masterRoomProvider, (_, __) {});
    return p.container.read(masterRoomProvider.notifier);
  }

  MasterRoomState state(RoomPhone p) => p.container.read(masterRoomProvider);

  Future<void> loaded(RoomPhone p) => until(
        () => state(p).view?.localReady ?? false,
        reason: 'the master never loaded the song',
      );

  test('with no hosted room the screen is out of the room', () async {
    final p = await phone();
    notifier(p);

    expect(state(p).inRoom, isFalse);
  });

  test(
      'with no song: start off with "Escolha a música do ensaio", the song '
      'can be picked (REH-11)', () async {
    final p = await phone();
    await p.host();
    notifier(p);

    final s = state(p);
    expect(s.inRoom, isTrue);
    expect(s.code, matches(RegExp(r'^\d{4}$')));
    expect(s.song, isNull);
    expect(s.actionLabel, 'Iniciar para todos');
    expect(s.actionEnabled, isFalse);
    expect(s.actionBlockedReason, 'Escolha a música do ensaio');
    expect(s.canChangeSong, isTrue);
  });

  test(
      'while this phone loads, "Iniciar para todos" is off with "Carregando '
      'a música neste aparelho" (REH-16)', () async {
    final engine = _GatedEngine()..durationOnLoad = 178000;
    final p = await phone(engine: engine);
    await p.host(song: aveVerum);
    final n = notifier(p);
    await until(() => state(p).song != null);

    expect(state(p).actionEnabled, isFalse);
    expect(state(p).actionBlockedReason, 'Carregando a música neste aparelho');
    expect(n.start().isSuccess, isFalse);

    engine.gate.complete();
    await loaded(p);
    expect(state(p).actionEnabled, isTrue);
    expect(state(p).actionBlockedReason, isNull);
  });

  test(
      'ready here with a singer still loading: "2 de 3 prontos · Pedro ainda '
      'carregando" and the start is on (REH-07, REH-17)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    notifier(p);
    await loaded(p);
    final ana = await singer(p, 'Ana');
    await singer(p, 'Pedro');
    await ana.ready();

    await until(() => state(p).summaryAt(0).startsWith('2 de 3'));
    expect(state(p).summaryAt(0), '2 de 3 prontos · Pedro ainda carregando');
    expect(state(p).actionLabel, 'Iniciar para todos');
    expect(state(p).actionEnabled, isTrue);
  });

  test('everyone ready: "N de N prontos" with no name', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    notifier(p);
    await loaded(p);
    final ana = await singer(p, 'Ana');
    await ana.ready();

    await until(() => state(p).summaryAt(0) == '2 de 2 prontos');
  });

  test(
      'start → "Pausar para todos", "Tocando · 0:52 de 2:58" from the clock, '
      'no "Trocar música" (REH-13, REH-21)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    await loaded(p);

    expect(n.start().isSuccess, isTrue);
    await until(() => state(p).phase == RoomPhase.playing);
    final anchor = state(p).view!.state.anchorEpochMs;
    p.nowMs = anchor + 52000;
    await until(() => n.position.value == 52000,
        reason: 'the position did not follow the clock');

    final s = state(p);
    expect(s.actionLabel, 'Pausar para todos');
    expect(s.actionEnabled, isTrue);
    expect(s.canChangeSong, isFalse);
    expect(s.summaryAt(n.position.value), 'Tocando · 0:52 de 2:58');
    final refused = await n.chooseSong(null);
    expect(refused.isSuccess, isFalse);
    expect(state(p).song?.id, 'song-ave-verum');
  });

  test(
      'pause → "Continuar para todos", "Pausado · m:ss de 2:58", the '
      'position stops, "Trocar música" is back (REH-12, REH-23)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    await loaded(p);
    n.start();
    await until(() => state(p).phase == RoomPhase.playing);

    await n.primary();
    await until(() => state(p).phase == RoomPhase.paused);

    final s = state(p);
    expect(s.actionLabel, 'Continuar para todos');
    expect(s.canChangeSong, isTrue);
    final paused = n.position.value;
    expect(s.summaryAt(paused), 'Pausado · 0:00 de 2:58');
    p.nowMs = DateTime.now().millisecondsSinceEpoch + 60000;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(n.position.value, paused);

    await n.primary();
    await until(() => state(p).phase == RoomPhase.playing);
    expect(state(p).actionLabel, 'Pausar para todos');
  });

  test(
      'a track that does not open here: message, start off, "Trocar música" '
      'on (REH-70)', () async {
    final engine = RecordingAudioEngine()
      ..loadError = const FileSystemException();
    final p = await phone(engine: engine);
    await p.host(song: aveVerum);
    notifier(p);

    await until(() => state(p).localLoadFailed);
    expect(state(p).actionEnabled, isFalse);
    expect(state(p).actionBlockedReason,
        'Uma faixa desta música não abre neste aparelho.');
    expect(state(p).canChangeSong, isTrue);
  });

  test('a weak connection shows the banner naming the person (REH-43)',
      () async {
    final p = await phone(probeInterval: const Duration(milliseconds: 30));
    await p.host(song: aveVerum);
    notifier(p);
    await singer(p, 'Pedro'); // never answers the probes

    await until(() => state(p).weakBanner != null);
    expect(
        state(p).weakBanner,
        'Pedro está com conexão fraca. O áudio já carregou e continua '
        'tocando. Peça para chegar perto do roteador.');
  });

  test('a person who leaves goes and a toast says so (REH-57)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final toasts = <String>[];
    n.toasts.listen(toasts.add);
    final ana = await singer(p, 'Ana');
    await until(() => state(p).view?.people.isNotEmpty ?? false);

    await ana.send(const LeaveRoomMessage());

    await until(() => toasts.contains('Ana saiu da sala.'));
    await until(() => state(p).view!.people.isEmpty);
  });

  test(
      "the master's own naipe, mix and silence reach the engine, with "
      'toasts; options in S/C/T/B order (REH-29, REH-31, REH-36)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final toasts = <String>[];
    n.toasts.listen(toasts.add);
    await loaded(p);

    expect(state(p).naipeOptions,
        const [NaipeKey(Naipe.soprano), NaipeKey(Naipe.tenor)]);
    await n.chooseNaipe(const NaipeKey(Naipe.tenor));
    await n.setMix(0.8);
    expect(state(p).listening.naipe, const NaipeKey(Naipe.tenor));
    expect(state(p).listening.mix, 0.8);
    expect(p.engine.volumes['t-tenor'], 0.8);
    expect(p.engine.volumes['t-playback'], closeTo(0.2, 1e-9));

    await n.toggleSilence();
    expect(state(p).listening.silenced, isTrue);
    expect(p.engine.volumes.values.every((v) => v == 0), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(toasts, ['Naipe: Tenor', 'Áudio silenciado']);
  });

  test('Pessoas / Letra switches the tab (REH-39)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);

    expect(state(p).tab, MasterTab.people);
    n.selectTab(MasterTab.lyrics);
    expect(state(p).tab, MasterTab.lyrics);
  });

  test('a song picked while stopped becomes the room song (REH-12)', () async {
    final p = await phone();
    await p.host();
    final n = notifier(p);

    final chosen = await n.chooseSong(aveVerum);

    expect(chosen.isSuccess, isTrue);
    await until(() => state(p).song?.id == 'song-ave-verum');
  });

  test('join requests are listed and approving lets the person in', () async {
    final p = await phone();
    final room = await p.host();
    notifier(p);
    final ana = HandSinger.join(bus, room, 'Ana');

    await until(() => state(p).requests.isNotEmpty);
    expect(state(p).requests.single.name, 'Ana');
    // HandSinger.join approves on its own; the request then goes away.
    singers.add(await ana);
    await until(() => state(p).requests.isEmpty);
    expect(state(p).view!.people.single.name, 'Ana');
  });

  test(
      '"Encerrar" closes the room, stops the audio and the singers hear it '
      'ended (REH-54)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final n = notifier(p);
    final ana = await singer(p, 'Ana');

    await n.end();

    expect(state(p).inRoom, isFalse);
    expect(p.room, isNull);
    expect(p.engine.calls, contains('stop'));
    await ana.messages.next<RoomEndedMessage>();
  });

  test('closing the room elsewhere takes the screen out of the room', () async {
    final p = await phone();
    await p.host();
    notifier(p);

    await p.rooms.close();

    expect(state(p).inRoom, isFalse);
  });

  test(
      'the naipe and mix chosen on the room screen are kept by a screen '
      'built later on the same room (CTL-36)', () async {
    final p = await phone();
    await p.host(song: aveVerum);
    final first = p.container.listen(masterRoomProvider, (_, __) {});
    final n = p.container.read(masterRoomProvider.notifier);
    await loaded(p);
    await n.chooseNaipe(const NaipeKey(Naipe.tenor));
    await n.setMix(0.8);

    first.close();
    await p.container.pump();
    final again = notifier(p);
    await Future<void>.delayed(Duration.zero);

    expect(identical(again, n), isFalse, reason: 'a new screen');
    expect(state(p).listening.naipe, const NaipeKey(Naipe.tenor));
    expect(state(p).listening.mix, 0.8);
    expect(p.engine.volumes['t-tenor'], 0.8);
    expect(p.room!.listening!.state.naipe, const NaipeKey(Naipe.tenor));
  });

  test("the room's listening is disposed with the room (CTL-36)", () async {
    final p = await phone();
    final room = await p.host();
    var done = false;
    room.listening!.toasts.listen(null, onDone: () => done = true);

    await p.rooms.close();

    await until(() => done, reason: 'the listening was not disposed');
  });
}
