// Failure modes (written before the code, CLAUDE.md rule 3):
// PKG-10: a cancelled chooser ends anywhere but `cancelled`.
// PKG-39: a chooser that cannot open ends anywhere but `pickFailed`.
// PKG-11: the pack is checked with no `verifying` state on screen.
// PKG-12/13: a corrupt or newer pack ends the flow instead of showing the
//            error state, or the two are confused.
// PKG-14: a new song is not saved, or ends without its id.
// PKG-29: an identical pack is saved again or opens the sheet.
// PKG-22: confirm before a choice saves something.
// PKG-25..27: a choice is saved as another, or ends with the wrong outcome.
// PKG-28: cancel on the sheet leaves the staging (importer.cancel not run).
// PKG-40: a failed save ends anywhere but `saveFailed`.
// "Escolher outro pacote" does not open the chooser again.

import 'package:cantae/data/package/song_package_importer.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/package/package_conflict_rule.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/infrastructure/database/app_database.dart';
import 'package:cantae/presentation/providers/package_import_notifier.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _manifest = RoomSongManifest(
  songId: 'song-ave',
  songRevision: 0,
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  version: 'SATB',
  tracks: [
    ManifestTrack(
      trackId: 't1',
      naipe: Naipe.soprano,
      startDelayMs: 0,
      isPlayback: false,
      sha256:
          'aa11bb22cc33dd44ee55ff6600112233445566778899aabbccddeeff00112233',
      sizeBytes: 4000,
      extension: 'mp3',
    ),
  ],
  lyrics: [],
);

StagedImport _staged(PackageArrival arrival) => StagedImport(
      manifest: _manifest,
      staged: const {},
      existing: null,
      arrival: arrival,
    );

class _FakePicker implements SongPackagePicker {
  Result<PickedPackage?, PackageFailure> next = const Result.success(
      PickedPackage(path: '/cache/ave.cantae', name: 'Ave Verum.cantae'));
  var picks = 0;
  var releases = 0;

  @override
  Future<Result<PickedPackage?, PackageFailure>> pick() async {
    picks++;
    return next;
  }

  @override
  Future<void> releaseTemporaryFiles() async => releases++;
}

class _FakeImporter implements SongPackageImporter {
  Result<StagedImport, PackageFailure> nextOpen =
      Result.success(_staged(PackageArrival.isNew));
  Result<String, PackageFailure> nextCommit = const Result.success('song-ave');
  final opened = <String>[];
  final commits = <PackageChoice?>[];
  final cancelled = <StagedImport>[];

  @override
  Future<Result<StagedImport, PackageFailure>> open(String path) async {
    opened.add(path);
    return nextOpen;
  }

  @override
  Future<Result<String, PackageFailure>> commit(
    StagedImport staged,
    PackageChoice? choice,
  ) async {
    commits.add(choice);
    return nextCommit;
  }

  @override
  Future<void> cancel(StagedImport staged) async => cancelled.add(staged);
}

