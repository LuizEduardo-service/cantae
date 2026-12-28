import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:cantae/data/rehearsal_room/rehearsal_member.dart';
import 'package:cantae/domain/entities/lyric_line.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/room_exit_notice.dart';
import 'package:cantae/presentation/providers/room_listening.dart';
import 'package:cantae/presentation/providers/visitor_room_notifier.dart';
import 'package:cantae/presentation/screens/room_visitor/visitor_room_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/theme/cantae_spacing.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/lyric_view.dart';
import 'package:cantae/presentation/widgets/mix_slider.dart';
import 'package:cantae/presentation/widgets/mix_track_row.dart';
import 'package:cantae/presentation/widgets/mono_numbers_text.dart';
import 'package:cantae/presentation/widgets/naipe_selector.dart';
import 'package:cantae/presentation/widgets/playback_progress.dart';
import 'package:cantae/presentation/widgets/segmented_control.dart';
import 'package:cantae/presentation/widgets/status_pill.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/room_fakes.dart';
import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

// States of the Tela do Visitante (UI_SPEC §6.11) and what can go wrong:
// - top: no "Sair", or the pill is not "Visitante" / "Conexão fraca" /
//   "× Sem rede" (VIS-17/18);
// - header: with no song a song shows, or "Aguardando o Mestre escolher a
//   música" is missing; with a song "Sala de Marina · tocando / pausado
//   0:52" or "· parado" is wrong, the time is not in Geist Mono or does
//   not follow the position; the loop caption is missing (VIS-19..21);
// - lyrics: missing, with the "Próxima é sua" highlight, or no sentence
//   for a song without timed lyrics (VIS-22/23);
// - the fixed sentence is missing, or a naipe / mix / metronome / loop /
//   playback control shows (VIS-24/25);
// - "Sair" leaves without asking, or "Continuar na sala" leaves anyway
//   (VIS-26); the room ending keeps the Visitante or the Biblioteca gets
//   no notice (VIS-27);
// - the audio card shows the wrong text or action in a state, or its
//   action does not reach the notifier (VIS-28/29/32/35/37/48);
// - more than one primary action; a theme or 360 dp at 130 % breaks; a
//   button under 44 dp; the card is not announced.
const _lyrics = [
  LyricLine(text: 'Ave verum corpus', onsetMs: 1000, naipe: Naipe.soprano),
  LyricLine(text: 'natum de Maria', onsetMs: 5000, naipe: Naipe.tenor),
];

const _sentence = 'Visitantes acompanham a letra. Só o Mestre controla a sala.';

VisitorRoomState _state({
  bool song = true,
  MemberLoad? load,
  VisitorAudio audio = VisitorAudio.none,
  RoomPhase phase = RoomPhase.stopped,
  MemberConnection connection = MemberConnection.synced,
  List<LyricLine> lyrics = _lyrics,
  int? loopStartMs,
  int? loopEndMs,
  bool silenced = false,
}) =>
    VisitorRoomState(
      inRoom: true,
      masterName: 'Marina',
      listening: RoomListeningState(silenced: silenced),
      view: RehearsalMemberView(
        manifest: song
            ? RoomSongManifest(
                songId: 'ave-verum',
                songRevision: 1,
                name: 'Ave Verum Corpus',
                author: 'W. A. Mozart',
                version: '',
                tracks: const [],
                lyrics: lyrics,
              )
            : null,
        song: null,
        load: load ?? (song ? MemberLoad.noAudio : MemberLoad.waiting),
        state: RoomPlaybackState(
          songId: 'ave-verum',
          songRevision: 1,
          phase: phase,
          loopStartMs: loopStartMs,
          loopEndMs: loopEndMs,
        ),
        connection: connection,
        visitor: true,
        audio: audio,
      ),
    );

class _FakeVisitor extends StateNotifier<VisitorRoomState>
    implements VisitorRoomNotifier {
  _FakeVisitor(super.state);

  final calls = <String>[];
  final positionValue = ValueNotifier<int>(0);
  final toastController = StreamController<String>.broadcast();

  void emit(VisitorRoomState next) => state = next;

  @override
  ValueListenable<int> get position => positionValue;

  @override
  Stream<String> get toasts => toastController.stream;

  @override
  Future<void> requestAudio() async => calls.add('request');

  @override
  Future<void> cancelAudioRequest() async => calls.add('cancel');

  @override
  Future<void> toggleSilence() async => calls.add('silence');

  @override
  Future<void> setSilenced(bool silenced) async =>
      calls.add('silenced:$silenced');

  @override
  Future<void> retryLoad() async => calls.add('retry');

  @override
  Future<void> leave() async {
    calls.add('leave');
    state = VisitorRoomState(inRoom: false, masterName: state.masterName);
  }
}

