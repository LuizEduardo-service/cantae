// End-to-end flow for the Studio draft: it survives a restart and stays on
// the phone (STU-08, 48, 51, 53, 56, 57, 60).
//
// Real pieces: `CantaeApp` (router, every screen and notifier), the drift
// database in memory (kept across the restart), the draft repository, the
// source importer, `bootstrapStudio()`, the exporter with the ZIP archive
// and the real eraser on temporary folders. Replaced: the system chooser,
// FFmpeg (a fake that counts its calls), the share sheet, the profile
// photo and the space reader.
//
// What can go wrong: the segments or the waveform are lost when the app
// closes, or the waveform is computed again; the Detalhe shows no banner;
// a killed extraction leaves its files in temp; the `.cantae` pack carries
// the source, the waveform or a draft; a missing source crashes the
// Studio or offers no way out; "Apagar tudo" leaves `library/studio/` or
// the draft rows.
//
// Artifact: every check prints a `[studio-draft-e2e] ...` line.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/infrastructure/files/local_data_eraser_impl.dart';
import 'package:cantae/infrastructure/studio/studio_bootstrap.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/studio_notifier.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/privacy/your_data_screen.dart';
import 'package:cantae/presentation/screens/profile/profile_screen.dart';
import 'package:cantae/presentation/screens/studio/studio_screen.dart';
import 'package:cantae/presentation/widgets/choice_tile.dart';
import 'package:cantae/presentation/widgets/waveform_view.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../fixtures/package_phones.dart';
import '../fixtures/profile_fakes.dart';
import '../fixtures/studio_phone.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[studio-draft-e2e] $line');
}

