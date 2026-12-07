// End-to-end flow for the .cantae pack across two phones (PKG-01, 05, 06,
// 12, 14, 15, 16, 19).
//
// Real pieces: `CantaeApp` (router, every screen and notifier), a drift
// database in memory per phone, the exporter, the importer, the ZIP archive
// (Isolate.run + SHA-256) and the file importer on temporary folders. Only
// the share sheet and the system chooser are replaced, since they need a
// person: the sharer keeps a copy of the shared file and the chooser hands
// it to the other phone.
//
// What can go wrong: the pack holds more or less than the manifest and one
// file per track, or something personal; the other phone does not get the
// song, gets it without its tracks or lyrics, or cannot edit it; a pack
// with one flipped byte gets in, or leaves files behind.
//
// Artifact: every check prints a `[package-e2e] ...` line.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cantae/domain/entities/song_origin.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/song_editor/song_editor_screen.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../fixtures/package_phones.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[package-e2e] $line');
}

/// A copy of [pack] with one byte of [track]'s data flipped.
File _tampered(File pack, List<int> track, Directory dir) {
  final bytes = pack.readAsBytesSync();
  // Track data is stored uncompressed: find it and flip a byte inside.
  var at = -1;
  for (var i = 0; i + track.length <= bytes.length && at < 0; i++) {
    var match = true;
    for (var j = 0; j < track.length && match; j++) {
      match = bytes[i + j] == track[j];
    }
    if (match) at = i;
  }
  expect(at, isNot(-1), reason: 'track data stored as is');
  final flipped = at + track.length ~/ 2;
  bytes[flipped] ^= 0xff;
  _step('tampered copy: byte $flipped of ${bytes.length} flipped');
  return File(p.join(dir.path, 'Ave Verum (alterado).cantae'))
    ..writeAsBytesSync(bytes);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Marina exports "Ave Verum" and Ana imports it on an empty phone; a '
      'pack with one flipped byte is refused', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final root = Directory.systemTemp.createTempSync('cantae_e2e_package');
    addTearDown(() => root.deleteSync(recursive: true));

    // Phone A: Marina with "Ave Verum", 4 tracks and lyrics.
    final marina = PackagePhone('marina', root);
    final ave = aveVerum(marina.library);
    await marina.launch(tester);
    await marina.seed(tester, ave.song, ave.bytes);
    await settlePackageE2e(tester, () => find.text('Ave Verum'));

    await tapPackageE2e(tester, find.text('Ave Verum'));
    await settlePackageE2e(tester, () => find.text('Exportar'));
    await tapPackageE2e(tester, find.text('Exportar'));
    await settlePackageE2e(tester, () => find.text('Exportar'));
    for (var i = 0; i < 300 && marina.sharer.shared.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    // PKG-01: one share, the file "<nome>.cantae".
    expect(marina.sharer.shared, hasLength(1));
    final pack = marina.sharer.shared.single;
    expect(p.basename(pack.path), 'Ave Verum.cantae');
    _step('A shared ${p.basename(pack.path)} '
        '(${pack.lengthSync()} B)');

    // PKG-05/06: the manifest and one entry per track, nothing personal.
    final zip = ZipDecoder().decodeBytes(pack.readAsBytesSync());
    final entries = zip.files.map((f) => f.name).toList();
    final expected = [
      'manifest.json',
      for (final t in ave.song.tracks) 'tracks/${p.basename(t.filePath)}',
    ];
    expect(entries.toSet(), expected.toSet());
    expect(entries, hasLength(5));
    expect(entries.first, 'manifest.json');
    _step('entries: ${entries.join(', ')}');
    for (final t in ave.song.tracks) {
      final entry = zip.findFile('tracks/${p.basename(t.filePath)}')!;
      final hash = sha256Hex(entry.readBytes()!);
      expect('$hash.mp3', p.basename(t.filePath));
      _step('  ${t.naipe.name}: sha256 $hash');
    }
    final manifestText =
        utf8.decode(zip.findFile('manifest.json')!.readBytes()!);
    for (final secret in [
      'marina-phone',
      'origin',
      'lastRehearsedAt',
      marina.library.path.replaceAll(r'\', r'\\'),
    ]) {
      expect(manifestText.contains(secret), isFalse, reason: secret);
    }
    _step('manifest has no device id, origin, last rehearsal or path');
    await marina.close(tester);

    // Phone B: Ana, empty library.
    final ana = PackagePhone('ana', root);
    await ana.launch(tester);
    await settlePackageE2e(tester, () => find.text('Abrir pacote .cantae'));
    ana.picker.queue.add(pack);
    await tapPackageE2e(tester, find.text('Abrir pacote .cantae'));
    await settlePackageE2e(tester, () => find.text('Música importada.'));

    // PKG-14: the Detalhe of the new song, saved as created here.
    expect(find.text('Ave Verum'), findsWidgets);
    expect(find.textContaining('Criada por você'), findsOneWidget);
    final imported = (await ana.songs(tester)).single;
    expect(imported.id, ave.song.id);
    expect(imported.name, 'Ave Verum');
    expect(imported.author, 'W. A. Mozart');
    expect(imported.origin, SongOrigin.created);
    expect(imported.tracks, hasLength(4));
    expect(imported.lyrics.map((l) => (l.text, l.onsetMs)).toList(), [
      ('Ave, ave verum corpus', 1200),
      ('Natum de Maria Virgine', 5400),
    ]);
    // PKG-16/19: every file in Ana's library, checked by its hash.
    for (final t in imported.tracks) {
      expect(p.dirname(t.filePath), ana.library.path);
      final bytes = File(t.filePath).readAsBytesSync();
      expect('${sha256Hex(bytes)}.mp3', p.basename(t.filePath));
    }
    expect(ana.libraryFiles(), hasLength(4));
    expect(
        ana.staging.existsSync() ? ana.staging.listSync() : const [], isEmpty);
    _step('B imported "${imported.name}" (${imported.origin.name}): '
        '${imported.tracks.length} tracks, ${imported.lyrics.length} lyric '
        'lines; library: ${ana.libraryFiles().join(', ')}');
    await toastGone(tester);

    // PKG-15: it opens in the track editor, like a song made here.
    expect(find.text('Alinhar entradas'), findsOneWidget);
    ana.container
        .read(routerProvider)
        .goNamed('track-upload', pathParameters: {'id': imported.id});
    await settlePackageE2e(tester, () => find.byType(SongEditorScreen));
    await settlePackageE2e(tester, () => find.text('Salvar música'));
    _step('B opens the imported song in the editor (Faixas)');

    // PKG-12: a copy with one byte flipped is refused; nothing changes.
    final tampered = _tampered(pack, ave.bytes['track-1']!, root);
    final before = ana.libraryFiles();
    ana.container.read(routerProvider).goNamed('library');
    await settlePackageE2e(tester, () => find.text('Importar'));
    ana.picker.queue.add(tampered);
    await tapPackageE2e(tester, find.text('Importar'));
    await settlePackageE2e(tester,
        () => find.text('Este pacote está corrompido ou foi alterado.'));
    final after = await ana.songs(tester);
    expect(after, hasLength(1));
    expect(after.single.tracks.map((t) => t.filePath),
        imported.tracks.map((t) => t.filePath));
    expect(ana.libraryFiles(), before);
    expect(
        ana.staging.existsSync() ? ana.staging.listSync() : const [], isEmpty);
    _step('tampered pack → "Este pacote está corrompido ou foi alterado."; '
        'B still has ${after.length} song, ${before.length} files, no '
        'staging left');

    await ana.close(tester);
    semantics.dispose();
  });
}
