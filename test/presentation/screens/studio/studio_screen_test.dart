import 'dart:typed_data';

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/studio/extraction_plan.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/presentation/providers/song_detail_providers.dart';
import 'package:cantae/presentation/providers/studio_notifier.dart';
import 'package:cantae/presentation/screens/studio/studio_result_view.dart';
import 'package:cantae/presentation/screens/studio/studio_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/nav_pill.dart';
import 'package:cantae/presentation/widgets/waveform_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:cantae/presentation/widgets/time_code_field.dart';

import '../../../helpers/geist_fonts.dart';
import '../../../helpers/layout_matrix.dart';

// Failure modes (STU-02, 04..06, 15, 16, 18, 22, 28..31, 36, 38, 49, 50,
// 53, 63, 64): a state shows other words than the spec's, or two primary
// actions; "Lendo o áudio…" or the progress is silent for the screen
// reader, or reading offers an action; "Extrair faixas" runs with a
// blocking problem; overlapping segments or targets with a track extract
// without asking; "Cancelar" in the replace sheet still extracts; leaving
// with a source does not ask, or "Descartar rascunho" keeps the draft; a
// refused file or a full phone shows no toast; a missing source offers no
// way out; a missing waveform hides the cut; the dark theme or a large font
// at 360 dp breaks a state.

const _songId = 'song-1';

const _song = Song(
  id: _songId,
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  tracks: [SongTrack(id: 't1', filePath: '/l/s.m4a', naipe: Naipe.soprano)],
);

const _source = StudioSource(
  songId: _songId,
  fileName: 'ensaio-geral.mp3',
  format: AudioFormat.mp3,
  durationMs: 1200000,
  sizeBytes: 28000000,
  sha256: 'ab',
  hasWaveform: true,
);

StudioSegment _seg(String id, int start, int end, [SegmentTarget? target]) =>
    StudioSegment(id: id, startMs: start, endMs: end, target: target, order: 0);

const _sop = SegmentTarget.naipe(Naipe.soprano);
const _alto = SegmentTarget.naipe(Naipe.contralto);

StudioEditing _editing(
  List<StudioSegment> segments, {
  bool peaks = true,
  StudioToast? toast,
}) =>
    StudioEditing(
      source: _source,
      sourcePath: '/studio/song-1/source.mp3',
      segments: segments,
      peaks: peaks ? Uint8List.fromList([10, 200, 90]) : null,
      toast: toast,
    );

class _FakeStudio extends StateNotifier<StudioState> implements StudioNotifier {
  _FakeStudio(super.state);

  final calls = <String>[];
  ExtractionPlan? nextPlan;

  void set(StudioState s) => state = s;

  @override
  String get songId => _songId;
  @override
  Future<void> importSource() async => calls.add('import');
  @override
  void setPlayhead(int ms) => calls.add('playhead');
  @override
  void addSegment() => calls.add('add');
  @override
  void move(String id, SegmentEdge edge, int ms) => calls.add('move');
  @override
  void type(String id, SegmentEdge edge, String text) => calls.add('type');
  @override
  void setTarget(String id, SegmentTarget target) =>
      calls.add('target:$id:${target.naipe?.name}${target.division ?? ''}');
  @override
  void remove(String id) => calls.add('remove:$id');
  @override
  Future<void> flush() async => calls.add('flush');
  @override
  Future<void> preview(String id) async => calls.add('preview:$id');
  @override
  Future<void> stopPreview() async => calls.add('stop');
  @override
  Future<ExtractionPlan?> plan() async {
    calls.add('plan');
    return nextPlan;
  }

  @override
  Future<void> extract() async => calls.add('extract');
  @override
  void cancelExtraction() => calls.add('cancel');
  @override
  Future<void> keepSource() async => calls.add('keep');
  @override
  Future<void> deleteSource() async => calls.add('deleteSource');
  @override
  void retry() => calls.add('retry');
  @override
  Future<void> discard() async => calls.add('discard');
}

