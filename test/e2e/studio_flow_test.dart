// End-to-end flow for the Studio: cut one source into the song's tracks
// (STU-01, 10, 11, 12, 15, 29, 31, 35, 36, 37, 39, 41, 42, 45).
//
// Real pieces: `CantaeApp` (router, every screen and notifier), the drift
// database in memory, the draft repository, the source importer, the
// extractor, the file inspector (Isolate.run + SHA-256), the tracks saver,
// the file importer and the releaser on temporary folders. Replaced: the
// system chooser, FFmpeg (a fake that writes a real M4A per cut) and the
// audio engine of the Alinhamento.
//
// What can go wrong: the Detalhe does not open this song's Studio; a new
// segment does not start at the playhead; a drag or a typed time does not
// reach the segment or its field; two segments for one naipe still
// extract; the Soprano is replaced without asking; one failed cut takes
// the others down, or the failed one leaves the draft; the song gets a
// track whose file is not its hash, a delay that is not 0, or the library
// keeps the old Soprano or a partial file; the result does not list what
// was created and what failed; "Guardar para recortar depois" loses the
// draft; "Alinhar entradas" shows the old tracks; a cancelled run changes
// the song or leaves files.
//
// Artifact: every check prints a `[studio-e2e] ...` line.
import 'dart:io';

import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/studio/studio_draft.dart';
import 'package:cantae/domain/studio/time_code.dart';
import 'package:cantae/presentation/providers/studio_notifier.dart';
import 'package:cantae/presentation/providers/studio_providers.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/studio/studio_result_view.dart';
import 'package:cantae/presentation/screens/studio/studio_screen.dart';
import 'package:cantae/presentation/widgets/buttons.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:cantae/presentation/widgets/track_align_row.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../data/studio/fake_audio_toolkit.dart';
import '../fixtures/package_phones.dart';
import '../fixtures/studio_phone.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[studio-e2e] $line');
}

