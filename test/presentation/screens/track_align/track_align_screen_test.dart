import 'dart:async';

import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/presentation/providers/audio_playback_engine_provider.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/track_align_notifier.dart';
import 'package:cantae/presentation/screens/track_align/track_align_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/listen_toggle.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:cantae/presentation/widgets/time_code_field.dart';

import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

class _FakeAudioPlaybackEngine implements AudioPlaybackEngine {
  bool throwOnLoad = false;
  int? durationMsValue = 10000;
  final _positionController = StreamController<int>.broadcast();

  void emitPosition(int ms) => _positionController.add(ms);

  @override
  Future<void> loadSong(Song song) async {
    if (throwOnLoad) throw Exception('load failed');
  }

  @override
  Future<void> playAt(DateTime scheduledStart) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seekAllTo(int timelineMs) async {}

  @override
  Future<void> setTrackMuted(String trackId, bool muted) async {}

  @override
  Future<void> setTrackSolo(String trackId, bool solo) async {}

  @override
  Future<void> setTrackVolume(String trackId, double volume) async {}

  @override
  Future<void> addTrack(SongTrack track, {bool exemptFromSolo = false}) async {}

  @override
  Future<void> setDucked(bool ducked) async {}

  @override
  Future<void> removeTrack(String trackId) async {}

  @override
  Future<void> setTrackStartDelayMs(String trackId, int startDelayMs) async {}

  @override
  int? get durationMs => durationMsValue;

  final Map<String, int> trackDurations = {};

  @override
  int? trackDurationMs(String trackId) => trackDurations[trackId];

  @override
  Stream<int> get positionMs => _positionController.stream;
}

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository({this.initialSong, this.saveResult});

  Song? initialSong;
  Result<Unit, StorageFailure>? saveResult;
  Song? savedSong;

  @override
  Future<Result<Song, Failure>> getById(String id) async {
    final song = initialSong;
    if (song == null) {
      return Result.failure(NotFoundFailure(code: 'song_not_found'));
    }
    return Result.success(song);
  }

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) async {
    savedSong = song;
    return saveResult ?? const Result.success(Unit());
  }

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async =>
      const Result.success(<Song>[]);

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

Song _songWith({int sopranoDelayMs = 0, List<SongTrack>? tracks}) => Song(
      id: 'song-1',
      name: 'Ave Maria',
      author: 'Caccini',
      tracks: tracks ??
          [
            SongTrack(
              id: 'soprano',
              filePath: '/tmp/soprano.mp3',
              naipe: Naipe.soprano,
              startDelayMs: sopranoDelayMs,
            ),
            const SongTrack(
              id: 'contralto',
              filePath: '/tmp/contralto.mp3',
              naipe: Naipe.contralto,
            ),
          ],
    );

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/track-align/song-1',
    routes: [
      GoRoute(
        path: '/',
        name: 'library',
        builder: (context, state) => const Text('route:library'),
      ),
      GoRoute(
        path: '/songs/:id',
        name: 'song-detail',
        builder: (context, state) =>
            Text('route:song-detail:${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/track-align/:id',
        name: 'track-align',
        builder: (context, state) =>
            TrackAlignScreen(songId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/song-editor/:id',
        name: 'track-upload',
        builder: (_, state) => Text(
          'route:track-upload:${state.pathParameters['id']}'
          '${state.uri.query.isEmpty ? '' : '?${state.uri.query}'}',
        ),
      ),
      // Approved change (studio T22): `studio` takes the song id.
      GoRoute(
        path: '/studio/:id',
        name: 'studio',
        builder: (context, state) =>
            Text('route:studio:${state.pathParameters['id']}'),
      ),
    ],
  );
}

Widget _wrap({
  required _FakeAudioPlaybackEngine engine,
  required _FakeSongRepository repo,
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: [
      audioPlaybackEngineProvider.overrideWithValue(engine),
      songRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: _buildRouter(),
    ),
  );
}

