// End-to-end flow for a pack of a song the phone already has (PKG-20,
// 25..29).
//
// Real pieces: `CantaeApp`, a drift database in memory per phone, the
// exporter, the importer, the ZIP archive and the file importer on
// temporary folders. Replaced: the share sheet and the system chooser.
//
// What can go wrong: an identical pack opens the sheet or saves again; a
// conflict changes the library before a choice; "Cancelar" or "Ignorar"
// change it; "Manter as duas" overwrites the original or loses its
// tracks; "Substituir" loses the rehearsal history or the last rehearsal
// date, or leaves the old files behind; staging is left in the temp folder;
// the Biblioteca or the Detalhe keep showing the song as it was before the
// import (both are cached providers).
//
// Artifact: every check prints a `[conflict-e2e] ...` line.
import 'dart:io';

import 'package:cantae/domain/entities/rehearsal_log.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/presentation/providers/rehearsal_providers.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:cantae/presentation/routing/app_router.dart';
import 'package:cantae/presentation/screens/package_import/package_conflict_sheet.dart';
import 'package:cantae/presentation/widgets/voice_part_badge.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../fixtures/package_phones.dart';

void _step(String line) {
  // ignore: avoid_print
  print('[conflict-e2e] $line');
}

String _describe(List<Song> songs) =>
    songs.map((s) => '"${s.name}" (${s.tracks.length} tracks)').join(', ');

