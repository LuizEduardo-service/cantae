import 'dart:io';

import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/data/session/room_application_message.dart'
    show RoomEndReason;
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/visitor_room_notifier.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/fake_click_track_builder.dart';
import '../../fixtures/room_fakes.dart';
import '../../fixtures/room_loopback.dart' show until;
import '../../fixtures/room_phones.dart';

// Failure modes (VIS-06, 17..21, 27..37, 48):
// - the pill says "Sincronizado" instead of "Visitante", or hides a weak or
//   lost connection;
// - with no song the header shows a song or nothing; with a song it does
//   not say tocando / pausado / parado with the room time, or the time does
//   not move without a loaded song (durationMs 0 clamps it at 0:00);
// - the loop caption is missing or keeps showing without a loop;
// - the audio card shows the wrong state (sem áudio, pedido enviado,
//   liberado + carregando, já tem, falha);
// - "Pedir áudio" / "Cancelar pedido" do not reach the master;
// - the refusal toast is missing or fires twice; "<Mestre> aprovou você
//   como Visitante." is missing, fires for a Visitante request, or fires
//   on every view;
// - "Silenciar" has no toast or leaves the audio on;
// - the room ending (Mestre, 30 min, return failed) keeps the Visitante in
//   the room or says the wrong thing in the Biblioteca;
// - "Sair" leaves the Visitante in the room or the master unaware.
const _manifest = RoomSongManifest(
  songId: 'song-ave-verum',
  songRevision: 0,
  name: 'Ave Verum Corpus',
  author: 'Mozart',
  version: '1',
  tracks: [],
  lyrics: [],
);

