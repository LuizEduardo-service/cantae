import 'dart:async';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/domain/audio/playback_remote.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/background_audio_providers.dart';
import 'package:cantae/presentation/providers/host_room_notifier.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:cantae/presentation/screens/room_master/master_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/lyric_view.dart';
import 'package:cantae/presentation/widgets/mix_slider.dart';
import 'package:cantae/presentation/widgets/naipe_selector.dart';
import 'package:cantae/presentation/widgets/participant_row.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/room_fakes.dart';

// States of the Sala do Mestre (UI_SPEC §6.9) and what can go wrong:
// - no song: "Escolha a música do ensaio" + "Escolher música" (REH-11),
//   start off; picking from the SongChoiceSheet does not reach the room;
// - this phone loading: "Iniciar para todos" off with "Carregando a música
//   neste aparelho" (REH-16); header "N de M prontos · <nome> ainda
//   carregando" and "Cantor · carregando" (REH-07);
// - ready and stopped: start on even with a singer loading (REH-17);
//   "Cantor · pronto" (REH-08); tapping it does not run the action;
// - playing: "Pausar para todos", "Tocando · 0:52 de 2:58" (REH-21), no
//   "Trocar música" (REH-13);
// - paused: "Continuar para todos", "Pausado · …" (REH-23), "Trocar
//   música" opens the SongChoiceSheet (REH-12);
// - a track that does not open here: the message with "Trocar música", the
//   start stays off (REH-70);
// - weak connection: the warning banner with the person's name (REH-43);
// - join requests: "N pedidos para entrar" opens the list; approve and
//   reject reach the room; a full room says "Sala cheia: 8 de 8.";
// - Pessoas / Letra: the tab switches; "Letra" shows the LyricView with
//   "Próxima é sua" for the master's naipe, or "Esta música não tem letra
//   sincronizada." (REH-39);
// - the master's own naipe (only the song's), "Escolha seu naipe", mix and
//   "Silenciar" reach the notifier (REH-29/30);
// - "Encerrar" ends without asking, or "Continuar na sala" ends anyway;
//   system back skips the question (REH-53);
// - not in a room: the screen stays instead of going to the Biblioteca;
// - toasts from the room are not shown;
// - more than one primary action; breaks in a theme or at 360 dp 130 %;
// - every position tick rebuilds the whole screen instead of the header,
//   the progress and the lyrics;
// - the lock screen bridge is not running while the screen is open.
const _ave = Song(
  id: 'ave-verum',
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  tracks: [
    SongTrack(id: 't-s', filePath: 's.mp3', naipe: Naipe.soprano),
    SongTrack(id: 't-c', filePath: 'c.mp3', naipe: Naipe.contralto),
    SongTrack(id: 't-t', filePath: 't.mp3', naipe: Naipe.tenor),
  ],
  lyrics: [
    LyricLine(text: 'Ave verum corpus', onsetMs: 1000, naipe: Naipe.soprano),
    LyricLine(text: 'natum de Maria', onsetMs: 5000, naipe: Naipe.tenor),
  ],
);

const _ana = ParticipantId('ana');
const _pedro = ParticipantId('pedro');

RehearsalHostView _view({
  Song? song = _ave,
  bool localReady = true,
  bool localLoadFailed = false,
  RoomPhase phase = RoomPhase.stopped,
  List<RehearsalPerson> people = const [
    RehearsalPerson(
      id: _ana,
      name: 'Ana',
      status: PersonStatus.ready,
      latencyMs: 38,
    ),
  ],
}) =>
    RehearsalHostView(
      song: song,
      localReady: localReady,
      localLoadFailed: localLoadFailed,
      state: RoomPlaybackState(songId: song?.id, phase: phase),
      durationMs: song == null ? 0 : 178000,
      people: people,
    );

