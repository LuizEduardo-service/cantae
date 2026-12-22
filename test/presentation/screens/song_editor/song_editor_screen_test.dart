import 'dart:async';

import 'package:cantae/data/library/song_tracks_saver.dart';
import 'package:cantae/data/library/track_file_inspector.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/library/audio_file_check.dart';
import 'package:cantae/domain/library/track_file_picker.dart';
import 'package:cantae/domain/repositories/custom_naipe_repository.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/track_upload_providers.dart';
import 'package:cantae/presentation/screens/song_editor/song_editor_screen.dart';
import 'package:cantae/presentation/theme/app_theme.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/layout_matrix.dart';

// Screen states and flows (UI_SPEC §6.4, UPL-02..06, 11..14, 16, 18, 20, 21,
// 23). Failure modes: a state renders the wrong body; a rejection or picker
// failure is silent; "Salvar música" is enabled with an invalid name or
// accepts a second tap; save does not open the detail; the sheet adds an
// invalid or 5th naipe; Trocar/Remover skip the confirmation or ignore a
// cancel; leaving with changes does not ask; ?naipe= does not open the
// picker, or opens it twice; a received song offers file actions; the
// layout overflows at 360 dp and 130 %.
class _Picker implements TrackFilePicker {
  final results = <Result<PickedTrackFile?, StorageFailure>>[];
  int calls = 0;

  void next(String name) => results
      .add(Result.success(PickedTrackFile(path: '/in/$name', name: name)));

  @override
  Future<Result<PickedTrackFile?, StorageFailure>> pick() async {
    calls++;
    return results.isEmpty ? const Result.success(null) : results.removeAt(0);
  }

  @override
  Future<void> releaseTemporaryFiles() async {}
}

class _Inspector implements TrackFileInspector {
  final rejections = <String, String>{};
  Completer<void>? hold;

  @override
  Future<Result<InspectedTrackFile, ValidationFailure>> inspect(
    PickedTrackFile file,
  ) async {
    if (hold != null) await hold!.future;
    final code = rejections[file.name];
    if (code != null) return Result.failure(ValidationFailure(code: code));
    return Result.success(InspectedTrackFile(
      sourcePath: file.path,
      name: file.name,
      sizeBytes: 12 * 1024 * 1024 + 400 * 1024,
      sha256: 'sha-${file.name}',
      format: AudioFormat.mp3,
    ));
  }
}

class _Saver implements SongTracksSaver {
  final requests = <SongSaveRequest>[];
  bool fail = false;
  Completer<void>? hold;

  @override
  Future<Result<Song, Failure>> save(SongSaveRequest request) async {
    requests.add(request);
    if (hold != null) await hold!.future;
    if (fail) return Result.failure(StorageFailure(code: 'song_save_failed'));
    return Result.success(
        Song(id: request.songId, name: request.name, author: request.author));
  }
}

class _Songs implements SongRepository {
  Song? song;
  bool failRead = false;

  @override
  Future<Result<Song, Failure>> getById(String id) async {
    if (failRead) return Result.failure(StorageFailure(code: 'read_failed'));
    final s = song;
    if (s == null || s.id != id) {
      return Result.failure(NotFoundFailure(code: 'song_not_found'));
    }
    return Result.success(s);
  }

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() async =>
      Result.success([if (song != null) song!]);

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

class _Naipes implements CustomNaipeRepository {
  List<CustomNaipe> list = const [];

