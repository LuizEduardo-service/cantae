import 'dart:async';

import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/audio/playback_remote.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/background_audio_providers.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:cantae/presentation/providers/singer_room_notifier.dart';
import 'package:cantae/presentation/screens/room_singer/singer_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/theme/cantae_typography.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/lyric_view.dart';
import 'package:cantae/presentation/widgets/mix_slider.dart';
import 'package:cantae/presentation/widgets/mix_track_row.dart';
import 'package:cantae/presentation/widgets/naipe_selector.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/playback_progress.dart';
import 'package:cantae/presentation/widgets/status_pill.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/room_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

// States of the Tela do Cantor (UI_SPEC §6.10 / §6.10b) and what can go
// wrong:
// - waiting: "Aguardando o Mestre escolher a música" with "Mestre: Marina"
//   (REH-11); loading: says it is loading;
// - load failed: "Não deu para carregar a música." and "Tentar de novo"
//   does not retry (REH-09/10);
// - ready / playing: the PlaybackProgress follows the room but can be
//   dragged (REH-27); only the song naipes, "Escolha seu naipe" (REH-29/
//   30); the LyricView with "Próxima é sua" (REH-37) or "Esta música não tem
//   letra sincronizada." (REH-38); naipe, mix and "Silenciar" do not reach
//   the notifier;
// - "Sincronizado" / "Conexão fraca" / "× Sem rede" pills (REH-40/41/45);
// - offline, playing and paused: the card "Seu áudio continua tocando" or
//   "Seu áudio está pausado.", the body and "Reconectando… tentativa N",
//   and "Reconectar agora" as the one primary action (REH-45/46/68);
// - rejoin failed: "Não deu para voltar à sala." with "Sair" and "Pedir
//   para entrar de novo", which must close the room and open Entrar em
//   sala; "Sair" lands on the Biblioteca with the message (REH-50);
// - "Sair" leaves without asking, or "Continuar na sala" leaves anyway;
//   system back skips the question (REH-56);
// - the master ends the room: the singer stays, or the Biblioteca does not
//   get "O Mestre encerrou a sala." (REH-55);
// - not in a room: the screen stays instead of going to the Biblioteca;
// - toasts not shown; more than one primary; a theme or 360 dp 130 %
//   breaks; a position tick rebuilds more than the progress and the
//   lyrics; the lock screen bridge is not running.
const _ave = Song(
  id: 'ave-verum',
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  tracks: [
    SongTrack(id: 't-s', filePath: 's.mp3', naipe: Naipe.soprano),
    SongTrack(id: 't-t', filePath: 't.mp3', naipe: Naipe.tenor),
    SongTrack(id: 't-b', filePath: 'b.mp3', naipe: Naipe.bass),
  ],
);

const _satbSong = Song(
  id: 'ave-verum',
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  tracks: [
    SongTrack(id: 't-s', filePath: 's.mp3', naipe: Naipe.soprano),
    SongTrack(id: 't-c', filePath: 'c.mp3', naipe: Naipe.contralto),
    SongTrack(id: 't-t', filePath: 't.mp3', naipe: Naipe.tenor),
    SongTrack(id: 't-b', filePath: 'b.mp3', naipe: Naipe.bass),
  ],
);

const _lyrics = [
  LyricLine(text: 'Ave verum corpus', onsetMs: 1000, naipe: Naipe.soprano),
  LyricLine(text: 'natum de Maria', onsetMs: 5000, naipe: Naipe.tenor),
];

RoomSongManifest _manifest({List<LyricLine> lyrics = _lyrics}) =>
    RoomSongManifest(
      songId: 'ave-verum',
      songRevision: 1,
      name: 'Ave Verum Corpus',
      author: 'W. A. Mozart',
      version: '',
      tracks: const [],
      lyrics: lyrics,
    );

SingerRoomState _state({
  MemberLoad load = MemberLoad.ready,
  RoomPhase phase = RoomPhase.stopped,
  MemberConnection connection = MemberConnection.synced,
  int attempt = 0,
  List<LyricLine> lyrics = _lyrics,
  RoomListeningState listening = const RoomListeningState(),
  int? loopStartMs,
  int? loopEndMs,
  bool metronomeOn = false,
  bool clickFailed = false,
  Song song = _ave,
}) =>
    SingerRoomState(
      inRoom: true,
      masterName: 'Marina',
      listening: listening,
      view: RehearsalMemberView(
        manifest: load == MemberLoad.waiting ? null : _manifest(lyrics: lyrics),
        song: load == MemberLoad.ready ? song : null,
        load: load,
        state: RoomPlaybackState(
          songId: 'ave-verum',
          phase: phase,
          loopStartMs: loopStartMs,
          loopEndMs: loopEndMs,
          metronomeOn: metronomeOn,
        ),
        durationMs: load == MemberLoad.ready ? 178000 : 0,
        connection: connection,
        attempt: attempt,
        clickFailed: clickFailed,
      ),
    );

class _FakeSinger extends StateNotifier<SingerRoomState>
    implements SingerRoomNotifier {
  _FakeSinger(super.state);

  final calls = <String>[];
  final positionValue = ValueNotifier<int>(0);
  final toastController = StreamController<String>.broadcast();

  void emit(SingerRoomState next) => state = next;

  @override
  ValueListenable<int> get position => positionValue;

  @override
  Stream<String> get toasts => toastController.stream;

  @override
  Future<void> chooseNaipe(NaipeKey key) async =>
      calls.add('naipe:${key.naipe.name}');

  @override
  Future<void> setMix(double mix) async => calls.add('mix');

  @override
  Future<void> toggleSilence() async => calls.add('silence');

  @override
  Future<void> setSilenced(bool silenced) async =>
      calls.add('silenced:$silenced');

  @override
  Future<void> retryLoad() async => calls.add('retry');

  @override
  Future<void> reconnectNow() async => calls.add('reconnect');

  @override
  Future<void> leave() async {
    calls.add('leave');
    state = SingerRoomState(inRoom: false, masterName: state.masterName);
  }

  @override
  Future<void> setClickVolume(double volume) async => calls.add('clickVolume');

  @override
  Future<void> toggleClickMuted() async => calls.add('clickMuted');
}

class _FakeRemote implements PlaybackRemote {
  final published = <NowPlaying>[];

  @override
  void publish(NowPlaying info) => published.add(info);

  @override
  void clear() {}

  @override
  Stream<RemoteCommand> get commands => const Stream.empty();
}