Future<_FakeStudio> _pump(
  WidgetTester tester,
  StudioState state, {
  ThemeData? theme,
  bool tall = false,
  Song song = _song,
}) async {
  if (tall) {
    // Every row of the list built at once.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final fake = _FakeStudio(state);
  final router = GoRouter(
    initialLocation: '/studio',
    routes: [
      GoRoute(
        path: '/songs/:id',
        name: 'song-detail',
        builder: (context, s) =>
            Text('route:song-detail:${s.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/songs/:id/align',
        name: 'track-align',
        builder: (context, s) =>
            Text('route:track-align:${s.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/studio',
        name: 'studio',
        builder: (context, s) => const StudioScreen(songId: _songId),
      ),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      studioProvider.overrideWith((ref, id) => fake),
      songByIdProvider.overrideWith((ref, id) async => Result.success(song)),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: router,
    ),
  ));
  await tester.pump();
  return fake;
}

Finder _live(String text) => find.ancestor(
      of: find.text(text, findRichText: true),
      matching: find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false)),
    );

PrimaryButton _primary(WidgetTester tester) =>
    tester.widget<PrimaryButton>(find.byType(PrimaryButton));

/// Lets a toast go away, so no timer is left pending.
Future<void> _toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 3));

void main() {
  group('empty (STU-02)', () {
    testWidgets('asks for the audio with "Importar áudio"', (tester) async {
      final fake = await _pump(tester, const StudioEmpty());

      expect(find.text('Importe o áudio com os naipes em sequência.'),
          findsOneWidget);
      // One primary action, the empty state's: no footer button besides it.
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(
          find.widgetWithText(PrimaryButton, 'Importar áudio'), findsOneWidget);
      await tester.tap(find.text('Importar áudio'));
      expect(fake.calls, ['import']);
    });

    testWidgets('leaves without asking (no source yet)', (tester) async {
      await _pump(tester, const StudioEmpty());

      await tester.tap(find.byType(NavPill));
      await tester.pumpAndSettle();

      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });
  });

  testWidgets(
      'reading: "Lendo o áudio…" as a live region and no action '
      '(STU-04)', (tester) async {
    await _pump(tester, const StudioReading());

    expect(_live('Lendo o áudio…'), findsOneWidget);
    expect(find.byType(NavPill), findsNothing);
    expect(find.byType(PrimaryButton), findsNothing);
    expect(find.byType(SecondaryButton), findsNothing);
  });

  group('toasts', () {
    testWidgets('an unreadable file (STU-05)', (tester) async {
      final fake = await _pump(tester, const StudioReading());
      fake.set(const StudioEmpty(StudioToast.unreadable));
      await tester.pump();

      expect(find.text('Não deu para ler este áudio. Use MP3, M4A ou WAV.'),
          findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets('a file too large (STU-06)', (tester) async {
      final fake = await _pump(tester, const StudioReading());
      fake.set(const StudioEmpty(StudioToast.tooLarge));
      await tester.pump();

      expect(find.text('Este áudio é grande demais para o Studio.'),
          findsOneWidget);
      await _toastGone(tester);
    });

    testWidgets('no space to extract (STU-38)', (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000, _sop)]));
      fake.set(
          _editing([_seg('a', 0, 5000, _sop)], toast: StudioToast.noSpace));
      await tester.pump();

      expect(find.text('Falta espaço no celular para extrair as faixas.'),
          findsOneWidget);
      await _toastGone(tester);
    });
  });

  group('editing', () {
    testWidgets('shows the source, the waveform and one primary',
        (tester) async {
      await _pump(tester, _editing([_seg('a', 0, 300000, _sop)]), tall: true);

      expect(find.text('ensaio-geral.mp3'), findsOneWidget);
      expect(find.text('Duração 20:00.0', findRichText: true), findsOneWidget);
      expect(find.byType(WaveformView), findsOneWidget);
      expect(find.text('Adicionar trecho'), findsOneWidget);
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(_primary(tester).label, 'Extrair faixas');
      expect(_primary(tester).onPressed, isNotNull);
    });

    testWidgets(
        'a segment without target disables "Extrair faixas" '
        '(STU-16)', (tester) async {
      await _pump(tester, _editing([_seg('a', 0, 5000)]));

      expect(find.text('Escolha o naipe deste trecho.'), findsOneWidget);
      expect(_primary(tester).onPressed, isNull);
    });

    testWidgets(
        'two segments for one target disable "Extrair faixas" '
        '(STU-15)', (tester) async {
      await _pump(tester,
          _editing([_seg('a', 0, 5000, _sop), _seg('b', 6000, 9000, _sop)]),
          tall: true);

      expect(
          find.text('Dois trechos para Soprano. Mude o destino de um deles.'),
          findsNWidgets(2));
      expect(_primary(tester).onPressed, isNull);
    });

    testWidgets('a segment under 0,5 s disables "Extrair faixas" (STU-18)',
        (tester) async {
      await _pump(tester, _editing([_seg('a', 0, 400, _sop)]));

      expect(find.text('Trecho curto demais (mínimo 0,5 s).'), findsOneWidget);
      expect(_primary(tester).onPressed, isNull);
    });

    testWidgets('16 segments: "Adicionar trecho" off with the limit (STU-22)',
        (tester) async {
      await _pump(
          tester,
          _editing([
            for (var i = 0; i < 16; i++)
              _seg('s$i', i * 10000, i * 10000 + 5000),
          ]));
      await tester.scrollUntilVisible(find.text('Máximo de 16 trechos.'), 300,
          scrollable: find.byType(Scrollable).first);

      expect(
          tester
              .widget<TonalButton>(
                  find.widgetWithText(TonalButton, 'Adicionar trecho'))
              .onPressed,
          isNull);
      expect(find.text('Máximo de 16 trechos.'), findsOneWidget);
    });

    testWidgets(
        'without a waveform: the warning and the cut still possible '
        '(STU-63)', (tester) async {
      await _pump(tester, _editing([_seg('a', 0, 5000, _sop)], peaks: false));

      expect(
          find.text('Não deu para desenhar a forma de onda.'), findsOneWidget);
      expect(find.byType(WaveformView), findsOneWidget);
      expect(_primary(tester).onPressed, isNotNull);
    });

    testWidgets('tapping the target opens the sheet and sets it (STU-14)',
        (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000)]));

      await tester.tap(find.text('Escolher naipe'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tenor'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['target:a:tenor']);
    });

    testWidgets('a divided song offers its divisions in the sheet (DIV-17)',
        (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000)]),
          song: const Song(
            id: _songId,
            name: 'Ave Verum',
            author: 'W. A. Mozart',
            tracks: [
              SongTrack(
                  id: 't1',
                  filePath: '/l/s1.m4a',
                  naipe: Naipe.soprano,
                  division: 1),
              SongTrack(
                  id: 't2',
                  filePath: '/l/s2.m4a',
                  naipe: Naipe.soprano,
                  division: 2),
            ],
          ));

      await tester.tap(find.text('Escolher naipe'));
      await tester.pumpAndSettle();
      expect(find.text('Soprano 1'), findsOneWidget);
      await tester.tap(find.text('Soprano 2'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['target:a:soprano2']);
    });
  });

  group('extract', () {
    final overlapping =
        _editing([_seg('a', 0, 10000, _sop), _seg('b', 8000, 20000, _alto)]);

    testWidgets('overlaps ask first; "Voltar" extracts nothing (STU-28)',
        (tester) async {
      final fake = await _pump(tester, overlapping);

      await tester.tap(find.text('Extrair faixas'));
      await tester.pumpAndSettle();
      expect(find.text('Há trechos sobrepostos'), findsOneWidget);
      expect(find.text('Extrair assim mesmo'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();

      expect(fake.calls, isEmpty);
    });

    testWidgets(
        'then the replace sheet lists the naipes; "Cancelar" '
        'extracts nothing (STU-29, STU-30)', (tester) async {
      final fake = await _pump(tester, overlapping);
      fake.nextPlan = ExtractionPlan.build(_song, overlapping.segments);

      await tester.tap(find.text('Extrair faixas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extrair assim mesmo'));
      await tester.pumpAndSettle();

      expect(find.text('Substituir faixas?'), findsOneWidget);
      expect(find.textContaining('Soprano'), findsWidgets);
      expect(
          find.text('Estes naipes já têm faixa: Soprano. As faixas novas '
              'entram no lugar delas.'),
          findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['plan']);
    });

    testWidgets('"Substituir faixas" extracts', (tester) async {
      final fake = await _pump(tester, overlapping);
      fake.nextPlan = ExtractionPlan.build(_song, overlapping.segments);

      await tester.tap(find.text('Extrair faixas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extrair assim mesmo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Substituir faixas'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['plan', 'extract']);
    });

    testWidgets('no overlap and no track to replace: extracts at once',
        (tester) async {
      final editing = _editing([_seg('b', 0, 5000, _alto)]);
      final fake = await _pump(tester, editing);
      fake.nextPlan = ExtractionPlan.build(_song, editing.segments);

      await tester.tap(find.text('Extrair faixas'));
      await tester.pumpAndSettle();

      expect(find.text('Substituir faixas?'), findsNothing);
      expect(fake.calls, ['plan', 'extract']);
    });
  });

  testWidgets(
      'extracting: "Soprano: 40 %" as a live region and "Cancelar '
      'extração" (STU-31, STU-36)', (tester) async {
    final editing = _editing([_seg('a', 0, 5000, _sop)]);
    final fake = await _pump(tester, StudioExtracting(editing, 'a', 40));

    expect(_live('Soprano: 40 %'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsNothing);
    await tester.tap(find.text('Cancelar extração'));

    expect(fake.calls, ['cancel']);
  });

  testWidgets('result: "Alinhar entradas" opens the Alinhamento (STU-42)',
      (tester) async {
    final editing = _editing([_seg('a', 0, 5000, _sop)]);
    await _pump(
        tester,
        StudioResult(
            editing: editing, created: editing.segments, failed: const []));

    expect(find.byType(StudioResultView), findsOneWidget);
    expect(find.byType(PrimaryButton), findsOneWidget);
    await tester.tap(find.text('Alinhar entradas'));
    await tester.pumpAndSettle();

    expect(find.text('route:track-align:song-1'), findsOneWidget);
  });

  group('source missing (STU-53)', () {
    testWidgets('says so and offers "Importar outro áudio"', (tester) async {
      final fake = await _pump(tester, const StudioSourceMissing());

      expect(find.text('O áudio deste corte não está mais disponível.'),
          findsOneWidget);
      await tester.tap(find.text('Importar outro áudio'));

      expect(fake.calls, ['import']);
    });

    testWidgets('"Descartar rascunho" asks, then discards', (tester) async {
      final fake = await _pump(tester, const StudioSourceMissing());

      await tester.tap(find.text('Descartar rascunho'));
      await tester.pumpAndSettle();
      expect(fake.calls, isEmpty);
      await tester
          .tap(find.widgetWithText(DestructiveButton, 'Descartar rascunho'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['discard']);
    });
  });

  group('leaving with a source (STU-49, STU-50)', () {
    testWidgets('asks; "Guardar rascunho" keeps it and leaves', (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000, _sop)]));

      await tester.tap(find.byType(NavPill));
      await tester.pumpAndSettle();
      expect(find.text('Descartar rascunho'), findsOneWidget);
      await tester.tap(find.text('Guardar rascunho'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['flush']);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('"Descartar rascunho" discards and leaves', (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000, _sop)]));

      await tester.tap(find.byType(NavPill));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar rascunho'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['discard']);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('system back asks; "Guardar rascunho" keeps it and leaves',
        (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000, _sop)]));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Sair do Studio?'), findsOneWidget);
      await tester.tap(find.text('Guardar rascunho'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['flush']);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('system back → "Descartar rascunho" discards and leaves',
        (tester) async {
      final fake = await _pump(tester, _editing([_seg('a', 0, 5000, _sop)]));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar rascunho'));
      await tester.pumpAndSettle();

      expect(fake.calls, ['discard']);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets('system back with no source leaves without asking',
        (tester) async {
      await _pump(tester, const StudioEmpty());

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Sair do Studio?'), findsNothing);
      expect(find.text('route:song-detail:song-1'), findsOneWidget);
    });

    testWidgets(
        'system back while reading or extracting stays (STU-04, '
        'STU-31)', (tester) async {
      final editing = _editing([_seg('a', 0, 5000, _sop)]);
      for (final state in <StudioState>[
        const StudioReading(),
        StudioExtracting(editing, 'a', 40),
      ]) {
        final fake = await _pump(tester, state);

        await tester.binding.handlePopRoute();
        // The progress indicator never settles.
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(StudioScreen), findsOneWidget, reason: '$state');
        expect(find.text('Sair do Studio?'), findsNothing);
        expect(fake.calls, isEmpty);
      }
    });
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('360 dp at 130 %, ${theme.brightness.name}: every state fits',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final editing = _editing(
          [_seg('a', 0, 10000, _sop), _seg('b', 8000, 9000)],
          peaks: false);
      for (final state in <StudioState>[
        const StudioEmpty(),
        const StudioReading(),
        const StudioSourceMissing(),
        editing,
        StudioExtracting(editing, 'a', 40),
        StudioResult(
            editing: editing,
            created: [editing.segments.first],
            failed: [editing.segments.last]),
      ]) {
        await _pump(tester, state, theme: theme);
        expect(tester.takeException(), isNull, reason: '$state');
      }
      expect(tester.getSize(find.byType(PrimaryButton)).height,
          greaterThanOrEqualTo(44));
    });
  }

  // Measured with the real fonts, as on a phone.
  group('with Geist', () {
    setUpAll(loadGeistFonts);

    testWidgets('segment time fields fit every size, scale and theme (TCF-19)',
        (tester) async {
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: [
            studioProvider.overrideWith((ref, id) => _FakeStudio(_editing([
                  _seg('a', 0, 300000, _sop),
                  _seg('b', 300000, 600000, _alto),
                ]))),
            songByIdProvider
                .overrideWith((ref, id) async => const Result.success(_song)),
          ],
          child: const StudioScreen(songId: _songId),
        ),
        verify: (_) => _expectTimesFit(tester),
        settle: true,
      );
    });

    for (final (name, state, title, action)
        in <(String, StudioState, String, String)>[
      ('empty', const StudioEmpty(), 'Nenhum áudio ainda', 'Importar áudio'),
      (
        'source missing',
        const StudioSourceMissing(),
        'Áudio indisponível',
        'Descartar rascunho'
      ),
    ]) {
      testWidgets('$name fits every size, scale and theme (LMX-28)',
          (tester) async {
        await expectLayoutMatrix(
          tester,
          (_) => ProviderScope(
            overrides: [
              studioProvider.overrideWith((ref, id) => _FakeStudio(state)),
              songByIdProvider
                  .overrideWith((ref, id) async => const Result.success(_song)),
            ],
            child: const StudioScreen(songId: _songId),
          ),
          settle: true,
          prepare: (_) async {
            await tester.ensureVisible(find.text(action));
            await tester.pumpAndSettle();
          },
          verify: (_) {
            expectTextNotCut(tester, find.text(title));
            expectTextNotCut(tester, find.text(action));
          },
        );
      });
    }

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
              studioProvider.overrideWith((ref, id) => _FakeStudio(_editing([
                    _seg('a', 0, 300000, _sop),
                    _seg('b', 300000, 600000, _alto),
                  ]))),
              songByIdProvider
                  .overrideWith((ref, id) async => const Result.success(_song)),
            ],
            child: MaterialApp(
                theme: AppTheme.light,
                home: const StudioScreen(songId: _songId)),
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