const _songId = 'song-ave-verum';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Marina leaves 3 segments, closes the app, finds them again, exports '
      'the song without the draft, loses the source and erases everything',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final root = Directory.systemTemp.createTempSync('cantae_e2e_draft');
    addTearDown(() => root.deleteSync(recursive: true));

    final phone = StudioPhone('marina', root);
    final docs = Directory(p.join(root.path, 'marina'));
    final ave = aveVerum(phone.library, tracks: 1);
    final sourceBytes = fakeMp3(9, length: 20000);
    final source = File(p.join(root.path, 'ensaio-geral.mp3'))
      ..writeAsBytesSync(sourceBytes);
    final extra = [
      profilePhotoFilesProvider.overrideWithValue(FakeProfilePhotoFiles()),
      storageUsageReaderProvider.overrideWithValue(FakeStorageUsageReader()),
      localDataEraserProvider.overrideWith((ref) => DriftFileLocalDataEraser(
            phone.phone.db,
            documents: () async => docs,
            temporary: () async => phone.temp,
          )),
    ];
    await phone.launch(tester, extra);
    await phone.seed(tester, ave.song, ave.bytes);
    await settlePackageE2e(tester, () => find.text('Ave Verum'));

    StudioEditing editing() =>
        phone.container.read(studioProvider(_songId)) as StudioEditing;
    Finder field(String id, SegmentEdge edge) => find.descendant(
        of: find.byKey(ValueKey('$id-${edge.name}')),
        matching: find.byType(TextField));

    Future<void> openStudio(String action) async {
      await tapPackageE2e(tester, find.text(action));
      await settlePackageE2e(tester, () => find.byType(StudioScreen));
    }

    Future<void> leaveStudioKeepingDraft() async {
      await tapPackageE2e(tester, find.text('‹ Ave Verum'));
      await settlePackageE2e(tester, () => find.text('Guardar rascunho'));
      await tapPackageE2e(tester, find.text('Guardar rascunho'));
      await settlePackageE2e(
          tester, () => find.text('Você tem um corte em andamento.'));
    }

    // Three segments: Soprano, Contralto and Tenor, 5 minutes each.
    await tapPackageE2e(tester, find.text('Ave Verum'));
    await settlePackageE2e(tester, () => find.text('Cortar áudio no Studio'));
    await openStudio('Cortar áudio no Studio');
    await settlePackageE2e(tester, () => find.text('Importar áudio'));
    phone.picker.queue.add(source);
    await tapPackageE2e(tester, find.text('Importar áudio'));
    await settlePackageE2e(tester, () => find.text('Duração 20:00.0'));
    for (final (i, name) in ['Soprano', 'Contralto', 'Tenor'].indexed) {
      await tapPackageE2e(tester, find.text('Adicionar trecho'));
      await tester.pump();
      final id = editing().segments.last.id;
      await tapPackageE2e(
          tester,
          find
              .descendant(
                  of: find.byKey(ValueKey(id)), matching: find.byType(InkWell))
              .first);
      await tester.pumpAndSettle();
      await tapPackageE2e(tester, find.widgetWithText(ChoiceTile, name));
      await tester.pumpAndSettle();
      for (final (edge, min) in [
        (SegmentEdge.end, (i + 1) * 5),
        (SegmentEdge.start, i * 5),
      ]) {
        await tester.ensureVisible(field(id, edge));
        await tester.enterText(
            field(id, edge), '${min.toString().padLeft(2, '0')}:00.0');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
      }
    }
    final made = [
      for (final s in editing().segments)
        (s.target!.naipe!, s.startMs, s.endMs),
    ];
    expect(made, [
      (Naipe.soprano, 0, 300000),
      (Naipe.contralto, 300000, 600000),
      (Naipe.tenor, 600000, 900000),
    ]);
    await leaveStudioKeepingDraft();
    final probes = phone.toolkit.probed.length;
    final waveforms = phone.toolkit.waveformed.length;
    _step('before closing: segments $made; probes $probes, '
        'waveforms $waveforms');

    // An extraction the app was killed in the middle of left its files.
    final leftover = File(p.join(phone.temp.path, 'studio', 'run-1', 's.m4a'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await phone.quit(tester);
    _step('app closed; temp/studio had '
        '${StudioPhone.files(Directory(p.join(phone.temp.path, 'studio')))}');

    // STU-60: the next start empties temp/studio and keeps the draft.
    await tester
        .runAsync(() => bootstrapStudio(tempDir: () async => phone.temp));
    expect(leftover.existsSync(), isFalse);
    expect(Directory(p.join(phone.temp.path, 'studio')).existsSync(), isFalse);
    expect(StudioPhone.files(phone.studio),
        ['$_songId/source.mp3', '$_songId/waveform.bin']);
    _step('boot: temp/studio emptied (exists='
        '${Directory(p.join(phone.temp.path, 'studio')).existsSync()}); '
        'studio files ${StudioPhone.files(phone.studio)}');

    // STU-51: the banner on the Detalhe after the restart.
    await phone.launch(tester, extra);
    await settlePackageE2e(tester, () => find.text('Ave Verum'));
    await tapPackageE2e(tester, find.text('Ave Verum'));
    await settlePackageE2e(
        tester, () => find.text('Você tem um corte em andamento.'));
    expect(find.text('Retomar corte'), findsOneWidget);
    expect(find.text('Descartar'), findsOneWidget);
    _step('after restart the Detalhe shows "Você tem um corte em '
        'andamento." with "Retomar corte" and "Descartar"');

    // STU-48 / STU-08: the same segments and waveform, not computed again.
    await openStudio('Retomar corte');
    await settlePackageE2e(tester, () => find.text('Duração 20:00.0'));
    final reopened = [
      for (final s in editing().segments)
        (s.target!.naipe!, s.startMs, s.endMs),
    ];
    expect(reopened, made);
    for (final s in editing().segments) {
      expect(find.byKey(ValueKey(s.id)), findsOneWidget);
    }
    expect(tester.widget<WaveformView>(find.byType(WaveformView)).peaks,
        phone.toolkit.peaks);
    expect(phone.toolkit.waveformed, hasLength(waveforms));
    expect(phone.toolkit.probed, hasLength(probes));
    _step('Retomar corte: segments $reopened; waveform '
        '${editing().peaks} read from waveform.bin; waveform calls '
        '${phone.toolkit.waveformed.length} (was $waveforms), probes '
        '${phone.toolkit.probed.length} (was $probes)');

    // STU-56: the pack holds the manifest and the published track only.
    await leaveStudioKeepingDraft();
    await tapPackageE2e(tester, find.text('Exportar'));
    for (var i = 0; i < 300 && phone.phone.sharer.shared.isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    final pack = phone.phone.sharer.shared.single;
    final zip = ZipDecoder().decodeBytes(pack.readAsBytesSync());
    final entries = zip.files.map((f) => f.name).toList();
    expect(entries.toSet(), {
      'manifest.json',
      'tracks/${p.basename(ave.song.tracks.single.filePath)}',
    });
    expect(entries, hasLength(2));
    final sourceHash = sha256Hex(sourceBytes);
    for (final f in zip.files) {
      expect(sha256Hex(f.readBytes()!), isNot(sourceHash), reason: f.name);
    }
    final manifest = utf8.decode(zip.findFile('manifest.json')!.readBytes()!);
    for (final secret in ['ensaio-geral', 'studio', 'waveform']) {
      expect(manifest.contains(secret), isFalse, reason: secret);
    }
    _step('pack ${p.basename(pack.path)} entries: ${entries.join(', ')}; '
        'no source bytes, manifest without ensaio-geral/studio/waveform');
    await toastGone(tester);

    // STU-53: the source is gone; the Studio says so and offers a way out.
    File(p.join(phone.studio.path, _songId, 'source.mp3')).deleteSync();
    await openStudio('Retomar corte');
    await settlePackageE2e(tester,
        () => find.text('O áudio deste corte não está mais disponível.'));
    expect(find.text('Descartar rascunho'), findsOneWidget);
    expect(find.text('Importar outro áudio'), findsOneWidget);
    _step('source deleted → "O áudio deste corte não está mais '
        'disponível." with "Descartar rascunho" and "Importar outro áudio"');

    // STU-57: "Apagar tudo" removes library/studio and the draft rows.
    expect(await _studioRows(tester, phone), (sources: 1, segments: 3));
    phone.container.read(routerProvider).goNamed('library');
    await settlePackageE2e(tester, () => find.bySemanticsLabel('Perfil'));
    await tapPackageE2e(tester, find.bySemanticsLabel('Perfil'));
    await settlePackageE2e(tester, () => find.byType(ProfileScreen));
    await tapPackageE2e(tester, find.byKey(ProfileScreen.yourDataRowKey));
    await settlePackageE2e(tester, () => find.byType(YourDataScreen));
    await tapPackageE2e(
        tester, find.text('Apagar perfil e tudo deste aparelho'));
    await settlePackageE2e(
        tester, () => find.text('Apagar tudo deste aparelho?'));
    await tapPackageE2e(tester, find.text('Continuar'));
    await settlePackageE2e(tester, () => find.text('Última confirmação'));
    await tester.enterText(find.byType(TextField).last, 'APAGAR');
    await tester.pump();
    await tapPackageE2e(tester, find.text('Apagar definitivamente'));
    for (var i = 0; i < 300 && phone.studio.existsSync(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(phone.studio.existsSync(), isFalse);
    expect(Directory(p.join(docs.path, 'library')).existsSync(), isFalse);
    expect(await _studioRows(tester, phone), (sources: 0, segments: 0));
    _step('Apagar tudo → library/studio exists='
        '${phone.studio.existsSync()}; library/ exists='
        '${Directory(p.join(docs.path, 'library')).existsSync()}; '
        'studio rows ${await _studioRows(tester, phone)}');

    await toastGone(tester);
    await phone.close(tester);
    semantics.dispose();
  });
}

Future<({int sources, int segments})> _studioRows(
  WidgetTester tester,
  StudioPhone phone,
) async =>
    (await tester.runAsync(() async {
      Future<int> count(String table) async => (await phone.phone.db
              .customSelect('SELECT COUNT(*) AS c FROM $table')
              .getSingle())
          .read<int>('c');
      return (
        sources: await count('studio_sources'),
        segments: await count('studio_segments'),
      );
    }))!;