void main() {
  late _FakeVisitor visitor;

  Future<void> pump(
    WidgetTester tester,
    VisitorRoomState initial, {
    ThemeData? theme,
    double textScale = 1,
    Size size = const Size(800, 2000),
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
              builder: (_, __) => const VisitorRoomScreen(),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        visitorRoomProvider
            .overrideWith((ref) => visitor = _FakeVisitor(initial)),
        activeRoomProvider
            .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: false)),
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
    router.pushNamed('room-member');
    await tester.pumpAndSettle();
  }

  StatusPill pill(WidgetTester tester) =>
      tester.widget<StatusPill>(find.byType(StatusPill));

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'no song: "Sala de Marina", "Aguardando o Mestre escolher a música", '
      '"Sair", "Visitante" and the fixed sentence (VIS-17, VIS-19, VIS-24)',
      (tester) async {
    await pump(tester, _state(song: false));

    expect(find.text('Sair'), findsOneWidget);
    expect(pill(tester).label, 'Visitante');
    expect(pill(tester).variant, StatusPillVariant.neutral);
    expect(find.text('Sala de Marina'), findsOneWidget);
    expect(find.text('Aguardando o Mestre escolher a música'), findsOneWidget);
    expect(find.byType(LyricView), findsNothing);
    expect(find.text('Esta música não tem letra sincronizada.'), findsNothing);
    expect(find.text(_sentence), findsOneWidget);
  });

  testWidgets(
      'playing: the song, "Sala de Marina · tocando 0:52" in Geist Mono '
      'following the position (VIS-20)', (tester) async {
    await pump(tester, _state(phase: RoomPhase.playing));

    expect(find.text('Ave Verum Corpus'), findsOneWidget);
    visitor.positionValue.value = 52000;
    await tester.pump();

    final line = tester.widget<MonoNumbersText>(find.byWidgetPredicate(
        (w) => w is MonoNumbersText && w.text.startsWith('Sala de Marina')));
    expect(line.text, 'Sala de Marina · tocando 0:52');
    final rich = tester.widget<RichText>(find.descendant(
        of: find.byWidget(line), matching: find.byType(RichText)));
    final spans = <InlineSpan>[];
    rich.text.visitChildren((span) {
      spans.add(span);
      return true;
    });
    final time =
        spans.whereType<TextSpan>().firstWhere((s) => s.text == '0:52');
    expect(time.style?.fontFamily, 'Geist Mono');
  });

  testWidgets('paused and stopped headers (VIS-20)', (tester) async {
    await pump(tester, _state(phase: RoomPhase.paused));
    visitor.positionValue.value = 52000;
    await tester.pump();
    expect(find.text('Sala de Marina · pausado 0:52'), findsOneWidget);

    visitor.emit(_state());
    await tester.pump();
    expect(find.text('Sala de Marina · parado'), findsOneWidget);
  });

  testWidgets('a loop shows "Repetindo trecho 0:41–1:12" (VIS-21)',
      (tester) async {
    await pump(
      tester,
      _state(phase: RoomPhase.playing, loopStartMs: 41000, loopEndMs: 72000),
    );

    expect(find.text('Repetindo trecho 0:41–1:12'), findsOneWidget);
    final caption = tester.widget<MonoNumbersText>(find.byWidgetPredicate(
        (w) => w is MonoNumbersText && w.text == 'Repetindo trecho 0:41–1:12'));
    final rich = tester.widget<RichText>(find.descendant(
        of: find.byWidget(caption), matching: find.byType(RichText)));
    final spans = <InlineSpan>[];
    rich.text.visitChildren((span) {
      spans.add(span);
      return true;
    });
    for (final t in ['0:41', '1:12']) {
      final time = spans.whereType<TextSpan>().firstWhere((s) => s.text == t);
      expect(time.style?.fontFamily, 'Geist Mono', reason: t);
    }
  });

  testWidgets(
      'the lyrics follow the room position without "Próxima é sua" '
      '(VIS-22)', (tester) async {
    await pump(tester, _state(phase: RoomPhase.playing));

    visitor.positionValue.value = 5500;
    await tester.pump();

    final lyrics = tester.widget<LyricView>(find.byType(LyricView));
    expect(lyrics.userVoicePart, isNull);
    expect(lyrics.cursor.current, 1);
    expect(find.text('Próxima é sua'), findsNothing);
  });

  testWidgets(
      'a song without timed lyrics says "Esta música não tem letra '
      'sincronizada." (VIS-23)', (tester) async {
    await pump(tester, _state(lyrics: const []));

    expect(
        find.text('Esta música não tem letra sincronizada.'), findsOneWidget);
    expect(find.byType(LyricView), findsNothing);
  });

  testWidgets('no naipe, mix, metronome, loop or playback control (VIS-25)',
      (tester) async {
    await pump(
      tester,
      _state(
        phase: RoomPhase.playing,
        load: MemberLoad.ready,
        audio: VisitorAudio.granted,
        loopStartMs: 41000,
        loopEndMs: 72000,
      ),
    );

    expect(find.byType(NaipeSelector), findsNothing);
    expect(find.byType(SegmentedControl<Object?>), findsNothing);
    expect(find.byType(MixSlider), findsNothing);
    expect(find.byType(MixTrackRow), findsNothing);
    expect(find.byType(Slider), findsNothing);
    expect(find.byType(PlaybackProgress), findsNothing);
    for (final label in [
      'Pausar para todos',
      'Iniciar para todos',
      'Marcar início do loop',
      'Desligar loop',
    ]) {
      expect(find.text(label), findsNothing);
    }
    expect(find.textContaining('Metrônomo'), findsNothing);
  });

  testWidgets(
      'no audio: "Você está sem áudio" and the one primary "Pedir áudio" '
      '(VIS-28, VIS-29)', (tester) async {
    await pump(tester, _state());

    expect(find.text('Você está sem áudio'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    await tapText(tester, 'Pedir áudio');
    expect(visitor.calls, ['request']);
  });

  testWidgets('asked: "Pedido enviado" and "Cancelar pedido" (VIS-29, VIS-30)',
      (tester) async {
    await pump(tester, _state(audio: VisitorAudio.requested));

    expect(find.text('Pedido enviado'), findsOneWidget);
    expect(find.text('Pedir áudio'), findsNothing);
    expect(find.byType(PrimaryButton), findsNothing);
    await tapText(tester, 'Cancelar pedido');
    expect(visitor.calls, ['cancel']);
  });

  testWidgets(
      'granted and loading: "Áudio liberado" and "Carregando a música…" '
      '(VIS-32)', (tester) async {
    await pump(
      tester,
      _state(audio: VisitorAudio.granted, load: MemberLoad.loading),
    );

    expect(find.text('Áudio liberado'), findsOneWidget);
    expect(find.text('Carregando a música…'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsNothing);
  });

  testWidgets(
      'granted and loaded: "Silenciar" / "Voltar o áudio" toggle '
      '(VIS-35)', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      _state(audio: VisitorAudio.granted, load: MemberLoad.ready),
    );

    expect(find.text('Áudio liberado'), findsOneWidget);
    expect(find.text('Carregando a música…'), findsNothing);
    await tapText(tester, 'Silenciar');
    expect(visitor.calls, ['silence']);

    visitor.emit(_state(
        audio: VisitorAudio.granted, load: MemberLoad.ready, silenced: true));
    await tester.pump();
    expect(find.text('Voltar o áudio'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.text('Voltar o áudio'))
          .getSemanticsData()
          .flagsCollection
          .isToggled,
      Tristate.isTrue,
    );
    semantics.dispose();
  });

  testWidgets(
      'a song already here: "Áudio liberado" and "Você já tem esta música." '
      '(VIS-48)', (tester) async {
    await pump(
      tester,
      _state(audio: VisitorAudio.ownSong, load: MemberLoad.ready),
    );

    expect(find.text('Áudio liberado'), findsOneWidget);
    expect(find.text('Você já tem esta música.'), findsOneWidget);
    expect(find.text('Silenciar'), findsOneWidget);
  });

  testWidgets(
      'a failed load: "Não deu para carregar a música." and "Tentar de '
      'novo" (VIS-37)', (tester) async {
    await pump(
      tester,
      _state(audio: VisitorAudio.granted, load: MemberLoad.failed),
    );

    expect(find.text('Não deu para carregar a música.'), findsOneWidget);
    await tapText(tester, 'Tentar de novo');
    expect(visitor.calls, ['retry']);
  });

  testWidgets('the pill shows a weak or lost connection (VIS-18)',
      (tester) async {
    await pump(tester, _state(connection: MemberConnection.weak));
    expect(pill(tester).label, 'Conexão fraca');
    expect(pill(tester).variant, StatusPillVariant.weak);

    visitor.emit(_state(connection: MemberConnection.offline));
    await tester.pump();
    expect(pill(tester).label, '× Sem rede');
    expect(pill(tester).variant, StatusPillVariant.offline);
  });

  testWidgets(
      '"Sair" asks first; "Continuar na sala" stays, "Sair da sala" leaves '
      'to the Biblioteca (VIS-26)', (tester) async {
    await pump(tester, _state());

    await tapText(tester, 'Sair');
    expect(find.text('Sair da sala?'), findsOneWidget);
    expect(find.text('Você deixa de acompanhar o ensaio.'), findsOneWidget);
    await tapText(tester, 'Continuar na sala');
    expect(visitor.calls, isEmpty);
    expect(find.text(_sentence), findsOneWidget);

    await tapText(tester, 'Sair');
    await tapText(tester, 'Sair da sala');
    expect(visitor.calls, ['leave']);
    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('the room ends: the Biblioteca gets the notice (VIS-27)',
      (tester) async {
    await pump(tester, _state());

    visitor.emit(const VisitorRoomState(
      inRoom: false,
      masterName: 'Marina',
      exitNotice: 'O Mestre encerrou a sala.',
    ));
    await tester.pumpAndSettle();

    expect(find.text('route:library'), findsOneWidget);
    final container =
        ProviderScope.containerOf(tester.element(find.text('route:library')));
    expect(container.read(roomExitNoticeProvider), 'O Mestre encerrou a sala.');
  });

  testWidgets('a toast from the notifier shows (VIS-33)', (tester) async {
    await pump(tester, _state());

    visitor.toastController.add('Marina não liberou o áudio.');
    await tester.pump();
    await tester.pump();

    expect(find.text('Marina não liberou o áudio.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('out of the room the screen goes to the Biblioteca',
      (tester) async {
    await pump(tester, const VisitorRoomState(inRoom: false));

    expect(find.text('route:library'), findsOneWidget);
  });

  testWidgets('the audio card and the header are live regions', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, _state(audio: VisitorAudio.requested));

    for (final text in ['Pedido enviado', 'Sala de Marina · parado']) {
      final node = tester.getSemantics(find
          .ancestor(
            of: find.text(text),
            matching: find.byWidgetPredicate(
                (w) => w is Semantics && (w.properties.liveRegion ?? false)),
          )
          .first);
      expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue,
          reason: text);
    }
    semantics.dispose();
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets(
        'every card state fits 360 dp at 130 % in the $name theme, with '
        'at most one primary and buttons of 44 dp', (tester) async {
      for (final state in [
        _state(song: false),
        _state(audio: VisitorAudio.requested, phase: RoomPhase.playing),
        _state(audio: VisitorAudio.granted, load: MemberLoad.loading),
        _state(
          audio: VisitorAudio.ownSong,
          load: MemberLoad.ready,
          phase: RoomPhase.playing,
          loopStartMs: 41000,
          loopEndMs: 72000,
        ),
        _state(audio: VisitorAudio.granted, load: MemberLoad.failed),
        _state(connection: MemberConnection.offline),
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
        for (final type in [PrimaryButton, TonalButton]) {
          for (final element in find.byType(type).evaluate()) {
            expect(tester.getSize(find.byWidget(element.widget)).height,
                greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
          }
        }
        expect(tester.getSize(find.byType(StatusPill)).height,
            greaterThanOrEqualTo(CantaeSpacing.minTouchTarget));
      }
    });
  }

  // LMX-16..18, LMX-20, LMX-25: 4 sizes x 3 font scales x 2 themes.
  group('layout matrix', () {
    setUpAll(loadGeistFonts);

    Future<void> matrix(
      WidgetTester tester,
      VisitorRoomState state, {
      required List<String> whole,
      String? onScreen,
    }) =>
        expectLayoutMatrix(
          tester,
          (_) => ProviderScope(
            overrides: [
              visitorRoomProvider.overrideWith((ref) => _FakeVisitor(state)),
              activeRoomProvider
                  .overrideWith((ref) => FakeActiveRoomNotifier(inRoom: false)),
            ],
            child: const VisitorRoomScreen(),
          ),
          settle: true,
          verify: (combination) {
            expectTextNotCut(tester, find.text('Sair'));
            for (final label in whole) {
              expectTextNotCut(tester, find.text(label));
            }
            if (onScreen != null) {
              expect(tester.getRect(find.text(onScreen)).bottom,
                  lessThanOrEqualTo(combination.size.height),
                  reason: '"$onScreen" below the screen');
            }
          },
        );

    testWidgets('audio released, playing, with lyrics fits (LMX-16)',
        (tester) async {
      await matrix(
        tester,
        _state(
          audio: VisitorAudio.granted,
          load: MemberLoad.ready,
          phase: RoomPhase.playing,
        ),
        whole: ['Ave Verum Corpus', 'Áudio liberado', 'Silenciar'],
        onScreen: 'Silenciar',
      );
    });

    testWidgets('no song fits (LMX-17)', (tester) async {
      await matrix(
        tester,
        _state(song: false),
        whole: ['Sala de Marina', 'Aguardando o Mestre escolher a música'],
      );
    });

    testWidgets('the load-failure banner fits (LMX-18)', (tester) async {
      await matrix(
        tester,
        _state(audio: VisitorAudio.granted, load: MemberLoad.failed),
        whole: [
          'Ave Verum Corpus',
          'Não deu para carregar a música.',
          'Tentar de novo',
        ],
      );
    });
  });
}
