import 'dart:async';

import 'package:cantae/data/rehearsal_room/rehearsal_host.dart';
import 'package:cantae/domain/audio/playback_remote.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/metronome_config.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart' show MemberRole;
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/background_audio_providers.dart';
import 'package:cantae/presentation/providers/host_room_notifier.dart';
import 'package:cantae/presentation/providers/library_providers.dart';
import 'package:cantae/presentation/providers/master_room_notifier.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/screens/room_master/master_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/lyric_view.dart';
import 'package:cantae/presentation/widgets/master_room_controls.dart';
import 'package:cantae/presentation/widgets/mix_slider.dart';
import 'package:cantae/presentation/widgets/mix_track_row.dart';
import 'package:cantae/presentation/widgets/naipe_selector.dart';
import 'package:cantae/presentation/widgets/participant_row.dart';
import 'package:cantae/presentation/widgets/playback_progress.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/room_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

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
// Visitantes (VIS-08, VIS-09, VIS-11, VIS-13, VIS-14, VIS-31):
// - a request does not say its role, or "Aprovar como visitante" approves
//   as Cantor or shows on a Visitante request;
// - a Visitante reads as "Cantor", has no "V", or its audio request
//   cannot be answered from its row;
// - "<nome> pediu áudio." is not shown;
// - the header counts a Visitante or names it "ainda carregando";
// - the list without a song calls a Visitante "Cantor".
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

const _aveTempo = Song(
  id: 'ave-verum',
  name: 'Ave Verum Corpus',
  author: 'W. A. Mozart',
  tracks: [
    SongTrack(id: 't-s', filePath: 's.mp3', naipe: Naipe.soprano),
    SongTrack(id: 't-t', filePath: 't.mp3', naipe: Naipe.tenor),
  ],
  metronomeConfig: MetronomeConfig(bpm: 72, beatsPerMeasure: 4),
);

const _pedroReady = RehearsalPerson(
  id: _pedro,
  name: 'Pedro',
  status: PersonStatus.ready,
  naipe: NaipeKey(Naipe.tenor),
);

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
  int? pendingLoopStartMs,
  int? loopStartMs,
  int? loopEndMs,
  bool metronomeOn = false,
  bool clickFailed = false,
  bool closingSoon = false,
  String? handingOverTo,
}) =>
    RehearsalHostView(
      song: song,
      localReady: localReady,
      localLoadFailed: localLoadFailed,
      state: RoomPlaybackState(
        songId: song?.id,
        phase: phase,
        loopStartMs: loopStartMs,
        loopEndMs: loopEndMs,
        metronomeOn: metronomeOn,
      ),
      durationMs: song == null ? 0 : 178000,
      people: people,
      pendingLoopStartMs: pendingLoopStartMs,
      clickFailed: clickFailed,
      closingSoon: closingSoon,
      handingOverTo: handingOverTo,
    );