RehearsalMemberView _view({
  RoomSongManifest? manifest = _manifest,
  MemberLoad load = MemberLoad.noAudio,
  VisitorAudio audio = VisitorAudio.none,
  RoomPlaybackState? state,
  MemberConnection connection = MemberConnection.synced,
  RoomEndReason? endReason,
}) =>
    RehearsalMemberView(
      manifest: manifest,
      song: null,
      load: load,
      state: state,
      connection: connection,
      endReason: endReason,
      visitor: true,
      audio: audio,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('texts of each state', () {
    VisitorRoomState s(RehearsalMemberView v) =>
        VisitorRoomState(inRoom: true, masterName: 'Marina', view: v);

    test(
        'the pill says "Visitante", or the weak / lost connection '
        '(VIS-17, VIS-18)', () {
      expect(s(_view()).statusLabel, 'Visitante');
      expect(s(_view(connection: MemberConnection.weak)).statusLabel,
          'Conexão fraca');
      expect(s(_view(connection: MemberConnection.offline)).statusLabel,
          '× Sem rede');
      expect(s(_view(connection: MemberConnection.rejoinFailed)).statusLabel,
          '× Sem rede');
    });

    test(
        'no song: "Sala de Marina" and "Aguardando o Mestre escolher a '
        'música" (VIS-19)', () {
      final state = s(_view(manifest: null, load: MemberLoad.waiting));

      expect(state.title, 'Sala de Marina');
      expect(state.headerLine(0), 'Aguardando o Mestre escolher a música');
    });

    test(
        'with a song: its name and "Sala de Marina · tocando / pausado 0:52" '
        'or "· parado" (VIS-20)', () {
      RoomPlaybackState at(RoomPhase phase) =>
          RoomPlaybackState(songId: 'song-ave-verum', phase: phase);

      expect(s(_view()).title, 'Ave Verum Corpus');
      expect(s(_view(state: at(RoomPhase.playing))).headerLine(52000),
          'Sala de Marina · tocando 0:52');
      expect(s(_view(state: at(RoomPhase.paused))).headerLine(52000),
          'Sala de Marina · pausado 0:52');
      expect(s(_view(state: at(RoomPhase.stopped))).headerLine(52000),
          'Sala de Marina · parado');
      expect(s(_view()).headerLine(0), 'Sala de Marina · parado');
    });

    test('a loop shows "Repetindo trecho 0:41–1:12" (VIS-21)', () {
      final looping = s(_view(
          state: const RoomPlaybackState(
        songId: 'song-ave-verum',
        phase: RoomPhase.playing,
        loopStartMs: 41000,
        loopEndMs: 72000,
      )));

      expect(looping.loopCaption, 'Repetindo trecho 0:41–1:12');
      expect(s(_view()).loopCaption, isNull);
    });

    test('the audio card in each state (VIS-28, 29, 32, 35, 37, 48)', () {
      final none = s(_view());
      expect(none.card, VisitorCard.noAudio);
      expect(none.cardTitle, 'Você está sem áudio');

      final asked = s(_view(audio: VisitorAudio.requested));
      expect(asked.card, VisitorCard.requested);
      expect(asked.cardTitle, 'Pedido enviado');

      final loading =
          s(_view(audio: VisitorAudio.granted, load: MemberLoad.loading));
      expect(loading.card, VisitorCard.granted);
      expect(loading.cardTitle, 'Áudio liberado');
      expect(loading.loadingText, 'Carregando a música…');
      expect(loading.ownSongText, isNull);

      final playing =
          s(_view(audio: VisitorAudio.granted, load: MemberLoad.ready));
      expect(playing.card, VisitorCard.granted);
      expect(playing.loadingText, isNull);

      final own = s(_view(audio: VisitorAudio.ownSong, load: MemberLoad.ready));
      expect(own.card, VisitorCard.granted);
      expect(own.cardTitle, 'Áudio liberado');
      expect(own.ownSongText, 'Você já tem esta música.');

      final failed =
          s(_view(audio: VisitorAudio.granted, load: MemberLoad.failed));
      expect(failed.card, VisitorCard.failed);
      expect(failed.cardTitle, 'Não deu para carregar a música.');
    });

    test('a song without timed lyrics says so (VIS-23)', () {
      expect(
          s(_view()).noLyricsText, 'Esta música não tem letra sincronizada.');
      expect(s(_view(manifest: null, load: MemberLoad.waiting)).noLyricsText,
          isNull);
    });

    test(
        'the room ending tells the Biblioteca the same as for the Cantor '
        '(VIS-27)', () {
      expect(
          VisitorRoomState.exitNoticeOf(_view(
              connection: MemberConnection.ended,
              endReason: RoomEndReason.master)),
          'O Mestre encerrou a sala.');
      expect(
          VisitorRoomState.exitNoticeOf(_view(
              connection: MemberConnection.ended,
              endReason: RoomEndReason.inactivity)),
          roomIdleClosedNotice);
      expect(
          VisitorRoomState.exitNoticeOf(
              _view(connection: MemberConnection.rejoinFailed)),
          'Não deu para voltar à sala.');
      expect(VisitorRoomState.exitNoticeOf(_view()), isNull);
      expect(
          VisitorRoomState.exitNoticeOf(
              _view(connection: MemberConnection.offline)),
          isNull);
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
      tmp = await Directory.systemTemp.createTemp('visitor_room_');
      aveVerum = aveVerumIn(tmp);
      marina = await RoomPhone.start(bus, 'marina', tmp,
          clickBuilder: FakeClickTrackBuilder());
      ana = await RoomPhone.start(bus, 'ana', tmp,
          clickBuilder: FakeClickTrackBuilder(),
          overrides: [
            visitorRoomProvider.overrideWith((ref) => VisitorRoomNotifier(ref,
                tick: const Duration(milliseconds: 10))),
          ]);
    });

    tearDown(() async {
      await ana.dispose();
      await marina.dispose();
      await bus.close();
      await deleteSoon(tmp);
    });

    VisitorRoomState state() => ana.container.read(visitorRoomProvider);

    Future<(VisitorRoomNotifier, List<String>)> joined({
      Song? song,
      MemberRole asked = MemberRole.visitor,
    }) async {
      await marina.host(song: song);
      if (song != null) {
        await until(() => marina.room!.host!.current.localReady);
      }
      await ana.joinRoom(marina, 'Ana', memberRole: asked, asVisitor: true);
      await until(() => ana.room!.member!.current.visitor,
          reason: 'the access message never arrived');
      // The song data comes right after the access message.
      if (song != null) {
        await until(() => ana.room!.member!.current.load != MemberLoad.waiting);
      }
      ana.container.listen(visitorRoomProvider, (_, __) {});
      final n = ana.container.read(visitorRoomProvider.notifier);
      final toasts = <String>[];
      n.toasts.listen(toasts.add);
      return (n, toasts);
    }

    AudioAccess masterSees() => marina.room!.host!.current.people.single.audio;

    test(
        'without audio the header follows the room clock with no loaded '
        'song (VIS-20, VIS-40)', () async {
      final (n, _) = await joined(song: aveVerum);
      await until(() => state().load == MemberLoad.noAudio);
      expect(state().inRoom, isTrue);
      expect(state().card, VisitorCard.noAudio);
      expect(state().title, 'Ave Verum Corpus');

      marina.room!.host!.start();
      await until(() => state().phase == RoomPhase.playing,
          reason: 'the Visitante never got the room state');
      final anchor = state().view!.state!.anchorEpochMs;
      ana.nowMs = anchor + 52000;
      await until(() => n.position.value == 52000,
          reason: 'the position did not follow the room');
      expect(state().headerLine(n.position.value),
          'Sala de Marina · tocando 0:52');
      expect(ana.engine.calls, isNot(contains('load:song-ave-verum')));
    });

    test(
        '"Pedir áudio" reaches the master; "Cancelar pedido" withdraws it '
        '(VIS-29, VIS-30)', () async {
      final (n, _) = await joined(song: aveVerum);
      await until(() => marina.room!.host!.current.people.isNotEmpty);

      await n.requestAudio();
      expect(state().card, VisitorCard.requested);
      await until(() => masterSees() == AudioAccess.requested,
          reason: 'the request never reached the master');

      await n.cancelAudioRequest();
      expect(state().card, VisitorCard.noAudio);
      await until(() => masterSees() == AudioAccess.none,
          reason: 'the cancel never reached the master');
    });

    test(
        'a refusal goes back to "Você está sem áudio" with "Marina não '
        'liberou o áudio." once (VIS-33)', () async {
      final (n, toasts) = await joined(song: aveVerum);
      await n.requestAudio();
      await until(() => masterSees() == AudioAccess.requested);

      final id = marina.room!.host!.current.people.single.id;
      expect(marina.room!.host!.refuseAudio(id).isSuccess, isTrue);

      await until(() => state().card == VisitorCard.noAudio);
      await until(() => toasts.contains('Marina não liberou o áudio.'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(toasts.where((t) => t == 'Marina não liberou o áudio.'),
          hasLength(1));
    });

    test(
        'a grant loads the song as "Áudio liberado"; "Silenciar" silences '
        'with its toasts (VIS-32, VIS-35)', () async {
      final (n, toasts) = await joined(song: aveVerum);
      await n.requestAudio();
      await until(() => masterSees() == AudioAccess.requested);

      final id = marina.room!.host!.current.people.single.id;
      expect(marina.room!.host!.grantAudio(id).isSuccess, isTrue);

      await until(() => state().load == MemberLoad.ready,
          reason: 'the granted Visitante never loaded the song');
      expect(state().card, VisitorCard.granted);
      expect(state().cardTitle, 'Áudio liberado');
      expect(state().loadingText, isNull);
      expect(ana.engine.calls, contains('load:song-ave-verum'));

      await n.toggleSilence();
      expect(state().listening.silenced, isTrue);
      expect(ana.engine.volumes.values.every((v) => v == 0), isTrue);
      await n.toggleSilence();
      expect(state().listening.silenced, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(
          toasts, containsAllInOrder(['Áudio silenciado', 'Áudio de volta']));
    });

    test(
        'a Visitante with audio hears the room click while the master has '
        'the metronome on (VIS-34)', () async {
      final withTempo = Song(
        id: aveVerum.id,
        name: aveVerum.name,
        author: aveVerum.author,
        tracks: aveVerum.tracks,
        playbackTrack: aveVerum.playbackTrack,
        lyrics: aveVerum.lyrics,
        metronomeConfig: const MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
      );
      await joined(song: withTempo);
      final id = marina.room!.host!.current.people.single.id;
      expect(marina.room!.host!.grantAudio(id).isSuccess, isTrue);
      await until(() => state().load == MemberLoad.ready,
          reason: 'the granted Visitante never loaded the song');
      expect(ana.engine.volumes[metronomeTrackId] ?? 0, 0);

      expect(marina.room!.host!.toggleMetronome().isSuccess, isTrue);
      await until(() => (ana.engine.volumes[metronomeTrackId] ?? 0) > 0,
          reason: 'the Visitante never heard the click');
      expect(state().listening.clickOutput, greaterThan(0));

      expect(marina.room!.host!.toggleMetronome().isSuccess, isTrue);
      await until(() => ana.engine.volumes[metronomeTrackId] == 0,
          reason: 'the click kept playing after the master turned it off');
      expect(state().listening.clickOutput, 0);
    });

    test(
        'a granted song that fails to load: "Não deu para carregar a '
        'música."; "Tentar de novo" loads it (VIS-37)', () async {
      ana.engine.loadError = const FileSystemException();
      final (n, _) = await joined(song: aveVerum);
      final id = marina.room!.host!.current.people.single.id;
      expect(marina.room!.host!.grantAudio(id).isSuccess, isTrue);

      await until(() => state().card == VisitorCard.failed,
          reason: 'the failure was not shown');
      expect(state().cardTitle, 'Não deu para carregar a música.');

      ana.engine.loadError = null;
      await n.retryLoad();
      await until(() => state().load == MemberLoad.ready);
      expect(state().card, VisitorCard.granted);
    });

    test(
        'a Cantor request approved as Visitante: "Marina aprovou você como '
        'Visitante." once (VIS-06)', () async {
      final (n, toasts) = await joined(asked: MemberRole.singer);

      await until(() => toasts.isNotEmpty, reason: 'no toast');
      await n.requestAudio();
      await n.cancelAudioRequest();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(toasts.where((t) => t == 'Marina aprovou você como Visitante.'),
          hasLength(1));
    });

    test('a Visitante request gets no "aprovou você" toast (VIS-06)', () async {
      final (n, toasts) = await joined();

      await n.requestAudio();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(toasts, isNot(contains('Marina aprovou você como Visitante.')));
    });

    test(
        'the master ends the room: out of the room with "O Mestre encerrou a '
        'sala." (VIS-27)', () async {
      final (_, toasts) = await joined(song: aveVerum);
      await until(() => marina.room!.host!.current.people.isNotEmpty);

      await marina.rooms.close();

      await until(() => !state().inRoom, reason: 'the Visitante stayed');
      expect(state().exitNotice, 'O Mestre encerrou a sala.');
      expect(toasts, contains('O Mestre encerrou a sala.'));
      expect(ana.room, isNull);
    });

    test('"Sair" leaves and tells the master (VIS-26)', () async {
      final (n, _) = await joined(song: aveVerum);
      final departures = <String>[];
      marina.room!.host!.departures.listen(departures.add);
      await until(() => marina.room!.host!.current.people.isNotEmpty);

      await n.leave();

      expect(state().inRoom, isFalse);
      expect(state().exitNotice, isNull);
      expect(ana.room, isNull);
      await until(() => departures.contains('Ana'));
    });

    test('with no room as a Visitante the screen is out of the room', () {
      ana.container.listen(visitorRoomProvider, (_, __) {});
      expect(state().inRoom, isFalse);
    });
  });
}