/// The Detalhe's Baixo badge drawn as a track it has.
final _baixoFilled = find.byWidgetPredicate((w) =>
    w is VoicePartBadge &&
    w.part == VoicePart.baixo &&
    w.variant == VoicePartBadgeVariant.filled);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'Ana already has "Ave Verum": an identical pack changes nothing, and '
      'a pack with one more track goes through cancel, ignore, keep both '
      'and replace', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final root = Directory.systemTemp.createTempSync('cantae_e2e_conflict');
    addTearDown(() => root.deleteSync(recursive: true));

    // Marina builds two packs of the same song: as Ana has it, and with
    // one more track.
    final marina = PackagePhone('marina', root);
    await marina.launch(tester);
    Future<File> exportAs(int tracks, String name) async {
      final ave = aveVerum(marina.library, tracks: tracks);
      await marina.seed(tester, ave.song, ave.bytes);
      final path = (await tester.runAsync(() => marina.container
              .read(songPackageExporterProvider)
              .export(ave.song)))!
          .when(success: (p) => p, failure: (f) => fail(f.code));
      return File(path).copySync(p.join(root.path, name));
    }

    final same = await exportAs(3, 'igual.cantae');
    final bigger = await exportAs(5, 'Ave Verum.cantae');
    _step('packs: ${p.basename(same.path)} (3 tracks), '
        '${p.basename(bigger.path)} (5 tracks)');
    await marina.close(tester);

    // Ana: "Ave Verum" with 3 tracks (no Baixo),
    // rehearsed once.
    final ana = PackagePhone('ana', root);
    final rehearsedAt = DateTime(2026, 11, 25, 19, 40);
    final mine = aveVerum(ana.library, tracks: 3, lastRehearsedAt: rehearsedAt);
    await ana.launch(tester);
    await ana.seed(tester, mine.song, mine.bytes);
    await tester.runAsync(
        () => ana.container.read(rehearsalRepositoryProvider).add(RehearsalLog(
              id: 'log-1',
              songId: mine.song.id,
              startedAt: rehearsedAt,
              endedAt: rehearsedAt.add(const Duration(minutes: 12)),
              durationMs: 720000,
              mode: RehearsalMode.solo,
              maxParticipants: 1,
              loopCount: 3,
            )));
    await settlePackageE2e(tester, () => find.text('Ave Verum'));
    final router = ana.container.read(routerProvider);

    Future<int> logs(String songId) async => (await tester.runAsync(() =>
            ana.container.read(rehearsalRepositoryProvider).getBySong(songId)))!
        .when(success: (l) => l.length, failure: (f) => fail(f.code));

    void noStaging() => expect(
        ana.staging.existsSync() ? ana.staging.listSync() : const [], isEmpty);

    Future<void> import(File pack) async {
      router.goNamed('library');
      await settlePackageE2e(tester, () => find.text('Importar'));
      ana.picker.queue.add(pack);
      await tapPackageE2e(tester, find.text('Importar'));
    }

    Future<void> conflict() async {
      await import(bigger);
      await settlePackageE2e(tester, () => find.byType(PackageConflictSheet));
      expect(find.text('Você já tem esta música'), findsOneWidget);
      expect(find.text('Ave Verum.cantae'), findsOneWidget);
    }

    Future<void> choose(String tile, String confirm) async {
      await tapPackageE2e(tester, find.text(tile));
      await tapPackageE2e(tester, find.text(confirm));
    }

    // PKG-29: identical → toast, no sheet, nothing changes.
    await import(same);
    await settlePackageE2e(tester, () => find.text('Você já tem esta música.'));
    expect(find.byType(PackageConflictSheet), findsNothing);
    var songs = await ana.songs(tester);
    expect(songs, hasLength(1));
    expect(songs.single.tracks, hasLength(3));
    noStaging();
    _step('identical → "Você já tem esta música."; library: '
        '${_describe(songs)}');
    await toastGone(tester);

    // PKG-26: ignore.
    await conflict();
    await choose('Ignorar o pacote', 'Ignorar pacote');
    await settlePackageE2e(tester, () => find.text('Pacote ignorado.'));
    songs = await ana.songs(tester);
    expect(songs, hasLength(1));
    expect(songs.single.tracks, hasLength(3));
    expect(ana.libraryFiles(), hasLength(3));
    noStaging();
    _step('ignore → "Pacote ignorado."; library: ${_describe(songs)}, '
        '${ana.libraryFiles().length} files');
    await toastGone(tester);

    // PKG-28: cancel.
    await conflict();
    await tapPackageE2e(tester, find.text('Cancelar'));
    await settlePackageE2e(tester, () => find.text('Importar'));
    songs = await ana.songs(tester);
    expect(songs, hasLength(1));
    expect(songs.single.tracks, hasLength(3));
    expect(ana.libraryFiles(), hasLength(3));
    noStaging();
    _step('cancel → back to the Biblioteca; library: ${_describe(songs)}');

    // PKG-25: keep both.
    await conflict();
    await choose('Manter as duas', 'Importar como cópia');
    await settlePackageE2e(tester, () => find.text('Música importada.'));
    songs = await ana.songs(tester);
    expect(songs, hasLength(2));
    final original = songs.singleWhere((s) => s.id == mine.song.id);
    final copy = songs.singleWhere((s) => s.id != mine.song.id);
    expect(original.name, 'Ave Verum');
    expect(original.tracks, hasLength(3));
    expect(copy.name, 'Ave Verum (cópia)');
    expect(copy.tracks, hasLength(5));
    expect(find.text('Ave Verum (cópia)'), findsWidgets);
    // The 3 shared tracks are reused; only the 2 new ones are new files.
    expect(ana.libraryFiles(), hasLength(5));
    noStaging();
    _step('keep both → "Música importada."; library: ${_describe(songs)}, '
        '${ana.libraryFiles().length} files');
    await toastGone(tester);

    // The Biblioteca was on screen before the import: it must list the copy.
    // Settle on "Importar", not on the title: the leaving Detalhe of the
    // copy shows that title during the page transition.
    router.goNamed('library');
    await settlePackageE2e(tester, () => find.text('Importar'));
    expect(find.text('Ave Verum (cópia)'), findsOneWidget);
    expect(find.text('Ave Verum'), findsOneWidget);
    _step('Biblioteca on screen lists "Ave Verum" and "Ave Verum (cópia)"');

    // Open Ana's Detalhe before replacing, so it is cached without Baixo.
    router.goNamed('song-detail', pathParameters: {'id': mine.song.id});
    await settlePackageE2e(tester, () => find.text('Ensaiar só'));
    expect(_baixoFilled, findsNothing);

    // PKG-27: replace keeps the history and the last rehearsal.
    await conflict();
    await choose('Substituir a minha', 'Substituir minha música');
    await settlePackageE2e(tester, () => find.text('Música substituída.'));
    songs = await ana.songs(tester);
    expect(songs, hasLength(2));
    final replaced = songs.singleWhere((s) => s.id == mine.song.id);
    expect(replaced.name, 'Ave Verum');
    expect(replaced.tracks, hasLength(5));
    expect(replaced.lastRehearsedAt, rehearsedAt);
    expect(await logs(mine.song.id), 1);
    // The Detalhe opened after the replace shows the pack's version.
    expect(find.text('Ave Verum'), findsOneWidget);
    expect(_baixoFilled, findsOneWidget);
    _step('replace → Detalhe on screen shows the 5-track version, '
        'now with a Baixo track');
    noStaging();
    _step('replace → "Música substituída."; library: ${_describe(songs)}; '
        'history ${await logs(mine.song.id)} rehearsal, last rehearsed '
        '${replaced.lastRehearsedAt!.toIso8601String()}');
    await toastGone(tester);

    await ana.close(tester);
    semantics.dispose();
  });
}