MasterRoomState _state({
  RehearsalHostView? view,
  List<RoomPersonView> requests = const [],
  bool roomFull = false,
  MasterTab tab = MasterTab.people,
  RoomListeningState listening = const RoomListeningState(),
  bool loopRefused = false,
  List<RehearsalPerson> passMasterCandidates = const [],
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
      loopRefused: loopRefused,
      passMasterCandidates: passMasterCandidates,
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
  Future<void> approve(ParticipantId id, {bool asVisitor = false}) async =>
      calls.add('${asVisitor ? 'approveVisitor' : 'approve'}:${id.value}');

  @override
  void reject(ParticipantId id) => calls.add('reject:${id.value}');

  @override
  Result<Unit, Failure> grantAudio(ParticipantId id) {
    calls.add('grant:${id.value}');
    return const Result.success(Unit());
  }

  @override
  Result<Unit, Failure> refuseAudio(ParticipantId id) {
    calls.add('refuse:${id.value}');
    return const Result.success(Unit());
  }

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
  late FakeActiveRoomNotifier activeRoom;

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
            GoRoute(
              path: 'room/member',
              name: 'room-member',
              builder: (_, __) => const Text('route:member'),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        masterRoomProvider.overrideWith((ref) => master = _FakeMaster(initial)),
        activeRoomProvider.overrideWith(
          (ref) => activeRoom = FakeActiveRoomNotifier(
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
      // The people list; the requests button above it scrolls inside
      // itself only with a large font (SAL-11).
      final list = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Ana, Cantor, falha ao carregar'),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Silenciar'),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
    });
  }

  // rehearsal-room-controls (T36). States and what can go wrong:
  // - the controls row is missing, a tap does not reach the room, or a
  //   button that cannot act gives no reason (CTL-01, CTL-04, CTL-14,
  //   CTL-17);
  // - the loop is on but the bar shows no section or the caption is wrong
  //   (CTL-08); "Trecho recusado" does not show (CTL-03);
  // - the metronome on shows no "Metrônomo" row, or its volume and M do
  //   not reach this phone's click (CTL-18); the click failure is silent
  //   (CTL-19);
  // - at 25 min the warning is missing or "Manter aberta" does not keep
  //   the room or is too small to tap (CTL-27, CTL-28);
  // - "Passar mestre" passes without asking, with the wrong texts, or to
  //   the wrong person; nobody eligible shows a blank sheet (CTL-31..33);
  // - while passing, a control still acts or nothing says why (CTL-38);
  // - after the swap the old master lands in the Biblioteca instead of the
  //   singer screen (CTL-36); the new master is not told (CTL-37);
  // - breaks at 360 dp 130 % in a theme, or two primary actions.
  group('controls (rehearsal-room-controls)', () {
    TonalButton tonal(WidgetTester tester, String label) =>
        tester.widget<TonalButton>(find.ancestor(
          of: find.text(label, findRichText: true),
          matching: find.byType(TonalButton),
        ));

    testWidgets(
        'stopped: "Marcar início do loop" is off with "Inicie a música para '
        'marcar o loop." and the metronome reads "Metrônomo ♩ 72" '
        '(CTL-04, CTL-14)', (tester) async {
      await pump(tester, _state(view: _view(song: _aveTempo)));

      expect(tonal(tester, 'Marcar início do loop').onPressed, isNull);
      expect(find.text('Inicie a música para marcar o loop.'), findsOneWidget);
      expect(tonal(tester, 'Metrônomo ♩ 72').onPressed, isNotNull);
      expect(tonal(tester, 'Metrônomo ♩ 72').positive, isFalse);
      expect(find.byType(PlaybackProgress), findsNothing);
    });

    testWidgets(
        'playing: "Marcar início do loop" marks; a marked start reads '
        '"Marcar fim do loop" (CTL-01)', (tester) async {
      await pump(
        tester,
        _state(view: _view(song: _aveTempo, phase: RoomPhase.playing)),
      );

      expect(find.text('Inicie a música para marcar o loop.'), findsNothing);
      await tester.tap(find.text('Marcar início do loop'));
      expect(master.calls, ['loop']);

      master.emit(_state(
        view: _view(
          song: _aveTempo,
          phase: RoomPhase.playing,
          pendingLoopStartMs: 41000,
        ),
      ));
      await tester.pump();
      await tester.tap(find.text('Marcar fim do loop'));
      expect(master.calls, ['loop', 'loop']);
    });

    testWidgets(
        'loop on: "Desligar loop" is positive and the bar shows the section '
        'with "Repetindo trecho 0:41–1:12" (CTL-08)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(
            song: _aveTempo,
            phase: RoomPhase.playing,
            loopStartMs: 41000,
            loopEndMs: 72000,
          ),
        ),
      );
      master.positionValue.value = 50000;
      await tester.pump();

      expect(tonal(tester, 'Desligar loop').positive, isTrue);
      final bar =
          tester.widget<PlaybackProgress>(find.byType(PlaybackProgress));
      expect(bar.loopStartMs, 41000);
      expect(bar.loopEndMs, 72000);
      expect(bar.positionMs, 50000);
      expect(bar.durationMs, 178000);
      expect(bar.onSeek, isNull);
      expect(find.text('Repetindo trecho 0:41–1:12'), findsOneWidget);

      await tester.tap(find.text('Desligar loop'));
      expect(master.calls, ['loop']);
    });

    testWidgets('an end before the start shows "Trecho recusado" (CTL-03)',
        (tester) async {
      await pump(
        tester,
        _state(
          view: _view(song: _aveTempo, phase: RoomPhase.playing),
          loopRefused: true,
        ),
      );

      expect(find.text('Trecho recusado'), findsOneWidget);
      expect(find.text('O fim do trecho precisa vir depois do início.'),
          findsOneWidget);
    });

    testWidgets(
        'the metronome button reaches the room; on, it is positive and the '
        '"Metrônomo" row changes only this phone (CTL-15, CTL-18)',
        (tester) async {
      await pump(tester, _state(view: _view(song: _aveTempo)));

      expect(find.byType(MixTrackRow), findsNothing);
      await tester.tap(find.text('Metrônomo ♩ 72', findRichText: true));
      expect(master.calls, ['metronome']);

      master.emit(_state(
        view: _view(song: _aveTempo, metronomeOn: true),
        listening: const RoomListeningState(
          metronomeOn: true,
          clickVolume: 0.4,
        ),
      ));
      await tester.pump();

      expect(tonal(tester, 'Metrônomo ♩ 72').positive, isTrue);
      final row = tester.widget<MixTrackRow>(find.byType(MixTrackRow));
      expect(row.label, 'Metrônomo');
      expect(row.volume, 0.4);
      expect(row.muted, isFalse);
      expect(row.showSolo, isFalse);
      await tester.tap(find.descendant(
        of: find.byType(MixTrackRow),
        matching: find.text('M'),
      ));
      await tester.drag(
        find.descendant(
          of: find.byType(MixTrackRow),
          matching: find.byType(Slider),
        ),
        const Offset(80, 0),
      );
      await tester.pump();
      expect(master.calls.take(2), ['metronome', 'clickMuted']);
      expect(master.calls.skip(2), everyElement('clickVolume'));
      expect(master.calls.skip(2), isNotEmpty);
    });

    testWidgets(
        'a song without tempo: "Metrônomo" is off with "Esta música não tem '
        'andamento." (CTL-17)', (tester) async {
      await pump(tester, _state());

      expect(tonal(tester, 'Metrônomo').onPressed, isNull);
      expect(find.text('Esta música não tem andamento.'), findsOneWidget);
    });

    testWidgets(
        'the click could not be prepared: "Metrônomo desligado" with the '
        'reason (CTL-19)', (tester) async {
      await pump(
        tester,
        _state(
            view: _view(song: _aveTempo, metronomeOn: true, clickFailed: true)),
      );

      expect(find.text('Metrônomo desligado'), findsOneWidget);
      expect(
          find.text('Não foi possível preparar o metrônomo.'), findsOneWidget);
    });

    testWidgets(
        '25 min without activity: the warning with "Manter aberta", 44 dp, '
        'which keeps the room open (CTL-27, CTL-28)', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, _state(view: _view(closingSoon: true)));

      expect(find.text('A sala fecha em 5 min sem atividade'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.text('A sala fecha em 5 min sem atividade'))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      final keep = find.ancestor(
        of: find.text('Manter aberta'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(keep).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      await tester.tap(find.text('Manter aberta'));
      expect(master.calls, ['keepOpen']);

      master.emit(_state());
      await tester.pump();
      expect(find.text('A sala fecha em 5 min sem atividade'), findsNothing);
      semantics.dispose();
    });

    testWidgets(
        '"Passar mestre" lists who can take the room, asks "Passar mestre '
        'para Pedro?" and passes on confirm (CTL-31, CTL-33)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(people: const [_pedroReady]),
          passMasterCandidates: const [_pedroReady],
        ),
      );

      await tester.tap(find.text('Passar mestre'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Pedro, Tenor'));
      await tester.pumpAndSettle();

      expect(find.text('Passar mestre para Pedro?'), findsOneWidget);
      expect(
          find.text('Pedro passa a controlar a sala. Você continua cantando.'),
          findsOneWidget);
      expect(find.text('Continuar como mestre'), findsOneWidget);
      expect(master.calls, isEmpty);

      await tester.tap(find.text('Passar mestre').last);
      await tester.pumpAndSettle();
      expect(master.calls, ['pass:pedro']);
    });

    testWidgets('"Continuar como mestre" passes nothing (CTL-33)',
        (tester) async {
      await pump(
        tester,
        _state(
          view: _view(people: const [_pedroReady]),
          passMasterCandidates: const [_pedroReady],
        ),
      );

      await tester.tap(find.text('Passar mestre'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Pedro, Tenor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar como mestre'));
      await tester.pumpAndSettle();

      expect(master.calls, isEmpty);
      expect(find.text('Sala 4827'), findsOneWidget);
    });

    testWidgets(
        'nobody can take the room: the sheet says why (CTL-32); without a '
        'song "Passar mestre" is still offered (CTL-31)', (tester) async {
      await pump(
        tester,
        _state(view: _view(song: null, localReady: false)),
      );

      await tester.tap(find.text('Passar mestre'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ninguém pode receber agora. Só quem já carregou a música.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'passing: every control is off and "Passando o mestre para Pedro…" '
        'says why (CTL-38)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(
            song: _aveTempo,
            phase: RoomPhase.playing,
            handingOverTo: 'Pedro',
            people: const [_pedroReady],
          ),
          passMasterCandidates: const [_pedroReady],
        ),
      );

      expect(find.text('Passando o mestre para Pedro…'), findsOneWidget);
      expect(primaryButton(tester).onPressed, isNull);
      expect(tonal(tester, 'Marcar início do loop').onPressed, isNull);
      expect(tonal(tester, 'Metrônomo ♩ 72').onPressed, isNull);
      expect(tonal(tester, 'Passar mestre').onPressed, isNull);
      expect(find.text('Trocar música'), findsNothing);
      await tester.tap(find.text('Passar mestre'));
      await tester.pumpAndSettle();
      expect(find.text('Pedro, Tenor'), findsNothing);
      expect(master.calls, isEmpty);
    });

    testWidgets(
        'passing a room with no song still says "Passando o mestre para '
        'Pedro…" and "Escolher música" is off (CTL-38)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(song: null, localReady: false, handingOverTo: 'Pedro'),
        ),
      );

      expect(find.text('Passando o mestre para Pedro…'), findsOneWidget);
      expect(tonal(tester, 'Escolher música').onPressed, isNull);
    });

    testWidgets(
        'after the handover the old master goes to the singer screen, not '
        'the Biblioteca (CTL-36)', (tester) async {
      await pump(tester, _state(), hostRoom: true, extra: [
        playbackRemoteProvider.overrideWithValue(_FakeRemote()),
      ]);

      activeRoom.swapTo(RoomRole.member, masterName: 'Pedro');
      master.emit(const MasterRoomState(inRoom: false));
      await tester.pumpAndSettle();

      expect(find.text('route:member'), findsOneWidget);
      expect(find.text('route:library'), findsNothing);
    });

    testWidgets(
        'the new master sees "Você agora é o Mestre." once when the room '
        'opens (CTL-37)', (tester) async {
      await pump(tester, _state(), extra: [
        roomRoleNoticeProvider.overrideWith((ref) => 'Você agora é o Mestre.'),
      ]);
      await tester.pump();

      expect(find.text('Você agora é o Mestre.'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MasterRoomScreen)),
      );
      expect(container.read(roomRoleNoticeProvider), isNull);
      await tester.pump(const Duration(seconds: 3));
    });

    for (final (name, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets(
          'loop, metronome row, refusal and the warning fit 360 dp at 130 % '
          'in the $name theme, one primary', (tester) async {
        await pump(
          tester,
          _state(
            view: _view(
              song: _aveTempo,
              phase: RoomPhase.playing,
              loopStartMs: 41000,
              loopEndMs: 72000,
              metronomeOn: true,
              closingSoon: true,
              clickFailed: true,
              people: const [_pedroReady],
            ),
            loopRefused: true,
            listening: const RoomListeningState(metronomeOn: true),
            passMasterCandidates: const [_pedroReady],
          ),
          theme: theme,
          textScale: 1.3,
          size: const Size(360, 800),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(PrimaryButton), findsOneWidget);
        for (final label in ['Desligar loop', 'Metrônomo ♩ 72']) {
          final button = find.ancestor(
            of: find.text(label, findRichText: true),
            matching: find.byType(TonalButton),
          );
          expect(tester.getSize(button).height,
              greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
        }
        // The body's list (the warning now sits in its own fixed block).
        final list = find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first;
        await tester.scrollUntilVisible(
          find.text('Passar mestre'),
          200,
          scrollable: list,
        );
        await tester.scrollUntilVisible(
          find.byType(MixTrackRow),
          200,
          scrollable: list,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Visitantes', () {
    const anaVisitor = RehearsalPerson(
      id: _ana,
      name: 'Ana',
      status: PersonStatus.loading,
      role: MemberRole.visitor,
      audio: AudioAccess.requested,
    );

    testWidgets(
        'the requests say each role; "Aprovar como visitante" only for a '
        'Cantor request (VIS-08, VIS-09, VIS-11)', (tester) async {
      await pump(
        tester,
        _state(requests: const [
          RoomPersonView(id: _pedro, name: 'Pedro'),
          RoomPersonView(id: _ana, name: 'Ana', memberRole: MemberRole.visitor),
        ]),
      );

      await tester.tap(find.text('2 pedidos para entrar'));
      await tester.pumpAndSettle();

      expect(find.text('quer entrar como Cantor'), findsOneWidget);
      expect(find.text('quer entrar como Visitante'), findsOneWidget);
      expect(find.text('Aprovar como visitante'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Aprovar Pedro como visitante'));
      await tester.tap(find.bySemanticsLabel('Aprovar Ana'));

      expect(master.calls, ['approveVisitor:pedro', 'approve:ana']);
    });

    testWidgets(
        'a Visitante row answers its audio request from "Pessoas" '
        '(VIS-13, VIS-31)', (tester) async {
      await pump(
        tester,
        _state(view: _view(people: const [_pedroReady, anaVisitor])),
      );

      expect(find.textContaining('Visitante · pediu áudio'), findsOneWidget);
      expect(find.textContaining('Cantor · pronto'), findsOneWidget);
      await tester.tap(find.text('Liberar áudio'));
      await tester.tap(find.text('Recusar'));

      expect(master.calls, ['grant:ana', 'refuse:ana']);
    });

    testWidgets('"Ana pediu áudio." shows as a toast (VIS-31)', (tester) async {
      await pump(tester, _state());

      master.toastController.add('Ana pediu áudio.');
      await tester.pump();
      await tester.pump();

      expect(find.text('Ana pediu áudio.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
        'the header counts only Mestre and Cantores: no Visitante "ainda '
        'carregando" (VIS-14)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(people: const [
            _pedroReady,
            RehearsalPerson(
              id: _ana,
              name: 'Ana',
              status: PersonStatus.loading,
              role: MemberRole.visitor,
            ),
          ]),
        ),
      );

      expect(find.text('2 de 2 prontos'), findsOneWidget);
      expect(find.textContaining('ainda carregando'), findsNothing);
      expect(find.textContaining('Visitante · sem áudio'), findsOneWidget);
    });

    testWidgets('without a song the list says "Ana · Visitante" (VIS-15)',
        (tester) async {
      await pump(
        tester,
        _state(
          view: _view(
            song: null,
            localReady: false,
            people: const [_pedroReady, anaVisitor],
          ),
        ),
      );

      expect(find.text('Na sala · 2 de 8'), findsOneWidget);
      expect(find.bySemanticsLabel('Ana, Visitante'), findsOneWidget);
      expect(find.bySemanticsLabel('Pedro, Cantor'), findsOneWidget);
    });

    testWidgets('a Visitante request fits 360 dp at 130 % in the dark theme',
        (tester) async {
      await pump(
        tester,
        _state(view: _view(people: const [_pedroReady, anaVisitor])),
        theme: AppTheme.dark,
        textScale: 1.3,
        size: const Size(360, 800),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(PrimaryButton), findsOneWidget);
      // The list scrolls above the fixed footer (SAL-03).
      await tester.scrollUntilVisible(
        find.text('Liberar áudio'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final grant = find.ancestor(
          of: find.text('Liberar áudio'), matching: find.byType(TonalButton));
      expect(tester.getSize(grant).height,
          greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
    });
  });
  // telas-sala (#14): the layout of §6.9. What can go wrong:
  // - "Encerrar" stays beside the primary action, or the code moves off the
  //   top line; the requests button scrolls away or does not open the sheet
  //   (SAL-01);
  // - the footer loses an item or puts them in another order (SAL-02);
  // - "Silenciar" or the primary scrolls with the list, or the naipe and the
  //   mix sit in the fixed footer (SAL-03);
  // - with 8 people the primary or "Silenciar" is pushed off screen (SAL-04);
  // - a size, scale or theme overflows or fails a guideline (SAL-11).
  group('layout (telas-sala)', () {
    final eight = [
      for (final (i, name) in [
        'Ana Clara',
        'Pedro Henrique',
        'Beatriz',
        'João',
        'Maria Eduarda',
        'Lucas',
        'Fernanda',
        'Rafael',
      ].indexed)
        RehearsalPerson(
          id: ParticipantId('p$i'),
          name: name,
          status: i.isEven ? PersonStatus.ready : PersonStatus.loading,
          naipe: NaipeKey(
              [Naipe.soprano, Naipe.contralto, Naipe.tenor, Naipe.bass][i % 4]),
          latencyMs: 40 + i,
        ),
    ];

    Finder body() => find.byType(ListView);

    // Fully on screen and not cut by the scroll area it sits in.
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

    testWidgets(
        '"Encerrar" left and "Sala 4827" right on the top line; the requests '
        'button below it opens the sheet; no "Encerrar" in the footer '
        '(SAL-01)', (tester) async {
      await pump(
        tester,
        _state(requests: const [RoomPersonView(id: _ana, name: 'Ana')]),
        size: const Size(390, 844),
      );

      final end = tester.getRect(find.byType(DestructiveButton));
      final code = tester.getRect(find.text('Sala 4827'));
      expect(find.byType(DestructiveButton), findsOneWidget);
      expect(end.left, lessThan(code.left));
      expect(end.center.dy, closeTo(code.center.dy, 1));
      expect(
          tester
              .widget<DestructiveButton>(find.byType(DestructiveButton))
              .label,
          'Encerrar');
      // Above the scroll area, so far from the primary action.
      expect(end.bottom, lessThanOrEqualTo(tester.getRect(body()).top));

      final requests = find.ancestor(
          of: find.text('1 pedido para entrar'),
          matching: find.byType(TonalButton));
      final button = tester.getRect(requests);
      expect(button.top, greaterThanOrEqualTo(end.bottom));
      expect(button.bottom, lessThanOrEqualTo(tester.getRect(body()).top));
      expect(button.width, 390 - 2 * CantaeSpacing.space5);

      await tester.tap(requests);
      await tester.pumpAndSettle();
      expect(find.text('Pedidos para entrar'), findsOneWidget);
    });

    testWidgets(
        'the warning and "Manter aberta" fixed above the list; the footer, '
        'top to bottom: "Trecho recusado", controls, "Silenciar", the reason, '
        'the primary (SAL-02)', (tester) async {
      await pump(
        tester,
        _state(
          view: _view(closingSoon: true, handingOverTo: 'Pedro'),
          loopRefused: true,
        ),
      );

      final bodyTop = tester.getRect(body()).top;
      for (final item in [
        find.text('A sala fecha em 5 min sem atividade'),
        find.text('Manter aberta'),
      ]) {
        expect(find.descendant(of: body(), matching: item), findsNothing);
        expect(tester.getRect(item).bottom, lessThanOrEqualTo(bodyTop),
            reason: '$item');
      }
      final order = [
        find.text('Trecho recusado'),
        find.text('Marcar início do loop'),
        find.text('Silenciar'),
        find.text('Passando o mestre para Pedro…').last,
        find.text('Iniciar para todos'),
      ];
      final bodyBottom = tester.getRect(body()).bottom;
      var previous = bodyBottom;
      for (final item in order) {
        final top = tester.getRect(item).top;
        expect(top, greaterThanOrEqualTo(previous), reason: '$item');
        previous = top;
      }
      expect(find.descendant(of: body(), matching: find.text('Silenciar')),
          findsNothing);
    });

    testWidgets(
        'only the middle scrolls: header, list, naipe and mix in it; '
        '"Silenciar" and the primary out of it (SAL-03)', (tester) async {
      await pump(tester, _state());

      for (final inside in [
        find.text('Ave Verum Corpus'),
        find.byType(SegmentedControl<MasterTab>),
        find.byType(ParticipantRow),
        find.byType(NaipeSelector),
        find.byType(MixSlider),
      ]) {
        expect(find.descendant(of: body(), matching: inside), findsWidgets,
            reason: '$inside');
      }
      for (final outside in [
        find.text('Silenciar'),
        find.byType(PrimaryButton),
        find.byType(MasterRoomControls),
        find.byType(DestructiveButton),
      ]) {
        expect(find.descendant(of: body(), matching: outside), findsNothing,
            reason: '$outside');
      }
    });

    for (final (phase, icon) in [
      (RoomPhase.stopped, Icons.play_arrow_rounded),
      (RoomPhase.playing, Icons.pause_rounded),
      (RoomPhase.paused, Icons.play_arrow_rounded),
    ]) {
      testWidgets('the primary shows $icon when $phase', (tester) async {
        final semantics = tester.ensureSemantics();
        await pump(tester, _state(view: _view(phase: phase)));

        expect(
          find.descendant(
              of: find.byType(PrimaryButton), matching: find.byIcon(icon)),
          findsOneWidget,
        );
        semantics.dispose();
      });
    }

    testWidgets('"Silenciar" shows a speaker; "Voltar o áudio" a crossed one',
        (tester) async {
      await pump(tester, _state());
      expect(
        find.descendant(
            of: find.ancestor(
                of: find.text('Silenciar'), matching: find.byType(TonalButton)),
            matching: find.byIcon(Icons.volume_up_rounded)),
        findsOneWidget,
      );

      await pump(
          tester, _state(listening: const RoomListeningState(silenced: true)));
      expect(
        find.descendant(
            of: find.ancestor(
                of: find.text('Voltar o áudio'),
                matching: find.byType(TonalButton)),
            matching: find.byIcon(Icons.volume_off_rounded)),
        findsOneWidget,
      );
    });

    testWidgets(
        'below 700 dp "Silenciar" sits beside the primary, which is wider; at '
        '844 dp it sits above it', (tester) async {
      Finder silence() => find.ancestor(
          of: find.text('Silenciar'), matching: find.byType(TonalButton));

      await pump(tester, _state(), size: const Size(360, 640));
      expect(tester.getCenter(silence()).dy,
          closeTo(tester.getCenter(find.byType(PrimaryButton)).dy, 1));
      expect(tester.getSize(find.byType(PrimaryButton)).width,
          greaterThan(tester.getSize(silence()).width));

      await pump(tester, _state(), size: const Size(390, 844));
      expect(tester.getRect(silence()).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(PrimaryButton)).top));
    });

    testWidgets('the requests button is a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester,
          _state(requests: const [RoomPersonView(id: _ana, name: 'Ana')]));

      final node = tester.getSemantics(find.ancestor(
          of: find.text('1 pedido para entrar'),
          matching: find.byType(TonalButton)));
      var live = false;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        if (n.flagsCollection.isLiveRegion) live = true;
      }
      expect(live, isTrue);
      semantics.dispose();
    });

    testWidgets('passes the layout matrix with 8 people and a request (SAL-11)',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: [
            masterRoomProvider.overrideWith((ref) => _FakeMaster(_state(
                  view: _view(
                    people: eight,
                    phase: RoomPhase.paused,
                    closingSoon: true,
                  ),
                  requests: const [RoomPersonView(id: _ana, name: 'Ana')],
                ))),
            activeRoomProvider.overrideWith(
              (ref) => FakeActiveRoomNotifier(inRoom: false),
            ),
          ],
          child: const MasterRoomScreen(),
        ),
      );
    });

    // Measured with the real Geist font, as on a phone (the fake-font SAL-11
    // matrix above still checks overflow and tap targets at every scale).
    group('real font', () {
      setUpAll(loadGeistFonts);

      // 200 %: with 8 people the primary and "Silenciar" stay whole; the
      // loop and metronome row may need the footer to scroll (SAL-04).
      for (final size in layoutMatrixSizes) {
        testWidgets(
            'with 8 people "Silenciar" and the primary are whole at '
            '${size.width.toInt()}x${size.height.toInt()} 2.0 (SAL-04)',
            (tester) async {
          await pump(
            tester,
            _state(view: _view(people: eight, metronomeOn: true)),
            size: size,
            textScale: 2,
          );

          expect(tester.takeException(), isNull);
          expectFullyVisible(tester, find.byType(PrimaryButton), size);
          expectFullyVisible(tester, find.text('Silenciar'), size);
        });
      }

      // #17 item 7 (RLS-08): the worst case (warning + request + refused
      // loop + song) cut "Iniciar" and "Silenciar" at 320/360x640 200 %.
      // Failure modes: either button clipped by the footer scroll, or the
      // fixed rows pushed off the screen.
      for (final size in layoutMatrixSizes) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
              'worst case: the primary and "Silenciar" are whole at '
              '${size.width.toInt()}x${size.height.toInt()} $scale (RLS-08)',
              (tester) async {
            await pump(
              tester,
              _state(
                view: _view(people: eight, closingSoon: true),
                requests: const [RoomPersonView(id: _ana, name: 'Ana')],
                loopRefused: true,
              ),
              size: size,
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.byType(PrimaryButton), size);
            expectFullyVisible(tester, find.text('Silenciar'), size);
          });
        }
      }

      // ui-reviewer #1 (RLS-10): with the primary fixed first, the warning
      // at 640 dp and 200 % left the scrolling footer 0 dp tall (320) or
      // 9 dp (360), so loop and metronome could not be reached. A control is
      // about 150 dp tall here, so whole is impossible; reachable is not.
      // At 360 the list gives way until the footer shows one touch target.
      // At 320 the top block (warning + "Manter aberta", half the screen)
      // and the fixed rows leave about 45 dp for list and footer together:
      // the footer takes all of it (limit accepted by the user 2026-12-24;
      // any tap of the Mestre, "Manter aberta" first, clears the warning).
      // Failure modes: a footer too short to drag; a control that, scrolled
      // to, shows less than the room it could have.
      for (final width in [320.0, 360.0]) {
        final size = Size(width, 640);
        testWidgets(
            'worst case at ${width.toInt()}x640 2.0: loop and metronome can '
            'be scrolled to and tapped (RLS-10)', (tester) async {
          await pump(
            tester,
            _state(
              view: _view(people: eight, closingSoon: true),
              requests: const [RoomPersonView(id: _ana, name: 'Ana')],
              loopRefused: true,
            ),
            size: size,
            textScale: 2,
          );

          expect(tester.takeException(), isNull);
          for (final control in [
            find.text('Marcar início do loop'),
            find.textContaining('Metrônomo'),
          ]) {
            await tester.ensureVisible(control);
            await tester.pumpAndSettle();
            final viewport = tester.getRect(find
                .ancestor(of: control, matching: find.byType(Scrollable))
                .first);
            final shown = viewport.intersect(tester.getRect(control));
            if (width == 360) {
              expect(shown.height,
                  greaterThanOrEqualTo(CantaeSpacing.minTouchTarget - 0.5),
                  reason: '$control');
            } else {
              // All ~45 dp left, less the footer's 12 dp top padding.
              expect(viewport.height, greaterThanOrEqualTo(33),
                  reason: '$control');
              expect(shown.height, closeTo(viewport.height, 0.5),
                  reason: '$control fills the footer');
            }
          }
        });
      }

      // #17 item 6 (RLS-09..11): with the warning and a request at 640 dp
      // and 200 %, the top block scrolled and hid the warning behind the
      // requests button. Failure modes: the warning or "Manter aberta" out
      // of view; the requests button clipped instead of reachable.
      for (final width in [320.0, 360.0]) {
        final size = Size(width, 640);
        testWidgets(
            'warning and a request at ${width.toInt()}x640 2.0: the warning '
            'and "Manter aberta" whole, the requests button reachable '
            '(RLS-10, RLS-11)', (tester) async {
          await pump(
            tester,
            _state(
              view: _view(people: eight, closingSoon: true),
              requests: const [RoomPersonView(id: _ana, name: 'Ana')],
            ),
            size: size,
            textScale: 2,
          );

          expect(tester.takeException(), isNull);
          expectFullyVisible(
              tester, find.text('A sala fecha em 5 min sem atividade'), size);
          expectFullyVisible(tester, find.text('Manter aberta'), size);

          // Priority 4 scrolls first: inside the top block, whole once
          // scrolled to (RLS-09, RLS-10).
          final requests = find.text('1 pedido para entrar');
          final warning = find.text('A sala fecha em 5 min sem atividade');
          expect(tester.getRect(requests).top,
              greaterThan(tester.getRect(warning).top));
          await tester.ensureVisible(requests);
          await tester.pumpAndSettle();
          expectFullyVisible(tester, requests, size);
        });
      }

      // Validation gap 3 (RLS-09/10 edge): once the warning goes away
      // ("Manter aberta" or any action), the requests button it pushed into
      // the top block's scroll is back in view. Failure mode: the button
      // stays scrolled out after the warning is gone.
      testWidgets(
          'the warning going away at 320x640 2.0 brings the requests button '
          'back into view (RLS-10)', (tester) async {
        const size = Size(320, 640);
        await pump(
          tester,
          _state(
            view: _view(people: eight, closingSoon: true),
            requests: const [RoomPersonView(id: _ana, name: 'Ana')],
          ),
          size: size,
          textScale: 2,
        );
        final requests = find.text('1 pedido para entrar');
        final viewport = tester.getRect(find
            .ancestor(of: requests, matching: find.byType(Scrollable))
            .first);
        expect(
            viewport.contains(tester.getRect(requests).bottomCenter), isFalse,
            reason: 'precondition: the warning pushes it out');

        master.state = master.state.copyWith(view: _view(people: eight));
        await tester.pumpAndSettle();

        expect(find.text('A sala fecha em 5 min sem atividade'), findsNothing);
        expectFullyVisible(tester, requests, size);
      });

      // #17 item 8 (RLS-12): right after a refused "Marcar fim do loop" the
      // banner sat above the footer's visible part. Failure mode: the banner
      // appears but stays scrolled out of view.
      for (final (size, scale) in [
        (const Size(320, 640), 1.3),
        (const Size(360, 640), 1.3),
        (const Size(390, 844), 2.0),
      ]) {
        for (final closing in [false, true]) {
          testWidgets(
              'a refused loop end shows "Trecho recusado" whole at '
              '${size.width.toInt()}x${size.height.toInt()} $scale'
              '${closing ? ' with the warning and a request' : ''} (RLS-12)',
              (tester) async {
            await pump(
              tester,
              _state(
                view: _view(
                    people: eight,
                    phase: RoomPhase.playing,
                    metronomeOn: true,
                    closingSoon: closing,
                    pendingLoopStartMs: 41000),
                requests: closing
                    ? const [RoomPersonView(id: _ana, name: 'Ana')]
                    : const [],
              ),
              size: size,
              textScale: scale,
            );
            expect(find.text('Trecho recusado'), findsNothing);

            master.state = master.state.copyWith(loopRefused: true);
            await tester.pump();
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.text('Trecho recusado'), size);
          });
        }
      }

      // The 25-min warning sits in the fixed top block, not in the footer
      // scroll (ui-reviewer round 2).
      for (final size in layoutMatrixSizes) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets(
              'the closing warning and "Manter aberta" are whole at '
              '${size.width.toInt()}x${size.height.toInt()} $scale',
              (tester) async {
            await pump(
              tester,
              _state(view: _view(people: eight, closingSoon: true)),
              size: size,
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            expectFullyVisible(
                tester, find.text('A sala fecha em 5 min sem atividade'), size);
            expectFullyVisible(tester, find.text('Manter aberta'), size);
          });
        }
      }

      testWidgets(
          'with a request and a refused loop too, "Manter aberta" is whole at '
          '320x640 1.3', (tester) async {
        const size = Size(320, 640);
        await pump(
          tester,
          _state(
            view: _view(people: eight, closingSoon: true),
            requests: const [RoomPersonView(id: _ana, name: 'Ana')],
            loopRefused: true,
          ),
          size: size,
          textScale: 1.3,
        );

        expect(tester.takeException(), isNull);
        expectFullyVisible(tester, find.text('Manter aberta'), size);
        expectFullyVisible(
            tester, find.text('A sala fecha em 5 min sem atividade'), size);
      });

      for (final size in layoutMatrixSizes) {
        for (final scale in [1.0, 1.3]) {
          testWidgets(
              'with 8 people the loop and metronome row with its reasons, '
              '"Silenciar" and the primary are fully on screen, both 56 dp, at '
              '${size.width.toInt()}x${size.height.toInt()} $scale (SAL-04)',
              (tester) async {
            await pump(
              tester,
              _state(view: _view(people: eight, metronomeOn: true)),
              size: size,
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            expectFullyVisible(tester, find.byType(MasterRoomControls), size);
            expectFullyVisible(tester, find.byType(PrimaryButton), size);
            expectFullyVisible(tester, find.text('Silenciar'), size);
            final silence = find.ancestor(
                of: find.text('Silenciar'), matching: find.byType(TonalButton));
            for (final button in [find.byType(PrimaryButton), silence]) {
              expect(tester.getSize(button).height,
                  greaterThanOrEqualTo(CantaeSpacing.roomActionHeight));
            }
          });
        }
      }
    });
  });
}

Matcher _contains(Rect inner) => predicate<Rect>(
      (outer) =>
          inner.left >= outer.left - 0.5 &&
          inner.top >= outer.top - 0.5 &&
          inner.right <= outer.right + 0.5 &&
          inner.bottom <= outer.bottom + 0.5,
      'contains $inner',
    );
