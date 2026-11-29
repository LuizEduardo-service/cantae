import 'dart:io';

import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

// Failure modes (REH-09, 10, 11, 27, 37, 38, 40, 41, 45, 46, 50, 55, 56, 68):
// - with no song the singer sees nothing, or a song name;
// - a load failure says nothing, or "Tentar de novo" does not ask again;
// - the position does not follow the room in this phone's clock, or
//   keeps ticking while paused;
// - the naipe prompt is missing before a choice, the choice does not
//   reach the master, the engine or the toast;
// - a song without timed lyrics shows an empty area instead of the
//   sentence;
// - the pill says the wrong state (synced / weak / no network), or a drop
//   stops the audio, or the card says "continua tocando" while paused,
//   or the attempt number is missing, or "Reconectar agora" is not there;
// - a failed return does not say so;
// - the master ending the room leaves the singer in it with no toast;
// - "Sair" leaves the singer in the room or the audio playing.
RehearsalMemberView _view({
  MemberLoad load = MemberLoad.ready,
  MemberConnection connection = MemberConnection.synced,
  RoomPhase phase = RoomPhase.playing,
  int attempt = 0,
}) =>
    RehearsalMemberView(
      manifest: null,
      song: null,
      load: load,
      state: RoomPlaybackState(songId: 'song-ave-verum', phase: phase),
      connection: connection,
      attempt: attempt,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('texts of each state', () {
    SingerRoomState s(RehearsalMemberView v) =>
        SingerRoomState(inRoom: true, masterName: 'Marina', view: v);

    test('the pill follows the connection (REH-40, REH-41, REH-45)', () {
      expect(s(_view()).statusLabel, 'Sincronizado');
      expect(s(_view(connection: MemberConnection.weak)).statusLabel,
          'Conexão fraca');
      expect(s(_view(connection: MemberConnection.offline)).statusLabel,
          '× Sem rede');
      expect(s(_view(connection: MemberConnection.rejoinFailed)).statusLabel,
          '× Sem rede');
    });

    test(
        'offline while playing: "Seu áudio continua tocando", the body, the '
        'attempt and "Reconectar agora" (REH-45, REH-46)', () {
      final state = s(_view(connection: MemberConnection.offline, attempt: 3));

      expect(state.offline, isTrue);
      expect(state.offlineTitle, 'Seu áudio continua tocando');
      expect(
          state.offlineBody,
          'A faixa já está no aparelho. Pausas do Mestre chegam quando a '
          'rede voltar.');
      expect(state.attemptLine, 'Reconectando… tentativa 3');
      expect(state.primaryLabel, 'Reconectar agora');
    });

    test('offline while paused: "Seu áudio está pausado." (REH-68)', () {
      final state = s(
          _view(connection: MemberConnection.offline, phase: RoomPhase.paused));

      expect(state.offlineTitle, 'Seu áudio está pausado.');
    });

    test('a failed return says so (REH-50)', () {
      final state = s(_view(connection: MemberConnection.rejoinFailed));

      expect(state.rejoinFailed, isTrue);
      expect(state.rejoinFailedText, 'Não deu para voltar à sala.');
      expect(state.primaryLabel, isNull);
    });

    test('synced: no card and no primary action', () {
      final state = s(_view());

      expect(state.offline, isFalse);
      expect(state.primaryLabel, isNull);
    });
  });

  group('with a real room', () {
    late RoomBus bus;
    late Directory tmp;
    late Song aveVerum;
    late RoomPhone marina;
    late RoomPhone ana;

    setUp(() async {
      bus = RoomBus();
      tmp = await Directory.systemTemp.createTemp('singer_room_');
      aveVerum = aveVerumIn(tmp);
      marina = await RoomPhone.start(bus, 'marina', tmp);
      ana = await RoomPhone.start(bus, 'ana', tmp, overrides: [
        singerRoomProvider.overrideWith((ref) =>
            SingerRoomNotifier(ref, tick: const Duration(milliseconds: 10))),
      ]);
    });

    tearDown(() async {
      await ana.dispose();
      await marina.dispose();
      await bus.close();
      await deleteSoon(tmp);
    });

    SingerRoomNotifier notifier() {
      ana.container.listen(singerRoomProvider, (_, __) {});
      return ana.container.read(singerRoomProvider.notifier);
    }

    SingerRoomState state() => ana.container.read(singerRoomProvider);

    Future<SingerRoomNotifier> joined({Song? song}) async {
      await marina.host(song: song);
      if (song != null) {
        await until(() => marina.room!.host!.current.localReady);
      }
      await ana.joinRoom(marina, 'Ana');
      return notifier();
    }

    Future<void> ready() => until(() => state().load == MemberLoad.ready,
        reason: 'Ana never loaded the song');

    // Regression: the received song was saved but the Biblioteca kept its
    // cached list, so the song showed only after restarting the app.
    test('a received song shows in the Biblioteca once ready (REH-04)',
        () async {
      ana.container.listen(songsProvider, (_, __) {});
      expect(await ana.container.read(songsProvider.future), isEmpty);

      await joined(song: aveVerum);
      await ready();

      await until(
        () =>
            ana.container
                .read(songsProvider)
                .valueOrNull
                ?.any((s) => s.id == aveVerum.id) ??
            false,
        reason: 'the Biblioteca never listed the received song',
      );
    });

    test('with no hosted-by-another room the screen is out of the room',
        () async {
      notifier();
      expect(state().inRoom, isFalse);
    });

    test(
        'with no song: "Aguardando o Mestre escolher a música" and '
        '"Mestre: Marina" (REH-11)', () async {
      await joined();

      expect(state().inRoom, isTrue);
      expect(state().masterLine, 'Mestre: Marina');
      expect(state().load, MemberLoad.waiting);
      expect(state().waitingText, 'Aguardando o Mestre escolher a música');
      expect(state().statusLabel, 'Sincronizado');
    });

    test(
        'the song arrives and loads: name, naipes in order, "Escolha seu '
        'naipe", the lyrics', () async {
      await joined(song: aveVerum);
      await ready();

      final s = state();
      expect(s.songName, 'Ave Verum Corpus');
      expect(s.naipeOptions,
          const [NaipeKey(Naipe.soprano), NaipeKey(Naipe.tenor)]);
      expect(s.naipePrompt, 'Escolha seu naipe');
      expect(s.timedLyrics.map((l) => l.text),
          ['Ave verum corpus', 'natum de Maria virgine']);
      expect(s.noLyricsText, isNull);
    });

    test('a song with no timed lyrics says so (REH-38)', () async {
      await joined(
          song: Song(
        id: aveVerum.id,
        name: aveVerum.name,
        author: aveVerum.author,
        tracks: aveVerum.tracks,
      ));
      await ready();

      expect(state().noLyricsText, 'Esta música não tem letra sincronizada.');
    });

    test(
        'a load failure says "Não deu para carregar a música."; "Tentar de '
        'novo" loads it (REH-09, REH-10)', () async {
      ana.engine.loadError = const FileSystemException();
      final n = await joined(song: aveVerum);

      await until(() => state().load == MemberLoad.failed);
      expect(state().loadFailedText, 'Não deu para carregar a música.');

      ana.engine.loadError = null;
      await n.retryLoad();
      await ready();
      expect(state().loadFailedText, isNull);
    });

    test(
        'the position follows the room in this phone clock and stops when '
        'paused (REH-27)', () async {
      final n = await joined(song: aveVerum);
      await ready();
      await until(() =>
          marina.room!.host!.current.people.single.status.name == 'ready');

      marina.room!.host!.start();
      await until(() => state().phase == RoomPhase.playing);
      final anchor = state().view!.state!.anchorEpochMs;
      ana.nowMs = anchor + 52000;
      await until(() => n.position.value == 52000);
      expect(state().durationMs, 178000);

      marina.room!.host!.pause();
      await until(() => state().phase == RoomPhase.paused);
      final paused = n.position.value;
      ana.nowMs = anchor + 90000;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(n.position.value, paused);
    });

    test(
        'a naipe reaches the engine, the master and the toast; mix and '
        'silence too (REH-31, REH-32, REH-34, REH-36)', () async {
      final n = await joined(song: aveVerum);
      final toasts = <String>[];
      n.toasts.listen(toasts.add);
      await ready();

      await n.chooseNaipe(const NaipeKey(Naipe.tenor));
      await n.setMix(0.7);
      expect(state().listening.naipe, const NaipeKey(Naipe.tenor));
      expect(state().naipePrompt, isNull);
      expect(ana.engine.volumes['t-tenor'], 0.7);
      expect(ana.engine.volumes['t-soprano'], closeTo(0.3, 1e-9));
      await until(() =>
          marina.room!.host!.current.people.single.naipe ==
          const NaipeKey(Naipe.tenor));

      await n.toggleSilence();
      expect(state().listening.silenced, isTrue);
      expect(ana.engine.volumes.values.every((v) => v == 0), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(toasts, ['Naipe: Tenor', 'Áudio silenciado']);
    });

    test(
        'a drop keeps the audio and shows no network with the attempt '
        '(REH-45, REH-46)', () async {
      final n = await joined(song: aveVerum);
      await ready();
      // The stopped state answering "ready" is applied asynchronously; under
      // load its pause/seek could land after the clear below.
      await until(() => ana.engine.calls.contains('seekAllTo:0'),
          reason: 'stopped state never applied');
      ana.engine.clear();
      final offline = <SingerRoomState>[];
      ana.container.listen(singerRoomProvider, (_, s) {
        if (s.offline) offline.add(s);
      });

      // The connection closes with no "room ended", like a Wi‑Fi drop.
      await marina.room!.controller.endRoom();

      await until(() => offline.isNotEmpty, reason: 'the drop was not seen');
      expect(offline.first.statusLabel, '× Sem rede');
      expect(offline.first.primaryLabel, 'Reconectar agora');
      expect(offline.first.offlineTitle, 'Seu áudio está pausado.');
      await until(() => offline.any((s) => s.view!.attempt >= 1),
          reason: 'no attempt was counted');
      expect(offline.last.attemptLine,
          'Reconectando… tentativa ${offline.last.view!.attempt}');
      expect(ana.engine.calls.where((c) => !c.startsWith('volume:')), isEmpty);
      await n.reconnectNow();
    });

    test(
        'the master ends the room: out of the room with "O Mestre encerrou a '
        'sala." (REH-55)', () async {
      final n = await joined(song: aveVerum);
      final toasts = <String>[];
      n.toasts.listen(toasts.add);
      await until(() => marina.room!.host!.current.people.isNotEmpty);

      await marina.rooms.close();

      await until(() => !state().inRoom, reason: 'the singer stayed');
      expect(state().ended, isTrue);
      expect(toasts, contains('O Mestre encerrou a sala.'));
      expect(ana.room, isNull);
      expect(ana.engine.calls, contains('stop'));
    });

    test('"Sair" leaves, tells the master and stops the audio (REH-56)',
        () async {
      final n = await joined(song: aveVerum);
      final departures = <String>[];
      marina.room!.host!.departures.listen(departures.add);
      await until(() => marina.room!.host!.current.people.isNotEmpty);

      await n.leave();

      expect(state().inRoom, isFalse);
      expect(state().ended, isFalse);
      expect(ana.room, isNull);
      expect(ana.engine.calls, contains('stop'));
      await until(() => departures.contains('Ana'));
    });
  });
}