void main() {
  group('TrackAlignScreen', () {
    testWidgets('carregando: esqueleto, sem TrackAlignRow nem rodapé', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(PrimaryButton), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('sem faixas: EmptyState com ações para studio e track-upload', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo =
          _FakeSongRepository(initialSong: _songWith(tracks: const []));
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('Sem faixas'), findsOneWidget);

      await tester.tap(find.text('Cortar áudio no Studio'));
      await tester.pumpAndSettle();
      expect(find.text('route:studio:song-1'), findsOneWidget);
    });

    testWidgets('sem faixas: "Enviar faixa" abre as faixas da música (UPL-17)',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo =
          _FakeSongRepository(initialSong: _songWith(tracks: const []));
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enviar faixa'));
      await tester.pumpAndSettle();
      expect(find.text('route:track-upload:song-1'), findsOneWidget);
    });

    testWidgets('os naipes novos seguem a ordem padrão (NAI-02)',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(
        initialSong: _songWith(tracks: const [
          SongTrack(id: 'b', filePath: '/tmp/b.mp3', naipe: Naipe.bass),
          SongTrack(id: 'br', filePath: '/tmp/br.mp3', naipe: Naipe.baritone),
          SongTrack(
              id: 'mz', filePath: '/tmp/mz.mp3', naipe: Naipe.mezzoSoprano),
        ]),
      );
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      final ys = [
        for (final name in ['Mezzo-soprano', 'Barítono', 'Baixo'])
          tester.getTopLeft(find.text(name)).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(ys.toSet(), hasLength(3));
    });

    // DIV-11: divisões no lugar do naipe, 1 antes da 2.
    testWidgets('Soprano 1 e 2 aparecem antes do Tenor, com S1 e S2',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(
        initialSong: _songWith(tracks: const [
          SongTrack(id: 't', filePath: '/tmp/t.mp3', naipe: Naipe.tenor),
          SongTrack(
              id: 's2',
              filePath: '/tmp/s2.mp3',
              naipe: Naipe.soprano,
              division: 2),
          SongTrack(
              id: 's1',
              filePath: '/tmp/s1.mp3',
              naipe: Naipe.soprano,
              division: 1),
        ]),
      );
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('S1'), findsOneWidget);
      expect(find.text('S2'), findsOneWidget);
      final ys = [
        for (final name in ['Soprano 1', 'Soprano 2', 'Tenor'])
          tester.getTopLeft(find.text(name)).dy,
      ];
      expect(ys[0], lessThan(ys[1]));
      expect(ys[1], lessThan(ys[2]));
    });

    testWidgets('um naipe extra aparece com o nome e o selo (UPL-16)',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(
        initialSong: _songWith(tracks: const [
          SongTrack(
            id: 'soprano',
            filePath: '/tmp/soprano.mp3',
            naipe: Naipe.soprano,
          ),
          SongTrack(
            id: 'solista',
            filePath: '/tmp/solista.mp3',
            naipe: Naipe.custom,
            customNaipe: CustomNaipe(id: 'n1', name: 'Solista'),
          ),
        ]),
      );
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('Solista'), findsOneWidget);
      // Soprano's "S" and Solista's initial.
      expect(
        find.descendant(
          of: find.byType(VoicePartBadge),
          matching: find.text('S'),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets(
      'não encontrada: EmptyState "não encontrada" + voltar à Biblioteca',
      (tester) async {
        final engine = _FakeAudioPlaybackEngine();
        final repo = _FakeSongRepository();
        await tester.pumpWidget(_wrap(engine: engine, repo: repo));
        await tester.pumpAndSettle();

        expect(find.text('Música não encontrada'), findsOneWidget);

        await tester.tap(find.text('Voltar à Biblioteca'));
        await tester.pumpAndSettle();

        expect(find.text('route:library'), findsOneWidget);
      },
    );

    testWidgets('erro ao carregar o motor: InlineBanner erro + Tentar de novo',
        (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine()..throwOnLoad = true;
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('Tentar de novo'), findsOneWidget);

      engine.throwOnLoad = false;
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();

      expect(find.text('Tentar de novo'), findsNothing);
    });

    testWidgets(
      'carregado: um TrackAlignRow por naipe com faixa, campos de trecho e rodapé',
      (tester) async {
        final engine = _FakeAudioPlaybackEngine();
        final repo = _FakeSongRepository(initialSong: _songWith());
        await tester.pumpWidget(_wrap(engine: engine, repo: repo));
        await tester.pumpAndSettle();

        expect(find.text('Soprano'), findsOneWidget);
        expect(find.text('Contralto'), findsOneWidget);
        expect(find.text('Tenor'), findsNothing);
        await tester.scrollUntilVisible(find.text('Fim'), 200,
            scrollable: find.byType(Scrollable).first);
        expect(find.text('Início'), findsOneWidget);
        expect(find.text('Fim'), findsOneWidget);
        expect(find.text('Ouvir em loop'), findsOneWidget);
        expect(find.text('Salvar atrasos'), findsOneWidget);
      },
    );

    testWidgets('editar o atraso reflete no provider e na linha', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      // The delay is sent on done (TCF-08, TCF-16).
      await tester.enterText(find.byType(TextField).first, '00015');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(find.text('00:01.5'), findsOneWidget);
    });

    testWidgets('a instrução fala do atraso e do som, sem solo (LST-12)',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      expect(
          find.text('Ajuste o atraso de entrada de cada naipe. Desligue o '
              'som das faixas que você não quer ouvir no teste.'),
          findsOneWidget);
    });

    testWidgets('tocar o botão de som reflete visualmente na linha', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ListenToggle).first);
      await tester.pumpAndSettle();

      final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacity.opacity, 0.25);
    });

    group('"Testar trecho" fields (TCF-17, TCF-18)', () {
      Finder field(String label) => find.widgetWithText(TextField, label).last;
      TrackAlignState state(WidgetTester tester) => ProviderScope.containerOf(
              tester.element(find.byType(TrackAlignScreen)))
          .read(trackAlignProvider('song-1'));

      // Taller rows (track time, ALT-01) push the fields past the lazy list's
      // first build.
      Future<void> toLoop(WidgetTester tester) =>
          tester.scrollUntilVisible(find.text('Fim'), 200,
              scrollable: find.byType(Scrollable).first);

      Future<void> submit(WidgetTester tester, String label, String digits,
          {bool done = true}) async {
        await tester.enterText(field(label), digits);
        await tester.pump();
        if (!done) return;
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
      }

      testWidgets('typing sends nothing; done sets the start and the end',
          (tester) async {
        await tester.pumpWidget(_wrap(
            engine: _FakeAudioPlaybackEngine(),
            repo: _FakeSongRepository(initialSong: _songWith())));
        await tester.pumpAndSettle();
        await toLoop(tester);
        expect(find.text('00:02.0'), findsOneWidget);

        await submit(tester, 'Início', '00010', done: false);
        expect(state(tester).loopStartMs, 0);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(state(tester).loopStartMs, 1000);

        await submit(tester, 'Fim', '00015');
        expect(state(tester).loopEndMs, 1500);
      });

      // Regression (Verifier iteration 3): an end already at the song end,
      // capped again, showed "Tempo inválido.".
      testWidgets('an end past the song end, twice, shows no warning (TCF-23)',
          (tester) async {
        await tester.pumpWidget(_wrap(
            engine: _FakeAudioPlaybackEngine(),
            repo: _FakeSongRepository(initialSong: _songWith())));
        await tester.pumpAndSettle();
        await toLoop(tester);

        await submit(tester, 'Fim', '00120'); // 12 s on a 10 s song
        await tester.pump();
        expect(state(tester).loopEndMs, 10000);
        await submit(tester, 'Fim', '00150');
        await tester.pump();
        expect(state(tester).loopEndMs, 10000);
        expect(find.text('00:10.0'), findsOneWidget);
        expect(find.text('Tempo inválido.'), findsNothing);
      });

      // Regression (ui-reviewer round 3): the start pushed the end while the
      // end had focus; leaving the end untouched showed "Tempo inválido.".
      testWidgets('a pushed end that has focus shows the new end (TCF-22)',
          (tester) async {
        await tester.pumpWidget(_wrap(
            engine: _FakeAudioPlaybackEngine(),
            repo: _FakeSongRepository(initialSong: _songWith())));
        await tester.pumpAndSettle();
        await toLoop(tester);

        await tester.enterText(field('Início'), '00050');
        await tester.tap(field('Fim')); // the start leaves, pushing the end
        await tester.pumpAndSettle();
        expect(state(tester).loopEndMs, 7000);
        expect(find.text('00:07.0'), findsOneWidget);

        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(state(tester).loopEndMs, 7000);
        expect(find.text('Tempo inválido.'), findsNothing);
      });

      testWidgets('an invalid or refused time reverts', (tester) async {
        await tester.pumpWidget(_wrap(
            engine: _FakeAudioPlaybackEngine(),
            repo: _FakeSongRepository(initialSong: _songWith())));
        await tester.pumpAndSettle();
        await toLoop(tester);

        await submit(tester, 'Início', '00999'); // 00:99.9
        expect(state(tester).loopStartMs, 0);
        expect(find.text('00:00.0'), findsWidgets);

        // TCF-18: a refused end (before the start) reverts and says so.
        await submit(tester, 'Fim', '00000');
        await tester.pump();
        expect(state(tester).loopEndMs, 2000);
        expect(
            find.descendant(
                of: field('Fim'), matching: find.text('Tempo inválido.')),
            findsOneWidget);

        // TCF-22: a start past the end pushes the end along.
        await submit(tester, 'Início', '00050');
        await tester.pump();
        expect(
            (state(tester).loopStartMs, state(tester).loopEndMs), (5000, 7000));
      });
    });

    testWidgets('"Ouvir em loop" vira "Parar" enquanto testando', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ouvir em loop'));
      await tester.pumpAndSettle();

      expect(find.text('Parar'), findsOneWidget);

      await tester.tap(find.text('Parar'));
      await tester.pumpAndSettle();

      expect(find.text('Ouvir em loop'), findsOneWidget);
    });

    // Screen failure modes (ALT-17, ALT-19): the rows never get the clock,
    // the loop range or the track durations; the caption is missing.
    testWidgets('each row follows the test clock with its own delay',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine()
        ..trackDurations['soprano'] = 9000
        ..trackDurations['contralto'] = 8800;
      final repo =
          _FakeSongRepository(initialSong: _songWith(sopranoDelayMs: 1200));
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();
      Finder rich(String text) => find.text(text, findRichText: true);

      expect(rich('0:00.0 / 0:09.0'), findsOneWidget);
      expect(rich('entra em 0:01.2'), findsOneWidget);
      expect(rich('0:00.0 / 0:08.8'), findsOneWidget);

      await tester.tap(find.text('Ouvir em loop'));
      await tester.pumpAndSettle();
      engine.emitPosition(1500);
      // The event arrives in a microtask; the next frame shows it.
      await tester.pump();
      await tester.pump();

      expect(rich('0:00.3 / 0:09.0'), findsOneWidget);
      expect(rich('0:01.5 / 0:08.8'), findsOneWidget);
      expect(find.textContaining('entra em', findRichText: true), findsNothing);

      await tester.tap(find.text('Parar'));
      await tester.pumpAndSettle();
      expect(rich('0:00.0 / 0:08.8'), findsOneWidget);
      expect(rich('entra em 0:01.2'), findsOneWidget);
    });

    testWidgets('"Testar trecho" says the waves show this range (ALT-17)',
        (tester) async {
      await tester.pumpWidget(_wrap(
          engine: _FakeAudioPlaybackEngine(),
          repo: _FakeSongRepository(initialSong: _songWith())));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Fim'), 200,
          scrollable: find.byType(Scrollable).first);

      expect(find.text('Testar trecho'), findsOneWidget);
      expect(find.text('As ondas acima mostram este trecho.'), findsOneWidget);
      // Under the fields, not glued to the section label (ui-reviewer).
      expect(
        tester.getTopLeft(find.text('As ondas acima mostram este trecho.')).dy,
        greaterThanOrEqualTo(
            tester.getBottomLeft(find.widgetWithText(TextField, 'Fim')).dy),
      );
    });

    testWidgets('"Salvar atrasos" bem-sucedido mostra Toast "Atrasos salvos"', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar atrasos'));
      await tester.pump();

      expect(find.text('Atrasos salvos'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2600));
    });

    testWidgets('"Salvar atrasos" com falha mostra erro inline', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(
        initialSong: _songWith(),
        saveResult: Result.failure(StorageFailure(code: 'save_failed')),
      );
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar atrasos'));
      await tester.pumpAndSettle();

      // The banner sits at the end of the list; with 48 dp rows it is built
      // only after scrolling (see layout-base tasks.md, T2 note).
      await tester.scrollUntilVisible(
        find.text('Não foi possível salvar'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Não foi possível salvar'), findsOneWidget);
    });

    testWidgets(
      'voltar com alterações não salvas abre ConfirmSheet; confirmando navega',
      (tester) async {
        final engine = _FakeAudioPlaybackEngine();
        final repo = _FakeSongRepository(initialSong: _songWith());
        await tester.pumpWidget(_wrap(engine: engine, repo: repo));
        await tester.pumpAndSettle();

        // The delay is sent on done (TCF-08, TCF-16).
        await tester.enterText(find.byType(TextField).first, '00015');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        await tester.tap(find.text('‹ Ave Maria'));
        await tester.pumpAndSettle();

        expect(find.text('Descartar alterações?'), findsOneWidget);

        await tester.tap(find.text('Descartar alterações'));
        await tester.pumpAndSettle();

        expect(find.text('route:song-detail:song-1'), findsOneWidget);
      },
    );

    testWidgets(
      'voltar com alterações não salvas; cancelar no ConfirmSheet mantém a tela',
      (tester) async {
        final engine = _FakeAudioPlaybackEngine();
        final repo = _FakeSongRepository(initialSong: _songWith());
        await tester.pumpWidget(_wrap(engine: engine, repo: repo));
        await tester.pumpAndSettle();

        // The delay is sent on done (TCF-08, TCF-16).
        await tester.enterText(find.byType(TextField).first, '00015');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        await tester.tap(find.text('‹ Ave Maria'));
        await tester.pumpAndSettle();

        expect(find.text('Descartar alterações?'), findsOneWidget);

        await tester.tap(find.text('Continuar editando'));
        await tester.pumpAndSettle();

        expect(find.text('Descartar alterações?'), findsNothing);
        expect(find.text('route:song-detail:song-1'), findsNothing);
        expect(find.text('00:01.5'), findsOneWidget);
      },
    );

    // Regression (ui-reviewer): the value being typed was lost on system
    // back, and the screen left without asking.
    testWidgets('system back sends the delay being typed, then asks (TCF-25)',
        (tester) async {
      await tester.pumpWidget(_wrap(
          engine: _FakeAudioPlaybackEngine(),
          repo: _FakeSongRepository(initialSong: _songWith())));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '00015');
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Descartar alterações?'), findsOneWidget);
      expect(find.text('00:01.5'), findsOneWidget);
    });

    testWidgets(
        'system back with a field focused and nothing changed leaves '
        '(TCF-25)', (tester) async {
      final router = _buildRouter();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          audioPlaybackEngineProvider
              .overrideWithValue(_FakeAudioPlaybackEngine()),
          songRepositoryProvider
              .overrideWithValue(_FakeSongRepository(initialSong: _songWith())),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ));
      router.go('/songs/song-1');
      await tester.pumpAndSettle();
      router.push('/track-align/song-1');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Descartar alterações?'), findsNothing);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('system back with unsaved changes asks first too (NAV-21)',
        (tester) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();
      // The delay is sent on done (TCF-08, TCF-16).
      await tester.enterText(find.byType(TextField).first, '00015');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Descartar alterações?'), findsOneWidget);

      await tester.tap(find.text('Descartar alterações'));
      await tester.pumpAndSettle();
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('voltar sem alterações navega direto, sem confirmação', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(_wrap(engine: engine, repo: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('‹ Ave Maria'));
      await tester.pumpAndSettle();

      expect(find.text('Descartar alterações?'), findsNothing);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('renders under the dark theme without throwing', (
      tester,
    ) async {
      final engine = _FakeAudioPlaybackEngine();
      final repo = _FakeSongRepository(initialSong: _songWith());
      await tester.pumpWidget(
        _wrap(engine: engine, repo: repo, theme: AppTheme.dark),
      );
      await tester.pumpAndSettle();

      expect(find.text('Soprano'), findsOneWidget);
    });
  });

  // Measured with the real fonts, as on a phone.
  // The widest time line: a duration and a delay past the Início, so
  // "0:00.0 / 3:15.0" and "entra em 0:01.2" are laid out (ALT-01, ALT-03).
  _FakeAudioPlaybackEngine widestEngine() => _FakeAudioPlaybackEngine()
    ..trackDurations['soprano'] = 195000
    ..trackDurations['contralto'] = 194200;

  group('with Geist', () {
    setUpAll(loadGeistFonts);

    testWidgets(
        'delay and loop fields fit every size, scale and theme '
        '(TCF-19)', (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: [
            audioPlaybackEngineProvider.overrideWithValue(widestEngine()),
            songRepositoryProvider.overrideWithValue(_FakeSongRepository(
                initialSong: _songWith(sopranoDelayMs: 1200))),
          ],
          child: const TrackAlignScreen(songId: 'song-1'),
        ),
        verify: (_) => _expectTimesFit(tester),
        settle: true,
      );
    });

    // The list builds only what shows: scroll to the last field at the
    // narrowest size with the largest fonts (TCF-19).
    for (final scale in layoutMatrixScales) {
      testWidgets('the last time field fits at 320x640, font $scale (TCF-19)',
          (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: ProviderScope(
            overrides: [
              audioPlaybackEngineProvider.overrideWithValue(widestEngine()),
              songRepositoryProvider.overrideWithValue(_FakeSongRepository(
                  initialSong: _songWith(sopranoDelayMs: 1200))),
            ],
            child: MaterialApp(
                theme: AppTheme.light,
                home: const TrackAlignScreen(songId: 'song-1')),
          ),
        ));
        await tester.pumpAndSettle();
        // To the end of the page, where the last field is.
        await tester.drag(
            find.byType(Scrollable).first, const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(find.byType(TimeCodeField), findsWidgets);
        expect(tester.takeException(), isNull);
        _expectTimesFit(tester);
      });
    }
  });
}

/// Every built time field shows its whole text, without scrolling inside.
void _expectTimesFit(WidgetTester tester) {
  for (final element in find
      .descendant(
          of: find.byType(TimeCodeField), matching: find.byType(EditableText))
      .evaluate()) {
    RenderEditable? editable;
    void visit(RenderObject o) =>
        o is RenderEditable ? editable = o : o.visitChildren(visit);
    visit(element.renderObject!);
    final e = editable!;
    expect(e.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(e.size.width + 0.5),
        reason: 'time cut: "${e.text?.toPlainText()}"');
  }
}