MasterRoomState _state({
  RehearsalHostView? view,
  List<RoomPersonView> requests = const [],
  bool roomFull = false,
  MasterTab tab = MasterTab.people,
  RoomListeningState listening = const RoomListeningState(),
}) =>
    MasterRoomState(
      inRoom: true,
      code: '4827',
      masterName: 'Marina',
      view: view ?? _view(),
      requests: requests,
      roomFull: roomFull,
      tab: tab,
      listening: listening,
    );

class _FakeMaster extends StateNotifier<MasterRoomState>
    implements MasterRoomNotifier {
  _FakeMaster(super.state);

  final calls = <String>[];
  final positionValue = ValueNotifier<int>(0);
  final toastController = StreamController<String>.broadcast();

  void emit(MasterRoomState next) => state = next;

  @override
  ValueListenable<int> get position => positionValue;

  @override
  Stream<String> get toasts => toastController.stream;

  @override
  Future<void> primary() async => calls.add('primary:${state.action.name}');

  @override
  Result<Unit, Failure> start() {
    calls.add('start');
    return const Result.success(Unit());
  }

  @override
  Result<Unit, Failure> pause() {
    calls.add('pause');
    return const Result.success(Unit());
  }

  @override
  Future<Result<Unit, Failure>> chooseSong(Song? song) async {
    calls.add('chooseSong:${song?.id}');
    return const Result.success(Unit());
  }

  @override
  Future<void> end() async {
    calls.add('end');
    state = const MasterRoomState(inRoom: false);
  }

  @override
  Future<void> approve(ParticipantId id) async =>
      calls.add('approve:${id.value}');

  @override
  void reject(ParticipantId id) => calls.add('reject:${id.value}');

  @override
  void selectTab(MasterTab tab) {
    calls.add('tab:${tab.name}');
    state = state.copyWith(tab: tab);
  }

  @override
  Future<void> chooseNaipe(NaipeKey key) async =>
      calls.add('naipe:${key.naipe.name}');

  @override
  Future<void> setMix(double mix) async => calls.add('mix');

  @override
  Future<void> toggleSilence() async => calls.add('silence');

  @override
  Result<Unit, Failure> loopAction() {
    calls.add('loop');
    return const Result.success(Unit());
  }

  @override
  Result<Unit, Failure> toggleMetronome() {
    calls.add('metronome');
    return const Result.success(Unit());
  }

  @override
  Future<void> setClickVolume(double volume) async => calls.add('clickVolume');

  @override
  Future<void> toggleClickMuted() async => calls.add('clickMuted');

  @override
  void keepOpen() => calls.add('keepOpen');

  @override
  Future<Result<Unit, Failure>> passMasterTo(ParticipantId id) async {
    calls.add('pass:${id.value}');
    return const Result.success(Unit());
  }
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
  late _FakeMaster master;

  Future<void> pump(
    WidgetTester tester,
    MasterRoomState initial, {
    ThemeData? theme,
    double textScale = 1,
    Size size = const Size(800, 2000),
    List<Override> extra = const [],
    bool hostRoom = false,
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
              path: 'room/host',
              name: 'room-host',
              builder: (_, __) => const MasterRoomScreen(),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        masterRoomProvider.overrideWith((ref) => master = _FakeMaster(initial)),
        activeRoomProvider.overrideWith(
          (ref) => FakeActiveRoomNotifier(
            inRoom: hostRoom,
            role: RoomRole.host,
          ),
        ),
        songsProvider.overrideWith((ref) async => [_ave]),
        ...extra,
      ],
      child: MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp.router(
          theme: theme ?? AppTheme.light,
          routerConfig: router,
        ),
      ),
    ));
    router.pushNamed('room-host');
    await tester.pumpAndSettle();
  }

  PrimaryButton primaryButton(WidgetTester tester) =>
      tester.widget<PrimaryButton>(find.byType(PrimaryButton));

  testWidgets(
      'no song: "Escolha a música do ensaio", the start is off and '
      '"Escolher música" picks one (REH-11)', (tester) async {
    await pump(tester, _state(view: _view(song: null, localReady: false)));

    expect(find.text('Sala 4827'), findsOneWidget);
    expect(find.text('Escolha a música do ensaio'), findsOneWidget);
    expect(primaryButton(tester).label, 'Iniciar para todos');
    expect(primaryButton(tester).onPressed, isNull);

    await tester.tap(find.text('Escolher música'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ave Verum Corpus').last);
    await tester.pumpAndSettle();

    expect(master.calls, ['chooseSong:ave-verum']);
  });

  testWidgets(
      'this phone loading: start off with the reason, header names who is '
      'loading (REH-07, REH-16)', (tester) async {
    await pump(
      tester,
      _state(
        view: _view(localReady: false, people: const [
          RehearsalPerson(id: _ana, name: 'Ana', status: PersonStatus.ready),
          RehearsalPerson(
              id: _pedro, name: 'Pedro', status: PersonStatus.loading),
        ]),
      ),
    );

    expect(
        find.text('1 de 3 prontos · Pedro ainda carregando'), findsOneWidget);
    expect(find.text('Carregando a música neste aparelho'), findsOneWidget);
    expect(primaryButton(tester).onPressed, isNull);
    expect(find.bySemanticsLabel('Pedro, Cantor, carregando'), findsOneWidget);
    expect(find.bySemanticsLabel('Ana, Cantor, pronto'), findsOneWidget);
  });

  testWidgets(
      'ready with a singer loading: "Iniciar para todos" is on and runs the '
      'action (REH-17, REH-08)', (tester) async {
    await pump(
      tester,
      _state(
        view: _view(people: const [
          RehearsalPerson(
              id: _ana, name: 'Ana', status: PersonStatus.ready, latencyMs: 38),
          RehearsalPerson(
              id: _pedro, name: 'Pedro', status: PersonStatus.loading),
        ]),
      ),
    );

    expect(
        find.text('2 de 3 prontos · Pedro ainda carregando'), findsOneWidget);
    expect(find.text('Carregando a música neste aparelho'), findsNothing);
    expect(find.text('38 ms'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    await tester.tap(find.text('Iniciar para todos'));
    await tester.pump();

    expect(master.calls, ['primary:start']);
  });

  testWidgets(
      'playing: "Pausar para todos", "Tocando · 0:52 de 2:58" and no '
      '"Trocar música" (REH-21, REH-13)', (tester) async {
    await pump(tester, _state(view: _view(phase: RoomPhase.playing)));
    master.positionValue.value = 52000;
    await tester.pump();

    expect(find.text('Tocando · 0:52 de 2:58'), findsOneWidget);
    expect(find.text('Trocar música'), findsNothing);
    await tester.tap(find.text('Pausar para todos'));
    await tester.pump();
    expect(master.calls, ['primary:pause']);
  });

  testWidgets(
      'paused: "Continuar para todos", "Pausado · …" and "Trocar música" '
      'opens the song choice (REH-23, REH-12)', (tester) async {
    await pump(tester, _state(view: _view(phase: RoomPhase.paused)));
    master.positionValue.value = 41000;
    await tester.pump();

    expect(find.text('Pausado · 0:41 de 2:58'), findsOneWidget);
    expect(primaryButton(tester).label, 'Continuar para todos');
    expect(primaryButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Trocar música'));
    await tester.pumpAndSettle();
    expect(find.text('Sem música'), findsOneWidget);
  });

  testWidgets(
      'a track that does not open here: the message with "Trocar música", '
      'the start stays off (REH-70)', (tester) async {
    await pump(
      tester,
      _state(view: _view(localReady: false, localLoadFailed: true)),
    );

    expect(find.text('Uma faixa desta música não abre neste aparelho.'),
        findsWidgets);
    expect(primaryButton(tester).onPressed, isNull);
    await tester.tap(find.text('Trocar música'));
    await tester.pumpAndSettle();
    expect(find.text('Sem música'), findsOneWidget);
  });

  testWidgets('weak connection: the warning banner names the person (REH-43)',
      (tester) async {
    await pump(
      tester,
      _state(
        view: _view(people: const [
          RehearsalPerson(
            id: _pedro,
            name: 'Pedro',
            status: PersonStatus.ready,
            latencyMs: 210,
            weak: true,
          ),
        ]),
      ),
    );

    expect(
      find.text('Pedro está com conexão fraca. O áudio já carregou e '
          'continua tocando. Peça para chegar perto do roteador.'),
      findsOneWidget,
    );
    expect(find.text('210 ms'), findsOneWidget);
  });

  testWidgets(
      'join requests: "2 pedidos para entrar" opens the list, approve and '
      'reject reach the room', (tester) async {
    await pump(
      tester,
      _state(requests: const [
        RoomPersonView(id: _ana, name: 'Ana'),
        RoomPersonView(id: _pedro, name: 'Pedro'),
      ]),
    );

    await tester.tap(find.text('2 pedidos para entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Aprovar Ana'));
    await tester.tap(find.bySemanticsLabel('Recusar Pedro'));

    expect(master.calls, ['approve:ana', 'reject:pedro']);
  });

  testWidgets('one request reads "1 pedido para entrar"; a full room says so',
      (tester) async {
    await pump(
      tester,
      _state(
        requests: const [RoomPersonView(id: _ana, name: 'Ana')],
        roomFull: true,
      ),
    );

    await tester.tap(find.text('1 pedido para entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Sala cheia: 8 de 8.'), findsOneWidget);
  });

  testWidgets('no requests: no request button', (tester) async {
    await pump(tester, _state());

    expect(find.textContaining('para entrar'), findsNothing);
  });

  testWidgets(
      '"Letra" shows the lyrics with "Próxima é sua" for the master naipe '
      '(REH-39)', (tester) async {
    await pump(
      tester,
      _state(
        listening: const RoomListeningState(naipe: NaipeKey(Naipe.tenor)),
      ),
    );

    await tester.tap(find.text('Letra'));
    await tester.pumpAndSettle();
    master.positionValue.value = 2000;
    await tester.pump();

    expect(master.calls, ['tab:lyrics']);
    expect(find.byType(LyricView), findsOneWidget);
    expect(find.text('Próxima é sua'), findsOneWidget);
    expect(find.byType(ParticipantRow), findsNothing);

    await tester.tap(find.text('Pessoas'));
    await tester.pumpAndSettle();
    expect(find.byType(LyricView), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Ana, Cantor')), findsOneWidget);
  });

  testWidgets('"Letra" without timed lines says so (REH-38, REH-39)',
      (tester) async {
    const noLyrics = Song(
      id: 'sem-letra',
      name: 'Cantate Domino',
      author: 'Hans Leo Hassler',
      tracks: [SongTrack(id: 't-s', filePath: 's.mp3', naipe: Naipe.soprano)],
    );
    await pump(
      tester,
      _state(view: _view(song: noLyrics), tab: MasterTab.lyrics),
    );

    expect(
        find.text('Esta música não tem letra sincronizada.'), findsOneWidget);
  });

  testWidgets(
      'the master naipe: only the song naipes, "Escolha seu naipe", mix and '
      '"Silenciar" (REH-29, REH-30, D4)', (tester) async {
    await pump(tester, _state());

    expect(find.text('Escolha seu naipe'), findsOneWidget);
    expect(find.text('Soprano'), findsOneWidget);
    expect(find.text('Contralto'), findsOneWidget);
    expect(find.text('Tenor'), findsOneWidget);
    expect(find.text('Baixo'), findsNothing);

    await tester.tap(find.text('Tenor'));
    await tester.drag(find.byType(Slider), const Offset(-200, 0));
    await tester.tap(find.text('Silenciar'));
    await tester.pump();

    expect(master.calls, containsAllInOrder(['naipe:tenor', 'mix', 'silence']));
  });

  testWidgets('silenced: the toggle reads "Voltar o áudio" and is on',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      _state(listening: const RoomListeningState(silenced: true)),
    );

    expect(find.text('Voltar o áudio'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Voltar o áudio')),
      matchesSemantics(
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        label: 'Voltar o áudio',
      ),
    );
    semantics.dispose();
  });

  testWidgets(
      '"Encerrar" asks "Encerrar a sala? Todos saem e o áudio para.", then '
      'ends and goes to the Biblioteca (REH-53, REH-54)', (tester) async {
    await pump(tester, _state());

    await tester.tap(find.text('Encerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Encerrar a sala?'), findsOneWidget);
    expect(find.text('Todos saem e o áudio para.'), findsOneWidget);
    expect(master.calls, isEmpty);

    await tester.tap(find.text('Encerrar sala'));
    await tester.pumpAndSettle();

    expect(master.calls, ['end']);
    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('"Continuar na sala" keeps the room; system back asks too',
      (tester) async {
    await pump(tester, _state());

    await tester.tap(find.text('Encerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar na sala'));
    await tester.pumpAndSettle();
    expect(master.calls, isEmpty);
    expect(find.text('Sala 4827'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Encerrar a sala?'), findsOneWidget);
    expect(master.calls, isEmpty);
  });

  testWidgets('not in a room: goes to the Biblioteca', (tester) async {
    await pump(tester, const MasterRoomState(inRoom: false));

    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('the room ending elsewhere goes to the Biblioteca',
      (tester) async {
    await pump(tester, _state());

    master.emit(const MasterRoomState(inRoom: false));
    await tester.pumpAndSettle();

    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('toasts from the room are shown (REH-57)', (tester) async {
    await pump(tester, _state());

    master.toastController.add('Ana saiu da sala.');
    await tester.pump();
    await tester.pump();

    expect(find.text('Ana saiu da sala.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'a position tick rebuilds only the header, the progress and the '
      'lyrics', (tester) async {
    await pump(tester, _state(view: _view(phase: RoomPhase.playing)));
    final rebuilt = <Type>{};
    debugOnRebuildDirtyWidget =
        (element, _) => rebuilt.add(element.widget.runtimeType);
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    master.positionValue.value = 10000;
    await tester.pump();

    expect(find.text('Tocando · 0:10 de 2:58'), findsOneWidget);
    expect(rebuilt, isNot(contains(ParticipantRow)));
    expect(rebuilt, isNot(contains(MixSlider)));
    expect(rebuilt, isNot(contains(NaipeSelector)));
    expect(rebuilt, isNot(contains(PrimaryButton)));
    expect(rebuilt, isNot(contains(MasterRoomScreen)));
  });

  testWidgets('the lock screen shows the room while the screen is open',
      (tester) async {
    final remote = _FakeRemote();
    await pump(
      tester,
      _state(),
      hostRoom: true,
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
    testWidgets('fits 360 dp at 130 % in the $name theme, one primary',
        (tester) async {
      await pump(
        tester,
        _state(
          view: _view(phase: RoomPhase.paused, people: const [
            RehearsalPerson(
              id: _pedro,
              name: 'Pedro Henrique',
              status: PersonStatus.ready,
              latencyMs: 210,
              weak: true,
            ),
            RehearsalPerson(id: _ana, name: 'Ana', status: PersonStatus.failed),
          ]),
          requests: const [RoomPersonView(id: ParticipantId('b'), name: 'Bia')],
        ),
        theme: theme,
        textScale: 1.3,
        size: const Size(360, 800),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(PrimaryButton), findsOneWidget);
      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Ana, Cantor, falha ao carregar'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Silenciar'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