void main() {
  late _FakePicker picker;
  late _FakeImporter importer;
  late ProviderContainer container;
  late List<PackageImportState> states;

  setUp(() {
    picker = _FakePicker();
    importer = _FakeImporter();
    // A save refreshes the library lists, which read this database.
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      songPackagePickerProvider.overrideWithValue(picker),
      songPackageImporterProvider.overrideWithValue(importer),
    ]);
    addTearDown(container.dispose);
    states = [];
    container.listen(packageImportProvider, (_, s) => states.add(s),
        fireImmediately: true);
  });

  PackageImportNotifier notifier() =>
      container.read(packageImportProvider.notifier);
  PackageImportState state() => container.read(packageImportProvider);

  void expectFinished(PackageImportOutcome outcome, [String? songId]) {
    final s = state();
    expect(s, isA<ImportFinished>());
    s as ImportFinished;
    expect(s.outcome, outcome);
    expect(s.songId, songId);
  }

  Future<ImportConflict> inConflict() async {
    importer.nextOpen = Result.success(_staged(PackageArrival.conflict));
    await notifier().start();
    return state() as ImportConflict;
  }

  test('a cancelled chooser: finished(cancelled), nothing opened', () async {
    picker.next = const Result.success(null);

    await notifier().start();

    expectFinished(PackageImportOutcome.cancelled);
    expect(importer.opened, isEmpty);
  });

  test('a chooser that fails: finished(pickFailed)', () async {
    picker.next = Result.failure(PackageFailure(code: 'package.pick-failed'));

    await notifier().start();

    expectFinished(PackageImportOutcome.pickFailed);
    expect(importer.opened, isEmpty);
  });

  test('a corrupt pack: error(corrupt), nothing saved', () async {
    importer.nextOpen = Result.failure(PackageFailure(code: 'package.corrupt'));

    await notifier().start();

    expect((state() as ImportRefused).error, PackageImportError.corrupt);
    expect(importer.commits, isEmpty);
  });

  test('a newer pack: error(newerVersion), nothing saved', () async {
    importer.nextOpen =
        Result.failure(PackageFailure(code: 'package.newer-version'));

    await notifier().start();

    expect((state() as ImportRefused).error, PackageImportError.newerVersion);
    expect(importer.commits, isEmpty);
  });

  test('a new song: verifying, saving, finished(imported, id)', () async {
    await notifier().start();

    expect(importer.opened, ['/cache/ave.cantae']);
    expect(importer.commits, [null]);
    expect(states.map((s) => s.runtimeType), [
      ImportPicking,
      ImportVerifying,
      ImportSaving,
      ImportFinished,
    ]);
    expectFinished(PackageImportOutcome.imported, 'song-ave');
    expect(picker.releases, 1);
  });

  test('an identical pack: finished(alreadyHave), nothing saved', () async {
    importer.nextOpen = Result.success(_staged(PackageArrival.identical));

    await notifier().start();

    expectFinished(PackageImportOutcome.alreadyHave, 'song-ave');
    expect(importer.commits, isEmpty);
  });

  test('a conflict waits on the sheet; confirm before a choice does nothing',
      () async {
    final conflict = await inConflict();

    expect(conflict.fileName, 'Ave Verum.cantae');
    expect(conflict.choice, isNull);
    await notifier().confirm();

    expect(importer.commits, isEmpty);
    expect(state(), isA<ImportConflict>());
  });

  for (final (choice, outcome, id) in [
    (PackageChoice.keepBoth, PackageImportOutcome.imported, 'copy-id'),
    (PackageChoice.ignore, PackageImportOutcome.ignored, 'song-ave'),
    (PackageChoice.replace, PackageImportOutcome.replaced, 'song-ave'),
  ]) {
    test('${choice.name} then confirm: finished(${outcome.name})', () async {
      importer.nextCommit = Result.success(id);
      await inConflict();

      notifier().choose(choice);
      expect((state() as ImportConflict).choice, choice);
      await notifier().confirm();

      expect(importer.commits, [choice]);
      expectFinished(outcome, id);
    });
  }

  test('cancel on the sheet: importer.cancel, finished(cancelled)', () async {
    await inConflict();
    notifier().choose(PackageChoice.replace);

    await notifier().cancel();

    expect(importer.cancelled.single.arrival, PackageArrival.conflict);
    expect(importer.commits, isEmpty);
    expectFinished(PackageImportOutcome.cancelled);
  });

  test('a failed save: finished(saveFailed)', () async {
    importer.nextCommit =
        Result.failure(PackageFailure(code: 'package.save-failed'));

    await notifier().start();

    expectFinished(PackageImportOutcome.saveFailed);
  });

  test('retry from the error state opens the chooser again', () async {
    importer.nextOpen = Result.failure(PackageFailure(code: 'package.corrupt'));
    await notifier().start();
    importer.nextOpen = Result.success(_staged(PackageArrival.isNew));

    await notifier().retry();

    expect(picker.picks, 2);
    expectFinished(PackageImportOutcome.imported, 'song-ave');
  });
}