void main() {
  late _FakeSinger singer;

  /// The system font scale; a test changes it while the room is open.
  final liveScale = ValueNotifier<double>(1);

  Future<void> pump(
    WidgetTester tester,
    SingerRoomState initial, {
    ThemeData? theme,
    double textScale = 1,
    Size size = const Size(800, 2000),
    List<Override> extra = const [],
    bool memberRoom = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          name: 'library',
          builder: (_, __) => const Text('route:library'),
          routes: [
            GoRoute(
              path: 'room/member',
              name: 'room-member',
              builder: (_, __) => const SingerRoomScreen(),
            ),
            GoRoute(
              path: 'room/join',
              name: 'room-join',
              builder: (_, __) => const Text('route:room-join'),
            ),
            GoRoute(
              path: 'room/host',
              name: 'room-host',
              builder: (_, __) => const Text('route:room-host'),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        singerRoomProvider.overrideWith((ref) => singer = _FakeSinger(initial)),
        activeRoomProvider.overrideWith(
          (ref) => FakeActiveRoomNotifier(inRoom: memberRoom),
        ),
        ...extra,
      ],
      child: ValueListenableBuilder<double>(
        valueListenable: liveScale..value = textScale,
        builder: (_, scale, child) => MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        child: MaterialApp.router(
          theme: theme ?? AppTheme.light,
          routerConfig: router,
        ),
      ),
    ));
    router.pushNamed('room-member');
    await tester.pumpAndSettle();
  }

  String? notice(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Text).first))
          .read(roomExitNoticeProvider);

  StatusPill pill(WidgetTester tester) =>
      tester.widget<StatusPill>(find.byType(StatusPill));

  testWidgets(
      'waiting: "Aguardando o Mestre escolher a música", "Mestre: Marina" '
      'and "Sincronizado" (REH-11, REH-40)', (tester) async {
    await pump(tester, _state(load: MemberLoad.waiting));

    expect(find.text('Aguardando o Mestre escolher a música'), findsOneWidget);
    expect(find.text('Mestre: Marina'), findsOneWidget);
    expect(pill(tester).label, 'Sincronizado');
    expect(pill(tester).variant, StatusPillVariant.synced);
    expect(find.byType(PrimaryButton), findsNothing);
    expect(find.byType(PlaybackProgress), findsNothing);
  });

  testWidgets('loading: the song name and that it is loading', (tester) async {
    await pump(tester, _state(load: MemberLoad.loading));

    expect(find.text('Ave Verum Corpus'), findsOneWidget);
    expect(find.text('Carregando a música…'), findsOneWidget);
  });

  testWidgets(
      'load failed: "Não deu para carregar a música." and "Tentar de novo" '
      'retries (REH-09, REH-10)', (tester) async {
    await pump(tester, _state(load: MemberLoad.failed));

    expect(find.text('Não deu para carregar a música.'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    await tester.pump();

    expect(singer.calls, ['retry']);
  });

  testWidgets(
      'ready: read-only progress, only the song naipes and "Escolha seu '
      'naipe" (REH-27, REH-29, REH-30)', (tester) async {
    await pump(tester, _state());

    expect(find.text('Ave Verum Corpus'), findsOneWidget);
    final progress =
        tester.widget<PlaybackProgress>(find.byType(PlaybackProgress));
    expect(progress.onSeek, isNull);
    expect(progress.durationMs, 178000);
    expect(find.text('Escolha seu naipe'), findsOneWidget);
    expect(find.text('Soprano'), findsOneWidget);
    expect(find.text('Tenor'), findsOneWidget);
    expect(find.text('Baixo'), findsOneWidget);
    expect(find.text('Contralto'), findsNothing);
    expect(find.byType(PrimaryButton), findsNothing);
  });

  testWidgets(
      'playing: the progress and the lyrics follow the room, with "Próxima '
      'é sua" for the chosen naipe (REH-27, REH-37)', (tester) async {
    await pump(
      tester,
      _state(
        phase: RoomPhase.playing,
        listening: const RoomListeningState(naipe: NaipeKey(Naipe.tenor)),
      ),
    );
    singer.positionValue.value = 2000;
    await tester.pump();

    expect(find.text('0:02.0'), findsOneWidget);
    expect(find.byType(LyricView), findsOneWidget);
    expect(find.text('Ave verum corpus'), findsOneWidget);
    expect(find.text('Próxima é sua'), findsOneWidget);
    expect(find.text('Escolha seu naipe'), findsNothing);
  });

  // DIV-15: a "Soprano" line is the singer's on Soprano 1 or 2.
  testWidgets('on Soprano 2, a Soprano line is "Próxima é sua"',
      (tester) async {
    await pump(
      tester,
      _state(
        phase: RoomPhase.playing,
        lyrics: const [
          LyricLine(text: 'Ave Maria', onsetMs: 1000, naipe: Naipe.tenor),
          LyricLine(text: 'gratia plena', onsetMs: 5000, naipe: Naipe.soprano),
        ],
        listening: const RoomListeningState(
            naipe: NaipeKey(Naipe.soprano, division: 2)),
      ),
    );
    singer.positionValue.value = 2000;
    await tester.pump();

    expect(find.text('Próxima é sua'), findsOneWidget);
  });

  testWidgets('a song without timed lines says so (REH-38)', (tester) async {
    await pump(tester, _state(lyrics: const []));

    expect(
        find.text('Esta música não tem letra sincronizada.'), findsOneWidget);
    expect(find.byType(LyricView), findsNothing);
  });

  testWidgets('naipe, mix and "Silenciar" reach the room (REH-31, 32, 36)',
      (tester) async {
    await pump(tester, _state());

    await tester.tap(find.text('Tenor'));
    await tester.drag(find.byType(Slider).last, const Offset(-200, 0));
    await tester.tap(find.text('Silenciar'));
    await tester.pump();

    expect(singer.calls, containsAllInOrder(['naipe:tenor', 'mix', 'silence']));
  });

  testWidgets('weak connection: "Conexão fraca" (REH-41)', (tester) async {
    await pump(tester, _state(connection: MemberConnection.weak));

    expect(pill(tester).label, 'Conexão fraca');
    expect(pill(tester).variant, StatusPillVariant.weak);
  });

  testWidgets(
      'offline while playing: "× Sem rede", the card and "Reconectar agora" '
      '(REH-45, REH-46)', (tester) async {
    await pump(
      tester,
      _state(
        phase: RoomPhase.playing,
        connection: MemberConnection.offline,
        attempt: 3,
      ),
    );

    expect(pill(tester).label, '× Sem rede');
    expect(pill(tester).variant, StatusPillVariant.offline);
    expect(find.text('Seu áudio continua tocando'), findsOneWidget);
    expect(
      find.text('A faixa já está no aparelho. Pausas e loops do Mestre '
          'chegam quando a rede voltar.'),
      findsOneWidget,
    );
    expect(find.text('Reconectando… tentativa 3'), findsOneWidget);
    expect(find.byType(MixSlider), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);

    await tester.tap(find.text('Reconectar agora'));
    await tester.pump();
    expect(singer.calls, ['reconnect']);
  });

  testWidgets('offline while paused: "Seu áudio está pausado." (REH-68)',
      (tester) async {
    await pump(
      tester,
      _state(
        phase: RoomPhase.paused,
        connection: MemberConnection.offline,
        attempt: 1,
      ),
    );

    expect(find.text('Seu áudio está pausado.'), findsOneWidget);
    expect(find.text('Seu áudio continua tocando'), findsNothing);
    expect(find.text('Reconectando… tentativa 1'), findsOneWidget);
  });

  testWidgets(
      'rejoin failed: "Pedir para entrar de novo" closes the room and opens '
      'Entrar em sala (REH-50)', (tester) async {
    await pump(tester, _state(connection: MemberConnection.rejoinFailed));

    expect(find.text('Não deu para voltar à sala.'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    await tester.tap(find.text('Pedir para entrar de novo'));
    await tester.pumpAndSettle();

    expect(singer.calls, ['leave']);
    expect(find.text('route:room-join'), findsOneWidget);
  });

  testWidgets(
      'rejoin failed: "Sair" lands on the Biblioteca with "Não deu para '
      'voltar à sala." (REH-50)', (tester) async {
    await pump(tester, _state(connection: MemberConnection.rejoinFailed));

    await tester.tap(find.widgetWithText(SecondaryButton, 'Sair'));
    await tester.pumpAndSettle();

    expect(singer.calls, ['leave']);
    expect(find.text('route:library'), findsOneWidget);
    expect(notice(tester), 'Não deu para voltar à sala.');
  });

  testWidgets(
      '"Sair" asks "Sair da sala? Seu áudio para.", then leaves for the '
      'Biblioteca (REH-56)', (tester) async {
    await pump(tester, _state());

    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(find.text('Sair da sala?'), findsOneWidget);
    expect(find.text('Seu áudio para.'), findsOneWidget);
    expect(singer.calls, isEmpty);

    await tester.tap(find.text('Sair da sala'));
    await tester.pumpAndSettle();

    expect(singer.calls, ['leave']);
    expect(find.text('route:library'), findsOneWidget);
    expect(notice(tester), isNull);
  });

  testWidgets('"Continuar na sala" keeps the room; system back asks too',
      (tester) async {
    await pump(tester, _state());

    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar na sala'));
    await tester.pumpAndSettle();
    expect(singer.calls, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Sair da sala?'), findsOneWidget);
    expect(singer.calls, isEmpty);
  });

  testWidgets(
      'the master ends the room: Biblioteca with "O Mestre encerrou a '
      'sala." (REH-55)', (tester) async {
    await pump(tester, _state(phase: RoomPhase.playing));

    singer.toastController.add('O Mestre encerrou a sala.');
    singer.emit(const SingerRoomState(
      inRoom: false,
      ended: true,
      masterName: 'Marina',
    ));
    await tester.pumpAndSettle();

    expect(find.text('route:library'), findsOneWidget);
    expect(notice(tester), 'O Mestre encerrou a sala.');
    // Shown once, on the Biblioteca, not on the closing screen.
    expect(find.text('O Mestre encerrou a sala.'), findsNothing);
  });

  // Regression (phase 6 review): the screen always wrote "O Mestre
  // encerrou a sala." over the notice of a room closed for inactivity.
  testWidgets(
      'the room closed for inactivity: Biblioteca with "A sala fechou '
      'depois de 30 min sem atividade." (CTL-29)', (tester) async {
    await pump(tester, _state(phase: RoomPhase.paused));

    singer.emit(const SingerRoomState(
      inRoom: false,
      ended: true,
      endedForInactivity: true,
      masterName: 'Marina',
    ));
    await tester.pumpAndSettle();

    expect(find.text('route:library'), findsOneWidget);
    expect(notice(tester), 'A sala fechou depois de 30 min sem atividade.');
  });

  testWidgets('not in a room: goes to the Biblioteca', (tester) async {
    await pump(tester, const SingerRoomState(inRoom: false));

    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('toasts from the room are shown (REH-31)', (tester) async {
    await pump(tester, _state());

    singer.toastController.add('Naipe: Tenor');
    await tester.pump();
    await tester.pump();

    expect(find.text('Naipe: Tenor'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a position tick rebuilds only the progress and the lyrics',
      (tester) async {
    await pump(tester, _state(phase: RoomPhase.playing));
    final rebuilt = <Type>{};
    debugOnRebuildDirtyWidget =
        (element, _) => rebuilt.add(element.widget.runtimeType);
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    singer.positionValue.value = 6000;
    await tester.pump();

    expect(find.text('0:06.0'), findsOneWidget);
    expect(rebuilt, contains(PlaybackProgress));
    expect(rebuilt, contains(LyricView));
    expect(rebuilt, isNot(contains(MixSlider)));
    expect(rebuilt, isNot(contains(NaipeSelector)));
    expect(rebuilt, isNot(contains(StatusPill)));
    expect(rebuilt, isNot(contains(SingerRoomScreen)));
  });

  testWidgets('the lock screen shows the room while the screen is open',
      (tester) async {
    final remote = _FakeRemote();
    await pump(
      tester,
      _state(),
      memberRoom: true,
      extra: [playbackRemoteProvider.overrideWithValue(remote)],
    );

    expect(remote.published, isNotEmpty);
    expect(remote.published.last.title, 'Ave Verum Corpus');
    expect(remote.published.last.subtitle, 'Sala de Marina');
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('fits 360 dp at 130 % in the $name theme', (tester) async {
      for (final state in [
        _state(phase: RoomPhase.playing),
        _state(
          phase: RoomPhase.playing,
          connection: MemberConnection.offline,
          attempt: 12,
        ),
        _state(connection: MemberConnection.rejoinFailed),
      ]) {
        await pump(
          tester,
          state,
          theme: theme,
          textScale: 1.3,
          size: const Size(360, 800),
        );
        expect(tester.takeException(), isNull);
        expect(
            find.byType(PrimaryButton).evaluate().length, lessThanOrEqualTo(1));
      }
    });
  }

  // rehearsal-room-controls (T37). What can go wrong:
  // - the loop is on but the bar shows no section, or the caption does not
  //   say who repeats it (CTL-08);
  // - the "Metrônomo" row is missing while the room metronome is on, stays
  //   when it is off, or its volume and M do not reach this phone (CTL-18);
  // - the click failure is silent (CTL-19);
  // - this phone took the room but the screen stays, or the old master
  //   arriving here is not told who the new master is (CTL-36, CTL-37);
  // - breaks at 360 dp 130 % in a theme.
  group('controls (rehearsal-room-controls)', () {
    testWidgets(
        'loop on: the bar shows the section and "Repetindo trecho 0:41–1:12 '
        '· Mestre: Marina" (CTL-08)', (tester) async {
      await pump(
        tester,
        _state(
          phase: RoomPhase.playing,
          loopStartMs: 41000,
          loopEndMs: 72000,
        ),
      );

      final bar =
          tester.widget<PlaybackProgress>(find.byType(PlaybackProgress));
      expect(bar.loopStartMs, 41000);
      expect(bar.loopEndMs, 72000);
      expect(bar.onSeek, isNull);
      expect(find.text('Repetindo trecho 0:41–1:12 · Mestre: Marina'),
          findsOneWidget);
    });

    testWidgets('no loop: no section and no caption', (tester) async {
      await pump(tester, _state(phase: RoomPhase.playing));

      final bar =
          tester.widget<PlaybackProgress>(find.byType(PlaybackProgress));
      expect(bar.loopStartMs, isNull);
      expect(bar.caption, isNull);
      expect(find.textContaining('Repetindo trecho'), findsNothing);
    });

    testWidgets(
        'the "Metrônomo" row shows only while the room metronome is on and '
        'changes only this phone (CTL-18)', (tester) async {
      await pump(tester, _state(phase: RoomPhase.playing));
      expect(find.byType(MixTrackRow), findsNothing);

      singer.emit(_state(
        phase: RoomPhase.playing,
        metronomeOn: true,
        listening: const RoomListeningState(
          metronomeOn: true,
          clickVolume: 0.7,
          clickMuted: true,
        ),
      ));
      await tester.pump();

      final row = tester.widget<MixTrackRow>(find.byType(MixTrackRow));
      expect(row.label, 'Metrônomo');
      expect(row.volume, 0.7);
      expect(row.muted, isTrue);
      await tester.tap(find.descendant(
        of: find.byType(MixTrackRow),
        matching: find.text('Mudo'),
      ));
      await tester.drag(
        find.descendant(
          of: find.byType(MixTrackRow),
          matching: find.byType(Slider),
        ),
        const Offset(-80, 0),
      );
      await tester.pump();
      expect(singer.calls.first, 'clickMuted');
      expect(singer.calls.skip(1), everyElement('clickVolume'));
      expect(singer.calls.skip(1), isNotEmpty);

      singer.emit(_state(phase: RoomPhase.playing));
      await tester.pump();
      expect(find.byType(MixTrackRow), findsNothing);
    });

    testWidgets(
        'the click could not be prepared: "Metrônomo desligado" with the '
        'reason (CTL-19)', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        _state(phase: RoomPhase.playing, metronomeOn: true, clickFailed: true),
      );

      expect(find.text('Metrônomo desligado'), findsOneWidget);
      expect(
          find.text('Não foi possível preparar o metrônomo.'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.text('Metrônomo desligado'))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      semantics.dispose();
    });

    testWidgets('this phone took the room: the master room opens (CTL-36)',
        (tester) async {
      await pump(tester, _state(phase: RoomPhase.playing));

      singer.emit(_state(phase: RoomPhase.playing).copyWith(goToMaster: true));
      await tester.pumpAndSettle();

      expect(find.text('route:room-host'), findsOneWidget);
      expect(find.text('route:library'), findsNothing);
    });

    testWidgets(
        'the old master arriving here sees "Pedro agora é o Mestre." once '
        '(CTL-37)', (tester) async {
      await pump(tester, _state(), extra: [
        roomRoleNoticeProvider.overrideWith((ref) => 'Pedro agora é o Mestre.'),
      ]);
      await tester.pump();

      expect(find.text('Pedro agora é o Mestre.'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SingerRoomScreen)),
      );
      expect(container.read(roomRoleNoticeProvider), isNull);
      await tester.pump(const Duration(seconds: 3));
    });

    for (final (name, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets(
          'loop caption, metronome row and click failure fit 360 dp at '
          '130 % in the $name theme', (tester) async {
        await pump(
          tester,
          _state(
            phase: RoomPhase.playing,
            loopStartMs: 41000,
            loopEndMs: 72000,
            metronomeOn: true,
            clickFailed: true,
            listening: const RoomListeningState(metronomeOn: true),
          ),
          theme: theme,
          textScale: 1.3,
          size: const Size(360, 800),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(PrimaryButton), findsNothing);
        final mute = find.descendant(
          of: find.byType(MixTrackRow),
          matching: find.text('Ouvir'),
        );
        expect(mute, findsOneWidget);
        final toggle = find.ancestor(of: mute, matching: find.byType(InkWell));
        expect(tester.getSize(toggle.first).height,
            greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
        await tester.scrollUntilVisible(
          find.textContaining('Repetindo trecho'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
  // telas-sala (#14): the layout of §6.10. What can go wrong:
  // - the naipe, the mix or "Silenciar" scroll with the lyrics, a naipe
  //   option is under 56 dp, or the offline / rejoin actions leave the
  //   footer (SAL-06);
  // - the header or the progress scroll away with the lyrics (SAL-07);
  // - the song title is larger than the current line, or "Próxima é sua"
  //   sits under the line it announces (SAL-08);
  // - on a short phone more than one previous line shows, or the current
  //   line ends cut or out of the lyrics area as the song advances (SAL-09);
  // - at a size or scale the naipe, mix or "Silenciar" is off screen
  //   (SAL-10); a size, scale or theme overflows or fails a guideline
  //   (SAL-11).
  group('layout (telas-sala)', () {
    Finder lyricsArea() => find
        .ancestor(of: find.byType(LyricView), matching: find.byType(Scrollable))
        .first;

    Finder inLyrics(Finder finder) =>
        find.descendant(of: lyricsArea(), matching: finder);

    // Failure modes (RLS-01..03): the area shows the card's top (the naipe
    // badge) but none of the line's words; the check passes on the card
    // while the words are out of view.
    // The words of the current line in view: their top inside the lyrics
    // area (RLS-02), and their first line of text whole while the area is
    // at least that tall (RLS-01). At 320x640 and 200 % offline the area is
    // shorter than one line (user decision 2026-12-24).
    void expectWordsInLyrics(WidgetTester tester, String text) {
      final area = tester.getRect(lyricsArea());
      final words = find.text(text);
      final top = tester.getRect(words).top;
      final firstLine = tester
          .renderObject<RenderParagraph>(words)
          .getFullHeightForCaret(const TextPosition(offset: 0));
      expect(top, greaterThanOrEqualTo(area.top - 0.5), reason: text);
      expect(top, lessThan(area.bottom), reason: text);
      if (area.height >= firstLine) {
        expect(top + firstLine, lessThanOrEqualTo(area.bottom + 0.5),
            reason: text);
      }
    }

    // The current line's card whole in the lyrics area. Round 4 (controls,
    // then the mix, then the lyrics): where the naipe options stay open for
    // a one-tap change and leave the area shorter than the card, the words
    // stay in view instead (RLS-03).
    void expectLineInLyrics(WidgetTester tester, Finder card, String text) {
      final area = tester.getRect(lyricsArea());
      final rect = tester.getRect(card);
      if (find.text('Trocar').evaluate().isEmpty && area.height < rect.height) {
        expectWordsInLyrics(tester, text);
        return;
      }
      expect(area, _contains(rect), reason: text);
    }

    // Fully on screen and not cut by any scroll area it sits in.
    void expectFullyVisible(WidgetTester tester, Finder finder, Size screen) {
      final rect = tester.getRect(finder);
      expect(Offset.zero & screen, _contains(rect), reason: '$finder screen');
      final scrollable =
          find.ancestor(of: finder, matching: find.byType(Scrollable));
      for (final element in scrollable.evaluate()) {
        final viewport = tester.getRect(find.byWidget(element.widget));
        expect(viewport, _contains(rect), reason: '$finder viewport');
      }
    }

    for (final (name, state) in [
      (
        'playing with loop, metronome and click failure',
        _state(
          phase: RoomPhase.playing,
          loopStartMs: 41000,
          loopEndMs: 72000,
          metronomeOn: true,
          clickFailed: true,
          listening: const RoomListeningState(metronomeOn: true),
        ),
      ),
      (
        'offline',
        _state(
          phase: RoomPhase.playing,
          connection: MemberConnection.offline,
          attempt: 12,
        ),
      ),
      ('rejoin failed', _state(connection: MemberConnection.rejoinFailed)),
    ]) {
      testWidgets('passes the layout matrix: $name (SAL-11)', (tester) async {
        await expectLayoutMatrix(
          tester,
          (_) => ProviderScope(
            overrides: [
              singerRoomProvider.overrideWith((ref) => _FakeSinger(state)),
              activeRoomProvider.overrideWith(
                (ref) => FakeActiveRoomNotifier(inRoom: false),
              ),
            ],
            child: const SingerRoomScreen(),
          ),
          // The compact layout turns on after a post-frame measurement:
          // check what the person sees then, not the first frame (RLS-03).
          settle: true,
        );
      });
    }

    // Measured with the real Geist font, as on a phone: the square test
    // glyphs are far wider and would wrap every label (the fake-font SAL-11
    // matrices above still check overflow and tap targets at every scale).
    group('real font', () {
      setUpAll(loadGeistFonts);

      testWidgets(
          'the footer holds the naipe (options of 56 dp), the mix, the '
          'metronome row and "Silenciar", below the lyrics (SAL-06)',
          (tester) async {
        await pump(
          tester,
          _state(
            phase: RoomPhase.playing,
            metronomeOn: true,
            listening: const RoomListeningState(metronomeOn: true),
          ),
          size: const Size(390, 844),
        );

        final lyricsBottom = tester.getRect(lyricsArea()).bottom;
        for (final item in [
          find.text('Seu naipe'),
          find.byType(NaipeSelector),
          find.byType(MixSlider),
          find.byType(MixTrackRow),
          find.text('Silenciar'),
        ]) {
          expect(inLyrics(item), findsNothing, reason: '$item');
          expect(tester.getRect(item).top, greaterThanOrEqualTo(lyricsBottom),
              reason: '$item');
        }
        for (final name in ['Soprano', 'Tenor', 'Baixo']) {
          final option = find.ancestor(
              of: find.text(name), matching: find.byType(AnimatedContainer));
          expect(tester.getSize(option).height, greaterThanOrEqualTo(56));
        }
      });

      testWidgets(
          'offline: "Reconectar agora" in the footer; rejoin failed: "Sair" and '
          '"Pedir para entrar de novo" (SAL-06)', (tester) async {
        await pump(
          tester,
          _state(
              phase: RoomPhase.playing, connection: MemberConnection.offline),
          size: const Size(390, 844),
        );
        final reconnect = find.text('Reconectar agora');
        expect(inLyrics(reconnect), findsNothing);
        expect(tester.getRect(reconnect).top,
            greaterThanOrEqualTo(tester.getRect(lyricsArea()).bottom));
        expect(inLyrics(find.byType(NaipeSelector)), findsNothing);

        await pump(
          tester,
          _state(connection: MemberConnection.rejoinFailed),
          size: const Size(390, 844),
        );
        for (final item in [
          find.widgetWithText(SecondaryButton, 'Sair'),
          find.widgetWithText(PrimaryButton, 'Pedir para entrar de novo'),
        ]) {
          expect(inLyrics(item), findsNothing, reason: '$item');
          expect(tester.getRect(item).top,
              greaterThanOrEqualTo(tester.getRect(lyricsArea()).bottom));
        }
      });

      testWidgets(
          'only the lyrics scroll; the header and the progress stay above '
          '(SAL-07)', (tester) async {
        await pump(tester, _state(phase: RoomPhase.playing),
            size: const Size(390, 844));

        final lyricsTop = tester.getRect(lyricsArea()).top;
        for (final item in [
          find.text('Ave Verum Corpus'),
          find.text('Mestre: Marina'),
          find.byType(PlaybackProgress),
        ]) {
          expect(inLyrics(item), findsNothing, reason: '$item');
          expect(tester.getRect(item).bottom, lessThanOrEqualTo(lyricsTop),
              reason: '$item');
        }
        expect(inLyrics(find.byType(LyricView)), findsOneWidget);
      });

      testWidgets(
          'the current line is the largest text; "Próxima é sua" sits above '
          'the line it announces (SAL-08)', (tester) async {
        await pump(
          tester,
          _state(
            phase: RoomPhase.playing,
            listening: const RoomListeningState(naipe: NaipeKey(Naipe.tenor)),
          ),
          size: const Size(390, 844),
        );
        singer.positionValue.value = 2000;
        await tester.pump();

        final current = tester.widget<Text>(find.text('Ave verum corpus'));
        expect(current.style?.fontSize, CantaeTypography.lyricActive.fontSize);
        for (final text in tester.widgetList<Text>(find.byType(Text))) {
          if (identical(text, current)) continue;
          expect(text.style?.fontSize ?? 14, lessThan(current.style!.fontSize!),
              reason: text.data);
        }
        expect(tester.getRect(find.text('Próxima é sua')).bottom,
            lessThanOrEqualTo(tester.getRect(find.text('natum de Maria')).top));
      });

      testWidgets(
          'below 700 dp: one previous line, and each current line stays fully '
          'in the lyrics area as the song advances (SAL-09)', (tester) async {
        // Short lines, so a whole line fits the small lyrics area.
        const lines = [
          LyricLine(text: 'Kyrie', onsetMs: 1000),
          LyricLine(text: 'eleison', onsetMs: 5000),
          LyricLine(text: 'Christe', onsetMs: 9000),
          LyricLine(text: 'Sanctus', onsetMs: 13000),
          LyricLine(text: 'Hosanna', onsetMs: 17000),
        ];
        await pump(
          tester,
          // A banner above the lyrics leaves them a small area.
          _state(phase: RoomPhase.playing, lyrics: lines, clickFailed: true),
          size: const Size(360, 640),
        );

        for (var i = 2; i < lines.length; i++) {
          singer.positionValue.value = lines[i].onsetMs! + 500;
          await tester.pump();
          await tester.pump();

          expect(find.text(lines[i - 2].text), findsNothing, reason: '$i');
          expect(find.text(lines[i - 1].text), findsOneWidget, reason: '$i');
          final card = find
              .ancestor(
                  of: find.text(lines[i].text),
                  matching: find.byType(Container))
              .first;
          expect(tester.getRect(lyricsArea()), _contains(tester.getRect(card)),
              reason: lines[i].text);
        }
      });

      // Real lyric lines, two lines each on a 320 dp phone at 100 % and
      // 130 %, with the naipe detail above each one.
      const ave = [
        LyricLine(
            text: 'Ave, ave verum corpus', onsetMs: 1000, naipe: Naipe.soprano),
        LyricLine(
            text: 'natum de Maria Virgine', onsetMs: 5000, naipe: Naipe.tenor),
        LyricLine(
            text: 'vere passum immolatum', onsetMs: 9000, naipe: Naipe.bass),
        LyricLine(
            text: 'in cruce pro homine', onsetMs: 13000, naipe: Naipe.soprano),
        LyricLine(
            text: 'cujus latus perforatum', onsetMs: 17000, naipe: Naipe.tenor),
      ];
      const tenor = NaipeKey(Naipe.tenor);
      final rehearsing = [
        (
          'a chosen naipe',
          _state(
            phase: RoomPhase.playing,
            lyrics: ave,
            listening: const RoomListeningState(naipe: tenor),
          ),
        ),
        (
          'the metronome on',
          _state(
            phase: RoomPhase.playing,
            lyrics: ave,
            metronomeOn: true,
            listening:
                const RoomListeningState(naipe: tenor, metronomeOn: true),
          ),
        ),
        (
          'no network',
          _state(
            phase: RoomPhase.playing,
            lyrics: ave,
            connection: MemberConnection.offline,
            attempt: 2,
            listening: const RoomListeningState(naipe: tenor),
          ),
        ),
      ];

      for (final size in layoutMatrixSizes) {
        for (final scale in [1.0, 1.3]) {
          final at = '${size.width.toInt()}x${size.height.toInt()} $scale';
          for (final (name, state) in rehearsing) {
            testWidgets(
                'with $name, each current line fits whole in the lyrics area '
                'at $at (SAL-09)', (tester) async {
              await pump(tester, state, size: size, textScale: scale);

              for (final line in ave) {
                singer.positionValue.value = line.onsetMs! + 500;
                await tester.pump();
                await tester.pump();

                expect(tester.takeException(), isNull);
                final card = find
                    .ancestor(
                        of: find.text(line.text),
                        matching: find.byType(Container))
                    .first;
                expectLineInLyrics(tester, card, line.text);
              }
            });

            testWidgets(
                'with $name, the naipe, the mix and "Silenciar" are whole, '
                'one tap away, at $at (SAL-10)', (tester) async {
              await pump(tester, state, size: size, textScale: scale);

              expect(tester.takeException(), isNull);
              expectFullyVisible(tester, find.byType(NaipeSelector), size);
              expectFullyVisible(tester, find.byType(MixSlider), size);
              expectFullyVisible(tester, find.text('Silenciar'), size);
              if (state.showClickRow) {
                expectFullyVisible(tester, find.byType(MixTrackRow), size);
              }
              if (state.offline) {
                expectFullyVisible(tester, find.text('Reconectar agora'), size);
              }
            });
          }

          testWidgets(
              'no naipe yet: the options are whole, one tap away, at $at '
              '(SAL-10)', (tester) async {
            await pump(
              tester,
              _state(phase: RoomPhase.playing, lyrics: ave),
              size: size,
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.byType(NaipeSelector), size);
            if (size.height >= CantaeSpacing.compactScreenHeight) {
              expectFullyVisible(tester, find.byType(MixSlider), size);
              expectFullyVisible(tester, find.text('Silenciar'), size);
            }
          });
        }
      }

      // Bug found in the fix round: "Sair" filled the top line, so the
      // status always took a second line and the lyrics lost 56 dp.
      for (final width in [320.0, 360.0]) {
        testWidgets('"Sair" and the status share the top line at $width dp',
            (tester) async {
          await pump(tester, _state(phase: RoomPhase.playing),
              size: Size(width, 640));

          expect(tester.getCenter(find.byType(StatusPill)).dy,
              closeTo(tester.getCenter(find.byType(NavPill)).dy, 1));
        });
      }

      // 200 % on screens of 700 dp or taller: the current line still fits
      // whole, and the critical controls (the naipe choice and "Silenciar",
      // "Reconectar agora" offline) stay whole; the mix may need the footer
      // to scroll (SAL-09, SAL-10). Shorter screens: the controls win, below.
      for (final size in layoutMatrixSizes) {
        if (size.height < CantaeSpacing.compactScreenHeight) continue;
        final at = '${size.width.toInt()}x${size.height.toInt()} 2.0';
        for (final (name, state) in rehearsing) {
          testWidgets(
              'with $name, each current line fits whole in the lyrics area '
              'at $at (SAL-09)', (tester) async {
            await pump(tester, state, size: size, textScale: 2);

            for (final line in ave) {
              singer.positionValue.value = line.onsetMs! + 500;
              await tester.pump();
              await tester.pump();

              expect(tester.takeException(), isNull);
              final card = find
                  .ancestor(
                      of: find.text(line.text),
                      matching: find.byType(Container))
                  .first;
              expectLineInLyrics(tester, card, line.text);
            }
          });

          testWidgets(
              'with $name, the naipe choice and "Silenciar" are whole at $at '
              '(SAL-10)', (tester) async {
            await pump(tester, state, size: size, textScale: 2);

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.byType(NaipeSelector), size);
            expectFullyVisible(tester, find.text('Silenciar'), size);
            if (state.offline) {
              expectFullyVisible(tester, find.text('Reconectar agora'), size);
            }
          });
        }
      }

      // Verifier gap M10 (SAL-09): past 130 % the master line scrolls with
      // the lyrics and the progress stays fixed; at 130 % both stay fixed.
      for (final size in layoutMatrixSizes) {
        for (final scale in [1.3, 2.0]) {
          final at = '${size.width.toInt()}x${size.height.toInt()} $scale';
          testWidgets(
              'the master line scrolls with the lyrics only past 130 % at $at',
              (tester) async {
            await pump(tester, rehearsing.first.$2,
                size: size, textScale: scale);

            final master = find.text('Mestre: Marina');
            final progress = find.byType(PlaybackProgress);
            expect(master, findsOneWidget);
            expect(find.descendant(of: lyricsArea(), matching: master),
                scale > 1.3 ? findsOneWidget : findsNothing);
            expect(find.descendant(of: lyricsArea(), matching: progress),
                findsNothing);
            expect(progress, findsOneWidget);
          });
        }
      }

      // Round 4 (ui-reviewer round 3, sev 4 and 3): every control is
      // reachable at every size and scale, with a long last line: whole in
      // view, or inside a scroll area at least 48 dp tall (a 0 dp area
      // cannot be dragged). The space order is controls, mix, lyrics.
      const longAve = [
        ...ave,
        LyricLine(
            text: 'cujus latus perforatum unda fluxit et sanguine',
            onsetMs: 21000,
            naipe: Naipe.tenor),
      ];
      final reachStates = [
        ('no naipe', _state(phase: RoomPhase.playing, lyrics: longAve)),
        (
          'a chosen naipe',
          _state(
            phase: RoomPhase.playing,
            lyrics: longAve,
            listening: const RoomListeningState(naipe: tenor),
          ),
        ),
        (
          'the metronome on',
          _state(
            phase: RoomPhase.playing,
            lyrics: longAve,
            metronomeOn: true,
            listening:
                const RoomListeningState(naipe: tenor, metronomeOn: true),
          ),
        ),
        (
          'no network',
          _state(
            phase: RoomPhase.playing,
            lyrics: longAve,
            metronomeOn: true,
            connection: MemberConnection.offline,
            attempt: 3,
            listening:
                const RoomListeningState(naipe: tenor, metronomeOn: true),
          ),
        ),
      ];

      void expectReachable(WidgetTester tester, Finder finder, Size screen) {
        expect(finder, findsWidgets, reason: '$finder');
        final rect = tester.getRect(finder.first);
        bool inside(Rect outer) =>
            rect.left >= outer.left - 0.5 &&
            rect.top >= outer.top - 0.5 &&
            rect.right <= outer.right + 0.5 &&
            rect.bottom <= outer.bottom + 0.5;
        final viewports = [
          for (final element in find
              .ancestor(of: finder.first, matching: find.byType(Scrollable))
              .evaluate())
            tester.getRect(find.byWidget(element.widget)),
        ];
        if (inside(Offset.zero & screen) && viewports.every(inside)) return;
        expect(viewports, isNotEmpty, reason: '$finder is off screen');
        final area = viewports.first.intersect(Offset.zero & screen);
        expect(area.height, greaterThanOrEqualTo(48 - 0.5),
            reason: '$finder sits in a scroll area too small to drag');
      }

      for (final size in layoutMatrixSizes) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final at = '${size.width.toInt()}x${size.height.toInt()} $scale';
          for (final (name, state) in reachStates) {
            testWidgets('with $name every control is reachable at $at',
                (tester) async {
              await pump(tester, state, size: size, textScale: scale);

              expect(tester.takeException(), isNull);
              expectReachable(tester, find.byType(MixSlider), size);
              if (state.showClickRow) {
                expectReachable(tester, find.byType(MixTrackRow), size);
              }
              expectReachable(tester, find.byType(NaipeSelector), size);
              expectReachable(tester, find.text('Silenciar'), size);
              if (state.offline) {
                expectReachable(tester, find.text('Reconectar agora'), size);
              }

              // Verifier N9/N10 (SAL-09): on tall screens up to 130 %, every
              // line, the tallest too, fits whole in the lyrics area.
              if (size.height >= CantaeSpacing.compactScreenHeight &&
                  scale <= 1.3) {
                for (final line in longAve) {
                  singer.positionValue.value = line.onsetMs! + 500;
                  await tester.pump();
                  await tester.pump();
                  final card = find
                      .ancestor(
                          of: find.text(line.text),
                          matching: find.byType(Container))
                      .first;
                  expect(tester.getRect(lyricsArea()),
                      _contains(tester.getRect(card)),
                      reason: line.text);
                }
              }

              // M1: "Trocar" (two taps) only where the options do not fit
              // one line.
              if (find.text('Trocar').evaluate().isEmpty) return;
              await tester.tap(find.text('Trocar'));
              await tester.pumpAndSettle();
              final options = [
                for (final name in ['Soprano', 'Contralto', 'Tenor', 'Baixo'])
                  find.descendant(
                      of: find.byType(NaipeSelector),
                      matching: find.text(name)),
              ].where((option) => option.evaluate().isNotEmpty);
              expect(options.length, greaterThan(1));
              final tops = {
                for (final option in options)
                  tester.getTopLeft(option).dy.round(),
              };
              expect(tops.length, greaterThan(1),
                  reason: 'the options fit one line, yet took two taps');
            });
          }
        }
      }

      // User decision 2026-12-23: at 640 dp and 200 % the controls win. The
      // naipe choice and "Silenciar" stay whole; the progress keeps only the
      // bar (its times read by the screen reader); the lyrics take the rest
      // and keep the top of the current line in view (SAL-09, SAL-10).
      for (final width in [320.0, 360.0]) {
        final size = Size(width, 640);
        final at = '${width.toInt()}x640 2.0';
        for (final (name, state) in [
          ('no naipe', _state(phase: RoomPhase.playing, lyrics: ave)),
          ...rehearsing,
          // #17 item 1: the area left only the naipe badge (RLS-02).
          (
            'no network, the metronome and a naipe',
            _state(
              phase: RoomPhase.playing,
              lyrics: ave,
              metronomeOn: true,
              connection: MemberConnection.offline,
              attempt: 2,
              listening:
                  const RoomListeningState(naipe: tenor, metronomeOn: true),
            ),
          ),
        ]) {
          testWidgets('with $name at $at the controls win', (tester) async {
            final semantics = tester.ensureSemantics();
            await pump(tester, state, size: size, textScale: 2);

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.byType(NaipeSelector), size);
            expectFullyVisible(tester, find.text('Silenciar'), size);
            if (state.offline) {
              expectFullyVisible(tester, find.text('Reconectar agora'), size);
            }

            final progress = find.byType(PlaybackProgress);
            expect(
                find.descendant(
                    of: progress, matching: find.textContaining(':')),
                findsNothing);
            final bar = tester.getSemantics(
                find.descendant(of: progress, matching: find.byType(Slider)));
            // The slider's own node sits below the one its widget finds.
            final values = <String>[bar.value];
            bar.visitChildren((node) {
              values.add(node.value);
              return true;
            });
            expect(values.join(' '), contains('2:58'));
            semantics.dispose();

            // With no naipe the options win and the lyrics may have no line
            // (UI_SPEC §6.10 exception, RLS-04): every option is whole.
            if (state.listening.naipe == null) {
              for (final name in ['Soprano', 'Tenor', 'Baixo']) {
                expectFullyVisible(
                    tester,
                    find.descendant(
                        of: find.byType(NaipeSelector),
                        matching: find.text(name)),
                    size);
              }
              return;
            }
            for (final line in ave) {
              singer.positionValue.value = line.onsetMs! + 500;
              await tester.pump();
              await tester.pump();

              expectWordsInLyrics(tester, line.text);
            }
          });
        }
      }

      // #17 items 4 and 5 (RLS-05, RLS-06): at 390x844 up to 130 % the
      // screen is not compact by size or scale, so the regular footer
      // scrolled and hid "Silenciar", "Reconectar agora" or "Trocar".
      // Failure modes: a control below or above the footer's visible part;
      // the measured switch flipping back and forth between frames.
      const tall = Size(390, 844);
      for (final (songName, song) in [
        ('3 naipes', _ave),
        ('SATB', _satbSong)
      ]) {
        for (final scale in [1.15, 1.3]) {
          testWidgets(
              'offline with no naipe, $songName, at 390x844 $scale: "Silenciar" and '
              '"Reconectar agora" whole without scrolling (RLS-05)',
              (tester) async {
            await pump(
                tester,
                _state(
                  phase: RoomPhase.playing,
                  lyrics: longAve,
                  connection: MemberConnection.offline,
                  attempt: 2,
                  song: song,
                ),
                size: tall,
                textScale: scale);

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.text('Silenciar'), tall);
            expectFullyVisible(tester, find.text('Reconectar agora'), tall);
          });
        }

        testWidgets(
            'offline with the metronome and a naipe, $songName, at 390x844 1.3: the naipe '
            'choice ("Trocar" included) is whole without scrolling (RLS-06)',
            (tester) async {
          await pump(
              tester,
              _state(
                phase: RoomPhase.playing,
                lyrics: longAve,
                metronomeOn: true,
                connection: MemberConnection.offline,
                attempt: 2,
                listening:
                    const RoomListeningState(naipe: tenor, metronomeOn: true),
                song: song,
              ),
              size: tall,
              textScale: 1.3);

          expect(tester.takeException(), isNull);
          expectFullyVisible(tester, find.byType(NaipeSelector), tall);
          if (find.text('Trocar').evaluate().isNotEmpty) {
            expectFullyVisible(tester, find.text('Trocar'), tall);
          }
          expectFullyVisible(tester, find.text('Silenciar'), tall);

          // The measured switch holds over later frames.
          final selector = tester.getRect(find.byType(NaipeSelector));
          for (var i = 0; i < 5; i++) {
            await tester.pump();
          }
          expect(tester.getRect(find.byType(NaipeSelector)), selector);
        });
      }

      // Validation gap 1 (RLS-06, L-089): "Trocar" asserted where it shows.
      // With divided naipes the options do not fit one line at 390 dp, so
      // the chosen naipe and "Trocar" stand for them. Failure mode:
      // "Trocar" below the footer's visible part.
      const divided = Song(
        id: 'ave-verum',
        name: 'Ave Verum Corpus',
        author: 'W. A. Mozart',
        tracks: [
          SongTrack(
              id: 't-s1',
              filePath: 's1.mp3',
              naipe: Naipe.soprano,
              division: 1),
          SongTrack(
              id: 't-s2',
              filePath: 's2.mp3',
              naipe: Naipe.soprano,
              division: 2),
          SongTrack(
              id: 't-c1',
              filePath: 'c1.mp3',
              naipe: Naipe.contralto,
              division: 1),
          SongTrack(
              id: 't-c2',
              filePath: 'c2.mp3',
              naipe: Naipe.contralto,
              division: 2),
          SongTrack(id: 't-t', filePath: 't.mp3', naipe: Naipe.tenor),
          SongTrack(id: 't-b', filePath: 'b.mp3', naipe: Naipe.bass),
        ],
      );
      testWidgets(
          'offline with the metronome and a naipe, divided naipes, at '
          '390x844 1.3: "Trocar" is whole without scrolling (RLS-06)',
          (tester) async {
        await pump(
            tester,
            _state(
              phase: RoomPhase.playing,
              lyrics: longAve,
              metronomeOn: true,
              connection: MemberConnection.offline,
              attempt: 2,
              listening:
                  const RoomListeningState(naipe: tenor, metronomeOn: true),
              song: divided,
            ),
            size: tall,
            textScale: 1.3);

        expect(tester.takeException(), isNull);
        expect(find.text('Trocar'), findsOneWidget);
        expectFullyVisible(tester, find.text('Trocar'), tall);
      });

      // Validation gap 3 (RLS-05, RLS-06): the font scale changes with the
      // room open. The divided-naipe state is the one where 1.3 needs the
      // measured compact layout ("Trocar" hidden otherwise). Failure modes:
      // the compact layout not turning on at the new scale; staying compact
      // after going back.
      testWidgets(
          'the font scale going 1.0 -> 1.3 -> 1.0 at 390x844 re-measures the '
          'footer (RLS-05, RLS-06)', (tester) async {
        await pump(
            tester,
            _state(
              phase: RoomPhase.playing,
              lyrics: longAve,
              metronomeOn: true,
              connection: MemberConnection.offline,
              attempt: 2,
              listening:
                  const RoomListeningState(naipe: tenor, metronomeOn: true),
              song: divided,
            ),
            size: tall);
        final regular = tester.getRect(find.text('Silenciar'));

        liveScale.value = 1.3;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expectFullyVisible(tester, find.text('Trocar'), tall);
        expectFullyVisible(tester, find.text('Silenciar'), tall);

        liveScale.value = 1;
        await tester.pumpAndSettle();
        expect(tester.getRect(find.text('Silenciar')), regular);
      });

      // M1 (FUNDAMENTOS_UX): changing naipe is one tap while the options fit
      // one line, short phone or not.
      for (final width in [320.0, 360.0]) {
        testWidgets(
            'four naipes, one chosen, at ${width.toInt()}x640 100 %: all '
            'options on one line, no "Trocar"', (tester) async {
          final four = _state(
            phase: RoomPhase.playing,
            lyrics: ave,
            listening: const RoomListeningState(naipe: tenor),
          );
          await pump(
            tester,
            SingerRoomState(
              inRoom: true,
              masterName: 'Marina',
              listening: four.listening,
              view: RehearsalMemberView(
                manifest: four.view!.manifest,
                song: _satbSong,
                load: MemberLoad.ready,
                state: four.view!.state,
                durationMs: 178000,
              ),
            ),
            size: Size(width, 640),
          );

          expect(find.text('Trocar'), findsNothing);
          final ys = [
            for (final name in ['Soprano', 'Contralto', 'Tenor', 'Baixo'])
              tester
                  .getCenter(find.descendant(
                      of: find.byType(NaipeSelector),
                      matching: find.text(name)))
                  .dy,
          ];
          expect(ys.toSet(), hasLength(1));
          expectFullyVisible(
              tester, find.byType(NaipeSelector), Size(width, 640));
        });
      }

      testWidgets(
          'offline below 700 dp "Silenciar" sits beside "Reconectar agora", '
          'which is wider; at 844 dp it sits above it', (tester) async {
        final offline = rehearsing[2].$2;
        Finder silence() => find.ancestor(
            of: find.text('Silenciar'), matching: find.byType(TonalButton));
        final reconnect =
            find.widgetWithText(PrimaryButton, 'Reconectar agora');

        await pump(tester, offline, size: const Size(360, 640));
        expect(tester.getCenter(silence()).dy,
            closeTo(tester.getCenter(reconnect).dy, 1));
        expect(tester.getSize(reconnect).width,
            greaterThan(tester.getSize(silence()).width));

        await pump(tester, offline, size: const Size(390, 844));
        expect(tester.getRect(silence()).bottom,
            lessThanOrEqualTo(tester.getRect(reconnect).top));
      });

      // ui-reviewer round 2: the footer scrolls with a cue and never hides
      // the naipe choice.
      for (final width in [320.0, 360.0]) {
        final size = Size(width, 640);
        testWidgets(
            'offline with a naipe at ${width.toInt()}x640 130 %: the naipe '
            'choice is whole', (tester) async {
          await pump(
            tester,
            _state(
              phase: RoomPhase.playing,
              connection: MemberConnection.offline,
              attempt: 3,
              metronomeOn: true,
              listening:
                  const RoomListeningState(naipe: tenor, metronomeOn: true),
            ),
            size: size,
            textScale: 1.3,
          );

          expectFullyVisible(tester, find.byType(NaipeSelector), size);
        });

        testWidgets(
            'offline with no naipe at ${width.toInt()}x640 100 %: the options '
            'show first, whole', (tester) async {
          await pump(
            tester,
            _state(
              phase: RoomPhase.playing,
              connection: MemberConnection.offline,
              attempt: 3,
              metronomeOn: true,
              listening: const RoomListeningState(metronomeOn: true),
            ),
            size: size,
          );

          expectFullyVisible(tester, find.byType(NaipeSelector), size);
        });
      }

      testWidgets('after "Trocar" every option is whole at 320x640 130 %',
          (tester) async {
        const size = Size(320, 640);
        await pump(
          tester,
          SingerRoomState(
            inRoom: true,
            masterName: 'Marina',
            listening:
                const RoomListeningState(naipe: tenor, metronomeOn: true),
            view: RehearsalMemberView(
              manifest: _manifest(),
              song: _satbSong,
              load: MemberLoad.ready,
              state: const RoomPlaybackState(
                songId: 'ave-verum',
                phase: RoomPhase.playing,
                metronomeOn: true,
              ),
              durationMs: 178000,
            ),
          ),
          size: size,
          textScale: 1.3,
        );

        await tester.tap(find.text('Trocar'));
        await tester.pumpAndSettle();
        for (final name in ['Soprano', 'Contralto', 'Tenor', 'Baixo']) {
          expectFullyVisible(
              tester,
              find.descendant(
                  of: find.byType(NaipeSelector), matching: find.text(name)),
              size);
        }
      });

      testWidgets('a footer that scrolls shows its scrollbar', (tester) async {
        const size = Size(320, 640);
        await pump(tester, rehearsing[1].$2, size: size, textScale: 2);

        final bar = find.ancestor(
            of: find.byType(MixSlider), matching: find.byType(Scrollbar));
        expect(bar, findsOneWidget);
        expect(tester.widget<Scrollbar>(bar).thumbVisibility, isTrue);
      });

      // M15: below 700 dp the panel is compact; above it, the full panel.
      testWidgets(
          'below 700 dp: no "Seu naipe", '
          '"Silenciar" beside the metronome volume, a tighter lyric card; at '
          '844 dp the options, the label and "Silenciar" on its own line',
          (tester) async {
        final metronome = rehearsing[1].$2;
        double cardPadding() {
          final card = find
              .ancestor(
                  of: find.text(ave.first.text),
                  matching: find.byType(Container))
              .first;
          return tester.getTopLeft(find.text(ave.first.text)).dx -
              tester.getTopLeft(card).dx;
        }

        Future<void> atFirstLine(Size size) async {
          await pump(tester, metronome, size: size);
          singer.positionValue.value = 1500;
          await tester.pump();
          await tester.pump();
        }

        await atFirstLine(const Size(360, 640));
        // The options fit one line: still one tap to change (M1).
        expect(find.text('Trocar'), findsNothing);
        expect(find.text('Seu naipe'), findsNothing);
        expect(
            find.descendant(
                of: find.byType(NaipeSelector), matching: find.text('Soprano')),
            findsOneWidget);
        expect(tester.getCenter(find.text('Silenciar')).dy,
            closeTo(tester.getCenter(_clickVolume).dy, 1));
        final compactPadding = cardPadding();

        await atFirstLine(const Size(390, 844));
        expect(find.text('Trocar'), findsNothing);
        expect(find.text('Seu naipe'), findsOneWidget);
        expect(
            find.descendant(
                of: find.byType(NaipeSelector), matching: find.text('Soprano')),
            findsOneWidget);
        expect(tester.getTopLeft(find.text('Silenciar')).dy,
            greaterThan(tester.getRect(find.byType(MixTrackRow)).bottom));
        expect(compactPadding, lessThan(cardPadding()));
      });
    });
  });
}

final _clickVolume = find.descendant(
    of: find.byType(MixTrackRow), matching: find.byType(Slider));

Matcher _contains(Rect inner) => predicate<Rect>(
      (outer) =>
          inner.left >= outer.left - 0.5 &&
          inner.top >= outer.top - 0.5 &&
          inner.right <= outer.right + 0.5 &&
          inner.bottom <= outer.bottom + 0.5,
      'contains $inner',
    );