const _songId = 'song-ave-verum';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Marina cuts a 20-minute source into Baixo, Soprano, Contralto and '
      'Tenor, replaces the Soprano, keeps the failed Tenor in the draft, '
      'aligns the new tracks and cancels a second run', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final root = Directory.systemTemp.createTempSync('cantae_e2e_studio');
    addTearDown(() => root.deleteSync(recursive: true));

    // "Ave Verum" with a Soprano already; the source picked from Downloads.
    final phone = StudioPhone('marina', root);
    final ave = aveVerum(phone.library, tracks: 1);
    final oldSoprano = p.basename(ave.song.tracks.single.filePath);
    final source = File(p.join(root.path, 'ensaio-geral.mp3'))
      ..writeAsBytesSync(fakeMp3(9, length: 20000));
    await phone.launch(tester);
    await phone.seed(tester, ave.song, ave.bytes);
    await settlePackageE2e(tester, () => find.text('Ave Verum'));

    StudioEditing editing() =>
        phone.container.read(studioProvider(_songId)) as StudioEditing;
    StudioSegment segment(String id) =>
        editing().segments.firstWhere((s) => s.id == id);
    Finder field(String id, SegmentEdge edge) => find.descendant(
        of: find.byKey(ValueKey('$id-${edge.name}')),
        matching: find.byType(TextField));
    PrimaryButton extractButton() => tester.widget<PrimaryButton>(
        find.widgetWithText(PrimaryButton, 'Extrair faixas'));

    Future<String> add() async {
      final before = editing().segments.length;
      await tapPackageE2e(tester, find.text('Adicionar trecho'));
      await tester.pump();
      expect(editing().segments, hasLength(before + 1));
      return editing().segments.last.id;
    }

    Future<void> target(String id, String label) async {
      await tapPackageE2e(
          tester,
          find
              .descendant(
                  of: find.byKey(ValueKey(id)), matching: find.byType(InkWell))
              .first);
      await tester.pumpAndSettle();
      await tapPackageE2e(tester, find.widgetWithText(ChoiceTile, label));
      await tester.pumpAndSettle();
    }

    Future<void> type(String id, SegmentEdge edge, String text) async {
      await tester.ensureVisible(field(id, edge));
      await tester.enterText(field(id, edge), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    // STU-01: "Cortar áudio no Studio" on the Detalhe opens this song's
    // Studio.
    await tapPackageE2e(tester, find.text('Ave Verum'));
    await settlePackageE2e(tester, () => find.text('Cortar áudio no Studio'));
    await tapPackageE2e(tester, find.text('Cortar áudio no Studio'));
    await settlePackageE2e(tester, () => find.text('Importar áudio'));
    expect(find.byType(StudioScreen), findsOneWidget);
    expect(
        tester.widget<StudioScreen>(find.byType(StudioScreen)).songId, _songId);
    _step('Detalhe "Cortar áudio no Studio" → Studio of $_songId (empty)');

    phone.picker.queue.add(source);
    await tapPackageE2e(tester, find.text('Importar áudio'));
    await settlePackageE2e(tester, () => find.text('Duração 20:00.0'));
    expect(find.text('ensaio-geral.mp3'), findsOneWidget);
    _step('imported ensaio-geral.mp3: Duração 20:00.0');

    // STU-10: a new segment starts at the playhead (0) and lasts 10 s.
    final baixo = await add();
    expect(segment(baixo).startMs, 0);
    expect(segment(baixo).endMs, 10000);
    expect(segment(baixo).target, isNull);
    _step('Adicionar trecho → ${segment(baixo).startMs}–'
        '${segment(baixo).endMs} ms, no target');
    await target(baixo, 'Baixo');

    // STU-11: dragging the end handle to the end moves the limit and the
    // field shows it.
    expect(
        find.descendant(
            of: field(baixo, SegmentEdge.end), matching: find.text('00:10.0')),
        findsOneWidget);
    final handle = find.byKey(ValueKey('handle-$baixo-end'));
    await tester.ensureVisible(handle);
    await tester.drag(handle, const Offset(3000, 0));
    await tester.pump();
    expect(segment(baixo).endMs, 1200000);
    expect(
        find.descendant(
            of: field(baixo, SegmentEdge.end), matching: find.text('20:00.0')),
        findsOneWidget);
    _step('dragged Baixo end → ${segment(baixo).endMs} ms, field 20:00.0');

    // STU-12: a typed time moves the limit.
    await type(baixo, SegmentEdge.start, '15:00.0');
    expect(segment(baixo).startMs, 900000);
    _step('typed Baixo start 15:00.0 → ${segment(baixo).startMs} ms');

    final soprano = await add();
    await target(soprano, 'Soprano');
    await type(soprano, SegmentEdge.end, '05:00.0');

    // STU-15: a second Soprano blocks the extraction, on both segments.
    final contralto = await add();
    await target(contralto, 'Soprano');
    const duplicate = 'Dois trechos para Soprano. Mude o destino de um deles.';
    expect(
        find.descendant(
            of: find.byKey(ValueKey(soprano)), matching: find.text(duplicate)),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(ValueKey(contralto)),
            matching: find.text(duplicate)),
        findsOneWidget);
    expect(extractButton().onPressed, isNull);
    _step('two segments for Soprano → "$duplicate" on both, '
        '"Extrair faixas" disabled');

    await target(contralto, 'Contralto');
    await type(contralto, SegmentEdge.end, '10:00.0');
    await type(contralto, SegmentEdge.start, '05:00.0');
    expect(find.text(duplicate), findsNothing);

    final tenor = await add();
    await target(tenor, 'Tenor');
    await type(tenor, SegmentEdge.end, '15:00.0');
    await type(tenor, SegmentEdge.start, '10:00.0');
    expect(extractButton().onPressed, isNotNull);
    final cuts = {
      for (final s in editing().segments)
        s.target!.naipe!: (s.id, s.startMs, s.endMs),
    };
    expect(cuts, {
      Naipe.bass: (baixo, 900000, 1200000),
      Naipe.soprano: (soprano, 0, 300000),
      Naipe.contralto: (contralto, 300000, 600000),
      Naipe.tenor: (tenor, 600000, 900000),
    });
    for (final MapEntry(key: n, value: c) in cuts.entries) {
      _step('segment ${n.name}: ${TimeCode.format(c.$2)}–'
          '${TimeCode.format(c.$3)} (${c.$2}–${c.$3} ms)');
    }

    // STU-29: the Soprano already has a track, so the Studio asks first.
    phone.toolkit.failIds.add(tenor);
    await tapPackageE2e(tester, find.text('Extrair faixas'));
    await settlePackageE2e(tester, () => find.text('Substituir faixas?'));
    expect(
        find.text('Estes naipes já têm faixa: Soprano. As faixas novas '
            'entram no lugar delas.'),
        findsOneWidget);
    _step('"Substituir faixas?" lists Soprano; tapping "Substituir faixas"');
    await tapPackageE2e(tester, find.text('Substituir faixas'));
    await settlePackageE2e(tester, () => find.text('Faixas criadas'));

    // STU-41: the created tracks and the failed segment, with durations.
    final result = find.byType(StudioResultView);
    Finder inResult(String text) =>
        find.descendant(of: result, matching: find.text(text));
    for (final name in ['Baixo', 'Soprano', 'Contralto', 'Tenor']) {
      expect(inResult(name), findsOneWidget, reason: name);
    }
    expect(inResult('Trechos que falharam'), findsOneWidget);
    expect(inResult('05:00.0'), findsNWidgets(4));
    final view = tester.widget<StudioResultView>(result);
    expect(view.created.map((s) => s.id).toSet(), {baixo, soprano, contralto});
    expect(view.failed.map((s) => s.id).toList(), [tenor]);
    // STU-42: "Alinhar entradas" is the only primary action.
    expect(find.byType(PrimaryButton), findsOneWidget);
    expect(
        find.widgetWithText(PrimaryButton, 'Alinhar entradas'), findsOneWidget);
    _step('result: created Baixo, Soprano, Contralto; failed Tenor; one '
        'primary "Alinhar entradas"');

    // STU-35: one save with the three valid tracks, the Soprano in place,
    // each file named by its hash, delay 0.
    final saved = await phone.song(tester, _songId);
    final byNaipe = {for (final t in saved.tracks) t.naipe: t};
    expect(saved.tracks, hasLength(3));
    expect(byNaipe.keys.toSet(), {Naipe.soprano, Naipe.contralto, Naipe.bass});
    for (final (naipe, id) in [
      (Naipe.bass, baixo),
      (Naipe.soprano, soprano),
      (Naipe.contralto, contralto),
    ]) {
      final track = byNaipe[naipe]!;
      final hash = sha256Hex(fakeM4a(id));
      expect(track.filePath, p.join(phone.library.path, '$hash.m4a'));
      expect(track.startDelayMs, 0);
      expect(sha256Hex(File(track.filePath).readAsBytesSync()), hash);
      _step('track ${naipe.name}: ${track.fileName} sha256 $hash, '
          'delay ${track.startDelayMs} ms');
    }
    for (final c in phone.toolkit.extracted) {
      _step('cut ${c.startMs}–${c.endMs} ms of ${p.basename(c.source)}');
    }
    expect(phone.toolkit.extracted.map((c) => (c.startMs, c.endMs)).toList(), [
      (900000, 1200000),
      (0, 300000),
      (300000, 600000),
      (600000, 900000),
    ]);

    // STU-39: the library holds only the song's files; nothing partial,
    // and the old Soprano is gone. The run folder is gone too.
    final libraryAfter = phone.libraryFiles();
    expect(libraryAfter,
        (saved.tracks.map((t) => p.basename(t.filePath)).toList()..sort()));
    expect(libraryAfter, isNot(contains(oldSoprano)));
    await _until(tester, () => _runFolders(phone).isEmpty);
    _step('library/tracks after: ${libraryAfter.join(', ')} '
        '(old $oldSoprano released); temp/studio empty');

    // STU-37: the failed Tenor stays in the draft; the others are marked.
    final drafts = phone.container.read(studioDraftRepositoryProvider);
    Future<List<StudioSegment>> draftSegments() async =>
        (await tester.runAsync(() => drafts.load(_songId)))!
            .when(success: (d) => d!.segments, failure: (f) => fail(f.code));
    final status = {for (final s in await draftSegments()) s.id: s.status};
    expect(status, {
      baixo: SegmentStatus.extracted,
      soprano: SegmentStatus.extracted,
      contralto: SegmentStatus.extracted,
      tenor: SegmentStatus.failed,
    });
    _step('draft statuses: ${status.values.map((s) => s.name).join(', ')}');

    // STU-45: "Guardar para recortar depois" keeps the source and the
    // segments as the song's draft.
    await tapPackageE2e(tester, find.text('Guardar para recortar depois'));
    await tester.pump();
    expect(find.text('Guardar para recortar depois'), findsNothing);
    final kept = (await tester.runAsync(() => drafts.exists(_songId)))!
        .when(success: (e) => e, failure: (f) => fail(f.code));
    expect(kept, isTrue);
    expect(File(p.join(phone.studio.path, _songId, 'source.mp3')).existsSync(),
        isTrue);
    _step('"Guardar para recortar depois" → draft kept; studio files: '
        '${StudioPhone.files(phone.studio).join(', ')}');

    // STU-42: "Alinhar entradas" opens the Alinhamento with the new tracks.
    await tapPackageE2e(tester, find.text('Alinhar entradas'));
    await settlePackageE2e(tester, () => find.text('Salvar atrasos'));
    expect(find.byType(TrackAlignRow), findsNWidgets(3));
    for (final name in ['Soprano', 'Contralto', 'Baixo']) {
      expect(
          find.descendant(
              of: find.byType(TrackAlignRow), matching: find.text(name)),
          findsOneWidget,
          reason: name);
    }
    expect(phone.engine.loadedSong?.tracks.map((t) => t.filePath).toSet(),
        saved.tracks.map((t) => t.filePath).toSet());
    _step('Alinhar entradas → Alinhamento rows Soprano, Contralto, Baixo; '
        'engine loaded the new files');

    // Second run: the Studio reopens with the failed Tenor (STU-45) and a
    // cancel mid-cut changes nothing (STU-31, STU-36).
    phone.container
        .read(routerProvider)
        .goNamed('studio', pathParameters: {'id': _songId});
    await settlePackageE2e(tester, () => find.text('Extrair faixas'));
    expect(find.byKey(ValueKey(tenor)), findsOneWidget);
    expect(editing().segments, hasLength(4));
    _step('Studio reopened with ${editing().segments.length} segments, '
        'Tenor among them');

    final tracksBefore = saved.tracks.map((t) => t.filePath).toList()..sort();
    final libraryBefore = phone.libraryFiles();
    phone.toolkit
      ..failIds.clear()
      ..holdId = tenor;
    await tapPackageE2e(tester, find.text('Extrair faixas'));
    await settlePackageE2e(tester, () => find.text('Tenor: 50 %'));
    expect(
        find.ancestor(
            of: find.text('Tenor: 50 %'),
            matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.liveRegion == true)),
        findsOneWidget);
    expect(find.text('Cancelar extração'), findsOneWidget);
    final runFiles =
        StudioPhone.files(Directory(p.join(phone.temp.path, 'studio')));
    expect(runFiles, hasLength(1));
    _step('extracting: "Tenor: 50 %", partial ${runFiles.single}');

    await tapPackageE2e(tester, find.text('Cancelar extração'));
    await settlePackageE2e(tester, () => find.text('Extrair faixas'));
    final afterCancel = await phone.song(tester, _songId);
    expect(afterCancel.tracks.map((t) => t.filePath).toList()..sort(),
        tracksBefore);
    expect(phone.libraryFiles(), libraryBefore);
    await _until(tester, () => _runFolders(phone).isEmpty);
    final segmentsAfter = await draftSegments();
    expect(
        segmentsAfter.map((s) => (s.id, s.startMs, s.endMs, s.status)).toSet(),
        {
          (baixo, 900000, 1200000, SegmentStatus.extracted),
          (soprano, 0, 300000, SegmentStatus.extracted),
          (contralto, 300000, 600000, SegmentStatus.extracted),
          (tenor, 600000, 900000, SegmentStatus.failed),
        });
    expect(editing().segments, hasLength(4));
    _step('cancelled → song tracks unchanged (${afterCancel.tracks.length}), '
        'library/tracks before ${libraryBefore.join(', ')} after '
        '${phone.libraryFiles().join(', ')}; temp/studio empty; '
        '${segmentsAfter.length} segments intact');

    await toastGone(tester);
    await phone.close(tester);
    semantics.dispose();
  });
}

/// The files of extraction runs left in temp; one being deleted reads as
/// still there.
List<String> _runFolders(StudioPhone phone) {
  try {
    return StudioPhone.files(Directory(p.join(phone.temp.path, 'studio')));
  } on FileSystemException {
    return const ['(being deleted)'];
  }
}

/// Lets real file IO finish, pumping frames until [test] holds.
Future<void> _until(WidgetTester tester, bool Function() test) async {
  for (var i = 0; i < 300 && !test(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(test(), isTrue);
}