  @override
  Future<Result<List<CustomNaipe>, StorageFailure>> getAll() async =>
      Result.success(list);
}

const solista = CustomNaipe(id: 'n-solista', name: 'Solista');
const mezzo = CustomNaipe(id: 'n-mezzo', name: 'Mezzo');

Song _ave({SongOrigin origin = SongOrigin.created}) => Song(
      id: 'ave',
      name: 'Ave Verum Corpus',
      author: 'Mozart',
      origin: origin,
      tracks: const [
        SongTrack(
          id: 'sop',
          filePath: '/lib/sop.mp3',
          naipe: Naipe.soprano,
          startDelayMs: 400,
          fileName: 'soprano.mp3',
          fileSizeBytes: 2097152,
        ),
        SongTrack(id: 'ten', filePath: '/lib/ten.mp3', naipe: Naipe.tenor),
        SongTrack(
          id: 'sol',
          filePath: '/lib/sol.mp3',
          naipe: Naipe.custom,
          customNaipe: solista,
        ),
      ],
    );

class _Env {
  final picker = _Picker();
  final inspector = _Inspector();
  final saver = _Saver();
  final songs = _Songs();
  final naipes = _Naipes();
  var ids = 0;
}

Future<_Env> _open(
  WidgetTester tester, {
  String location = '/song-editor',
  Song? song,
  bool failRead = false,
  List<CustomNaipe> device = const [],
  ThemeData? theme,
  void Function(_Env env)? before,
  bool tall = true,
}) async {
  if (tall) {
    // Every row built at once; the 360 dp test keeps a phone-sized view.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final env = _Env();
  env.songs
    ..song = song
    ..failRead = failRead;
  env.naipes.list = device;
  before?.call(env);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      songRepositoryProvider.overrideWithValue(env.songs),
      customNaipeRepositoryProvider.overrideWithValue(env.naipes),
      trackFilePickerProvider.overrideWithValue(env.picker),
      trackFileInspectorProvider.overrideWithValue(env.inspector),
      songTracksSaverProvider.overrideWithValue(env.saver),
      newIdProvider.overrideWithValue(() => 'new-${env.ids++}'),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: '/',
            name: 'library',
            builder: (_, __) => const Text('route:library'),
          ),
          GoRoute(
            path: '/songs/:id',
            name: 'song-detail',
            builder: (_, s) =>
                Text('route:song-detail:${s.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/song-editor',
            name: 'song-create',
            builder: (_, __) => const SongEditorScreen(),
          ),
          GoRoute(
            path: '/song-editor/:id',
            name: 'track-upload',
            builder: (_, s) => SongEditorScreen(
              songId: s.pathParameters['id'],
              initialNaipe: switch (s.uri.queryParameters['naipe']) {
                final String n => Naipe.values.byName(n),
                null => null,
              },
            ),
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return env;
}

Finder _inRow(String slot, Finder finder) =>
    find.descendant(of: find.byKey(ValueKey('slot-$slot')), matching: finder);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pumpAndSettle();
  await tester.tap(finder.last);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

/// "Adicionar naipe" → a standard naipe: adds its row and opens the picker.
Future<void> _addStandard(WidgetTester tester, String name) async {
  await _tapText(tester, 'Adicionar naipe');
  await _tapText(tester, name);
}

PrimaryButton _saveButton(WidgetTester tester) => tester.widget<PrimaryButton>(
      find.widgetWithText(PrimaryButton, 'Salvar música'),
    );

void main() {
  group('SongEditorScreen — Nova música', () {
    // NAI-09: no empty naipe rows; they come from "Adicionar naipe".
    testWidgets('shows the fields, no naipe rows, Playback and the add button',
        (tester) async {
      await _open(tester);

      expect(find.text('‹ Biblioteca'), findsOneWidget);
      expect(find.text('Nova música'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Nome'), findsOneWidget);
      expect(
          find.widgetWithText(TextField, 'Autor (opcional)'), findsOneWidget);
      expect(find.text('Naipes'), findsOneWidget);
      for (final name in ['Soprano', 'Contralto', 'Tenor', 'Baixo']) {
        expect(find.text(name), findsNothing);
      }
      expect(find.text('Playback (opcional)'), findsOneWidget);
      expect(find.text('Adicionar naipe'), findsOneWidget);
      expect(find.text('Sem faixa'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
    });

    testWidgets('a chosen file shows its name and size in MB', (tester) async {
      final env = await _open(tester);
      env.picker.next('soprano.mp3');

      await _addStandard(tester, 'Soprano');

      expect(_inRow('soprano', find.text('soprano.mp3 · 12,4 MB')),
          findsOneWidget);
      expect(_inRow('soprano', find.text('Trocar')), findsOneWidget);
      expect(_inRow('soprano', find.text('Remover')), findsOneWidget);
    });

    testWidgets('while checking, the row says "Conferindo arquivo…"',
        (tester) async {
      final env = await _open(tester);
      env.picker.next('soprano.mp3');
      env.inspector.hold = Completer<void>();

      await _tapText(tester, 'Adicionar naipe');
      await tester.tap(find.text('Soprano'));
      await tester.pump();
      await tester.pump();

      expect(
          _inRow('soprano', find.text('Conferindo arquivo…')), findsOneWidget);
      env.inspector.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Conferindo arquivo…'), findsNothing);
    });

    testWidgets('a refused file shows why in its row', (tester) async {
      final env = await _open(tester);
      env.picker.next('texto.mp3');
      env.inspector.rejections['texto.mp3'] = 'track_file_unsupported';

      await _addStandard(tester, 'Tenor');

      expect(
        _inRow(
          'tenor',
          find.text('Este arquivo não é um áudio aceito (MP3, M4A ou WAV).'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a picker failure shows a banner', (tester) async {
      final env = await _open(tester);
      env.picker.results
          .add(Result.failure(StorageFailure(code: 'picker_failed')));

      await _addStandard(tester, 'Soprano');

      expect(find.text('Não foi possível abrir os arquivos.'), findsOneWidget);
      expect(find.byKey(const ValueKey('slot-soprano')), findsNothing);
    });

    // NAI-10: the row comes in the standard order.
    testWidgets('an added naipe takes its place in the standard order',
        (tester) async {
      final env = await _open(tester);
      env.picker
        ..next('baixo.mp3')
        ..next('soprano.mp3')
        ..next('baritono.mp3');

      await _addStandard(tester, 'Baixo');
      await _addStandard(tester, 'Soprano');
      await _addStandard(tester, 'Barítono');

      final ys = [
        for (final key in ['soprano', 'baritone', 'bass'])
          tester.getTopLeft(find.byKey(ValueKey('slot-$key'))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(ys.toSet(), hasLength(3));
    });

    // NAI-11: no file, no row.
    testWidgets('cancelling the picker leaves no row', (tester) async {
      final env = await _open(tester);
      env.picker.results.add(const Result.success(null));

      await _addStandard(tester, 'Barítono');

      expect(find.byKey(const ValueKey('slot-baritone')), findsNothing);
    });

    testWidgets('a refused file\'s row can be taken out', (tester) async {
      final env = await _open(tester);
      env.picker.next('texto.mp3');
      env.inspector.rejections['texto.mp3'] = 'track_file_unsupported';
      await _addStandard(tester, 'Tenor');

      await _tap(tester, _inRow('tenor', find.text('Tirar naipe')));

      expect(find.byKey(const ValueKey('slot-tenor')), findsNothing);
    });

    testWidgets('a name over 80 characters shows the limit and blocks saving',
        (tester) async {
      await _open(tester);

      await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'a' * 81);
      await tester.pumpAndSettle();

      expect(find.text('Use até 80 caracteres.'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
    });

    testWidgets('saving shows progress, then opens the new song',
        (tester) async {
      final env = await _open(tester);
      env.saver.hold = Completer<void>();
      await tester.enterText(
          find.widgetWithText(TextField, 'Nome'), 'Ave Verum Corpus');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Salvar música'));
      await tester.tap(find.text('Salvar música'));
      await tester.pump();
      expect(_saveButton(tester).loading, isTrue);

      env.saver.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('route:song-detail:new-0'), findsOneWidget);
      expect(env.saver.requests, hasLength(1));
    });

    testWidgets('a failed save shows the message and stays', (tester) async {
      final env = await _open(tester);
      env.saver.fail = true;
      await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Ave');
      await tester.pumpAndSettle();

      await _tapText(tester, 'Salvar música');

      expect(find.text('Não foi possível salvar a música. Tente de novo.'),
          findsOneWidget);
      expect(find.text('Nova música'), findsOneWidget);
    });
  });

  group('Adicionar naipe', () {
    // NAI-09: the free standard naipes first, in order, then the extras.
    testWidgets('lists the free standard naipes in order, then the extras',
        (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      await _tapText(tester, 'Adicionar naipe');

      expect(find.text('Naipes padrão'), findsOneWidget);
      final names = ['Mezzo-soprano', 'Contralto', 'Barítono', 'Baixo'];
      final ys = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(
        tester.getTopLeft(find.text('Baixo')).dy,
        lessThan(tester.getTopLeft(find.text('Novo naipe')).dy),
      );
      Finder inSheet(String text) => find.descendant(
          of: find.byType(BottomSheet), matching: find.text(text));
      expect(inSheet('Mezzo-soprano'), findsOneWidget);
      expect(inSheet('Soprano'), findsNothing, reason: 'the song has it');
      expect(inSheet('Tenor'), findsNothing, reason: 'the song has it');
    });

    testWidgets('lists device naipes and adds the chosen one', (tester) async {
      await _open(tester, device: const [mezzo]);

      await _tapText(tester, 'Adicionar naipe');
      expect(find.text('Naipes já criados'), findsOneWidget);
      await _tapText(tester, 'Mezzo');

      expect(_inRow('custom-n-mezzo', find.text('Mezzo')), findsOneWidget);
      expect(_inRow('custom-n-mezzo', find.text('M')), findsOneWidget);
    });

    testWidgets('creates a new naipe with its initial badge', (tester) async {
      await _open(tester);

      await _tapText(tester, 'Adicionar naipe');
      await tester.enterText(
          find.widgetWithText(TextField, 'Novo naipe'), 'Solista');
      await _tapText(tester, 'Criar naipe');

      expect(_inRow('custom-new-0', find.text('Solista')), findsOneWidget);
      expect(_inRow('custom-new-0', find.text('S')), findsOneWidget);
    });

    testWidgets('an invalid name shows the reason and keeps the sheet open',
        (tester) async {
      await _open(tester);

      await _tapText(tester, 'Adicionar naipe');
      await tester.enterText(
          find.widgetWithText(TextField, 'Novo naipe'), 'tenor');
      await _tapText(tester, 'Criar naipe');

      expect(find.text('Esse nome é de um naipe padrão.'), findsOneWidget);
      expect(find.text('Criar naipe'), findsOneWidget);
    });

    // NAI-12: the limit is for extras; the standard naipes stay addable.
    testWidgets('after 4 extras the sheet offers only the standard naipes',
        (tester) async {
      // An unused device naipe, so the sheet must hide "Naipes já criados"
      // too, not only the new-naipe field.
      final env = await _open(tester,
          device: const [CustomNaipe(id: 'n-coro', name: 'Coro')]);
      for (final name in ['Solista', 'Mezzo', 'Baixo II', 'Descante']) {
        await _tapText(tester, 'Adicionar naipe');
        await tester.enterText(
            find.widgetWithText(TextField, 'Novo naipe'), name);
        await _tapText(tester, 'Criar naipe');
      }

      expect(find.text('Até 4 naipes extras por música.'), findsOneWidget);
      final button = tester.widget<SecondaryButton>(
        find.widgetWithText(SecondaryButton, 'Adicionar naipe'),
      );
      expect(button.onPressed, isNotNull);

      await _tapText(tester, 'Adicionar naipe');
      expect(find.widgetWithText(TextField, 'Novo naipe'), findsNothing);
      expect(find.text('Naipes já criados'), findsNothing);
      expect(find.text('Coro'), findsNothing);
      expect(find.text('Até 4 naipes extras por música.'), findsNWidgets(2));
      env.picker.next('soprano.mp3');
      await _tapText(tester, 'Soprano');
      expect(_inRow('soprano', find.text('soprano.mp3 · 12,4 MB')),
          findsOneWidget);
    });

    testWidgets('removing an extra row asks nothing for an empty row',
        (tester) async {
      await _open(tester, device: const [mezzo]);
      await _tapText(tester, 'Adicionar naipe');
      await _tapText(tester, 'Mezzo');

      await _tap(tester, _inRow('custom-n-mezzo', find.text('Tirar naipe')));

      expect(find.byKey(const ValueKey('slot-custom-n-mezzo')), findsNothing);
    });
  });

  group('Faixas de uma música existente', () {
    testWidgets('shows the song and its saved tracks', (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      expect(find.text('‹ Ave Verum Corpus'), findsOneWidget);
      expect(find.text('Faixas'), findsOneWidget);
      expect(
          _inRow('soprano', find.text('soprano.mp3 · 2,0 MB')), findsOneWidget);
      expect(_inRow('tenor', find.text('Faixa salva')), findsOneWidget);
      expect(_inRow('custom-n-solista', find.text('Solista')), findsOneWidget);
    });

    testWidgets('Remover asks first; cancel keeps, confirm removes',
        (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      await _tap(tester, _inRow('tenor', find.text('Remover')));
      expect(find.text('Remover a faixa de Tenor?'), findsOneWidget);
      await _tapText(tester, 'Cancelar');
      expect(_inRow('tenor', find.text('Faixa salva')), findsOneWidget);

      await _tap(tester, _inRow('tenor', find.text('Remover')));
      await _tapText(tester, 'Remover faixa');
      // NAI-11: the row goes away with the track.
      expect(find.byKey(const ValueKey('slot-tenor')), findsNothing);
    });

    testWidgets('Trocar asks first, then opens the picker', (tester) async {
      final env =
          await _open(tester, location: '/song-editor/ave', song: _ave());
      env.picker.next('tenor-novo.mp3');

      await _tap(tester, _inRow('tenor', find.text('Trocar')));
      expect(find.text('Trocar a faixa de Tenor?'), findsOneWidget);
      await _tapText(tester, 'Cancelar');
      expect(env.picker.calls, 0);

      await _tap(tester, _inRow('tenor', find.text('Trocar')));
      await _tapText(tester, 'Trocar faixa');
      expect(env.picker.calls, 1);
      expect(_inRow('tenor', find.text('tenor-novo.mp3 · 12,4 MB')),
          findsOneWidget);
    });

    testWidgets('leaving with changes asks; cancel stays, confirm leaves',
        (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());
      await tester.enterText(
          find.widgetWithText(TextField, 'Autor (opcional)'), 'W. A. Mozart');
      await tester.pumpAndSettle();

      await _tapText(tester, '‹ Ave Verum Corpus');
      expect(find.text('Descartar alterações?'), findsOneWidget);
      await _tapText(tester, 'Continuar editando');
      expect(find.text('Faixas'), findsOneWidget);

      await _tapText(tester, '‹ Ave Verum Corpus');
      await _tapText(tester, 'Descartar alterações');
      expect(find.text('route:song-detail:ave'), findsOneWidget);
    });

    testWidgets('leaving without changes does not ask', (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      await _tapText(tester, '‹ Ave Verum Corpus');

      expect(find.text('route:song-detail:ave'), findsOneWidget);
    });

    testWidgets('?naipe=bass opens the picker once for that naipe',
        (tester) async {
      final env = await _open(
        tester,
        location: '/song-editor/ave?naipe=bass',
        song: _ave(),
        before: (env) => env.picker.next('baixo.mp3'),
      );

      expect(env.picker.calls, 1);
      expect(_inRow('bass', find.text('baixo.mp3 · 12,4 MB')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(env.picker.calls, 1);
    });

    testWidgets('a missing song shows "Música não encontrada"', (tester) async {
      await _open(tester, location: '/song-editor/sumiu');

      expect(find.text('Música não encontrada'), findsOneWidget);
      await _tapText(tester, 'Voltar à Biblioteca');
      expect(find.text('route:library'), findsOneWidget);
    });

    testWidgets('a read error offers "Tentar de novo"', (tester) async {
      final env = await _open(tester,
          location: '/song-editor/ave', song: _ave(), failRead: true);

      expect(find.text('Não foi possível carregar a música'), findsOneWidget);
      env.songs.failRead = false;
      await _tapText(tester, 'Tentar de novo');
      expect(find.text('Faixas'), findsOneWidget);
    });

    testWidgets('a received song is read-only and says why', (tester) async {
      await _open(tester,
          location: '/song-editor/ave',
          song: _ave(origin: SongOrigin.received));

      expect(
        find.text('Músicas recebidas de uma sala não podem ter as faixas '
            'trocadas.'),
        findsOneWidget,
      );
      expect(find.text('Escolher arquivo'), findsNothing);
      expect(find.text('Trocar'), findsNothing);
      expect(find.text('Salvar música'), findsNothing);
    });
  });

  group('acessibilidade e temas', () {
    testWidgets('row actions name their naipe for screen readers',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final env = await _open(tester);
      env.picker.next('texto.mp3');
      env.inspector.rejections['texto.mp3'] = 'track_file_unsupported';
      await _addStandard(tester, 'Soprano');

      expect(
          find.bySemanticsLabel('Escolher arquivo de Soprano'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Tirar Soprano desta música'), findsOneWidget);
      expect(find.bySemanticsLabel('Escolher arquivo de Playback'),
          findsOneWidget);
      semantics.dispose();
    });

    testWidgets('renders under the dark theme', (tester) async {
      await _open(tester,
          location: '/song-editor/ave', song: _ave(), theme: AppTheme.dark);

      expect(tester.takeException(), isNull);
      expect(find.text('Faixas'), findsOneWidget);
    });

    testWidgets('360 dp at 130 %: no overflow, touch targets ≥ 44 dp',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _open(tester,
          location: '/song-editor/ave', song: _ave(), tall: false);

      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.widgetWithText(PrimaryButton, 'Salvar música'))
            .height,
        greaterThanOrEqualTo(44),
      );
      final action = find.byKey(const ValueKey('action-tenor-Trocar'));
      await tester.scrollUntilVisible(
        action,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(action).width, greaterThanOrEqualTo(44));
    });
  });
  // DIV-01..04, 07..09, 25: dividing in the editor.
  group('Dividir em 1 e 2', () {
    Song divided({bool secondHasFile = false}) => Song(
          id: 'div',
          name: 'Ave Maria',
          author: 'Arcadelt',
          tracks: [
            const SongTrack(
              id: 's1',
              filePath: '/lib/s1.mp3',
              naipe: Naipe.soprano,
              division: 1,
              fileName: 'soprano1.mp3',
            ),
            if (secondHasFile)
              const SongTrack(
                id: 's2',
                filePath: '/lib/s2.mp3',
                naipe: Naipe.soprano,
                division: 2,
                fileName: 'soprano2.mp3',
              ),
            const SongTrack(
                id: 'ten', filePath: '/lib/t.mp3', naipe: Naipe.tenor),
          ],
        );

    testWidgets('a divided naipe shows "Soprano 1" and "Soprano 2" with S1, S2',
        (tester) async {
      await _open(tester, location: '/song-editor/div', song: divided());

      expect(_inRow('soprano-1', find.text('Soprano 1')), findsOneWidget);
      expect(_inRow('soprano-1', find.text('S1')), findsOneWidget);
      expect(_inRow('soprano-2', find.text('Soprano 2')), findsOneWidget);
      expect(_inRow('soprano-2', find.text('S2')), findsOneWidget);
      expect(_inRow('soprano-2', find.text('Sem faixa')), findsOneWidget);
      final ys = [
        for (final k in ['soprano-1', 'soprano-2', 'tenor'])
          tester.getTopLeft(find.byKey(ValueKey('slot-$k'))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('"Dividir em 1 e 2" turns Soprano into Soprano 1 and 2',
        (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      expect(_inRow('soprano', find.text('Dividir em 1 e 2')), findsOneWidget);
      tester.takeAnnouncements();
      await _tap(tester, _inRow('soprano', find.text('Dividir em 1 e 2')));

      // The row is rebuilt under a new key: the screen reader hears why.
      expect(tester.takeAnnouncements().map((a) => a.message),
          ['Soprano dividido em 1 e 2.']);

      expect(find.byKey(const ValueKey('slot-soprano')), findsNothing);
      expect(_inRow('soprano-1', find.textContaining('soprano.mp3')),
          findsOneWidget);
      expect(_inRow('soprano-2', find.text('Sem faixa')), findsOneWidget);
    });

    testWidgets('an extra naipe row has no "Dividir em 1 e 2"', (tester) async {
      await _open(tester, location: '/song-editor/ave', song: _ave());

      expect(_inRow('custom-n-solista', find.text('Dividir em 1 e 2')),
          findsNothing);
    });

    testWidgets('"Juntar divisões" shows on Soprano 1 while Soprano 2 is empty',
        (tester) async {
      await _open(tester, location: '/song-editor/div', song: divided());

      expect(_inRow('soprano-1', find.text('Juntar divisões')), findsOneWidget);
      expect(_inRow('soprano-2', find.text('Juntar divisões')), findsNothing);
      tester.takeAnnouncements();
      await _tap(tester, _inRow('soprano-1', find.text('Juntar divisões')));

      expect(tester.takeAnnouncements().map((a) => a.message),
          ['Soprano sem divisões.']);

      expect(_inRow('soprano', find.text('Soprano')), findsOneWidget);
      expect(_inRow('soprano', find.textContaining('soprano1.mp3')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('slot-soprano-2')), findsNothing);
    });

    testWidgets('no "Juntar divisões" while Soprano 2 has a file',
        (tester) async {
      await _open(tester,
          location: '/song-editor/div', song: divided(secondHasFile: true));

      expect(find.text('Juntar divisões'), findsNothing);
    });

    testWidgets('the divided rows fit every size and font scale',
        (tester) async {
      final env = _Env()..songs.song = divided();
      await expectLayoutMatrix(
        tester,
        (_) => ProviderScope(
          overrides: [
            songRepositoryProvider.overrideWithValue(env.songs),
            customNaipeRepositoryProvider.overrideWithValue(env.naipes),
            trackFilePickerProvider.overrideWithValue(env.picker),
            trackFileInspectorProvider.overrideWithValue(env.inspector),
            songTracksSaverProvider.overrideWithValue(env.saver),
          ],
          child: const SongEditorScreen(songId: 'div'),
        ),
        settle: true,
        // The list builds only the rows near the screen: check the division
        // texts that are built, and that the rows are there at 100 %. The
        // file name line is left out: a long name breaks at 200 % in every
        // naipe row, divided or not (reported apart).
        verify: (c) {
          if (c.scale == 1.0) {
            expect(find.text('Soprano 1'), findsOneWidget);
          }
          for (final text in [
            'Soprano 1',
            'Soprano 2',
            'S1',
            'S2',
            'Juntar divisões'
          ]) {
            for (final element in find.text(text).evaluate().toList()) {
              expectTextNotCut(
                  tester, find.byElementPredicate((e) => e == element));
            }
          }
        },
      );
    });
  });
}
