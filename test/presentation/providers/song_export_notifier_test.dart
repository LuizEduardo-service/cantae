// Failure modes (written before the code, CLAUDE.md rule 3):
// PKG-02: a second tap while the pack is built runs the exporter twice.
// PKG-03: a song without tracks opens the share sheet, or ends silent.
// PKG-04: an export failure opens the share sheet anyway, or ends silent.
// a share sheet that cannot open ends silent instead of `failed`.
// PKG-08: a dismissed sheet is reported as a failure (it shows a toast).
// the state stays `preparing` after any ending, locking the button.
// an event fires again when a listener subscribes later (a rebuild).

import 'dart:async';

import 'package:cantae/data/package/song_package_exporter.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeExporter implements SongPackageExporter {
  Completer<Result<String, PackageFailure>>? gate;
  Result<String, PackageFailure> next =
      const Result.success('/tmp/cantae-share/Ave Verum.cantae');
  final exported = <String>[];

  @override
  Future<Result<String, PackageFailure>> export(Song song) async {
    exported.add(song.id);
    final g = gate;
    return g == null ? next : g.future;
  }
}

class _FakeSharer implements FileSharer {
  Result<ShareOutcome, PackageFailure> next =
      const Result.success(ShareOutcome.shared);
  final shared = <(String, String)>[];

  @override
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  }) async {
    shared.add((path, mimeType));
    return next;
  }
}

const _song = Song(
  id: 'song-ave',
  name: 'Ave Verum',
  author: 'W. A. Mozart',
  tracks: [SongTrack(id: 't1', filePath: '/lib/a.mp3', naipe: Naipe.soprano)],
);

void main() {
  late _FakeExporter exporter;
  late _FakeSharer sharer;
  late ProviderContainer container;
  late List<SongExportEvent> events;
  late List<SongExportStatus> states;

  setUp(() {
    exporter = _FakeExporter();
    sharer = _FakeSharer();
    container = ProviderContainer(overrides: [
      songPackageExporterProvider.overrideWithValue(exporter),
      fileSharerProvider.overrideWithValue(sharer),
    ]);
    addTearDown(container.dispose);
    states = [];
    container.listen(songExportProvider('song-ave'), (_, s) => states.add(s),
        fireImmediately: true);
    events = [];
    final sub = container
        .read(songExportProvider('song-ave').notifier)
        .events
        .listen(events.add);
    addTearDown(sub.cancel);
  });

  SongExportNotifier notifier() =>
      container.read(songExportProvider('song-ave').notifier);

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a second export while preparing does not call the exporter again',
      () async {
    exporter.gate = Completer();

    final first = notifier().export(_song);
    expect(container.read(songExportProvider('song-ave')),
        SongExportStatus.preparing);
    await notifier().export(_song);
    expect(exporter.exported, ['song-ave']);

    exporter.gate!.complete(exporter.next);
    await first;
    await settle();
    expect(exporter.exported, ['song-ave']);
    expect(sharer.shared.single.$1, '/tmp/cantae-share/Ave Verum.cantae');
    expect(events, [SongExportEvent.done]);
    expect(states, [
      SongExportStatus.idle,
      SongExportStatus.preparing,
      SongExportStatus.idle,
    ]);
  });

  test('no tracks: noTracks, the sharer is not called', () async {
    exporter.next = Result.failure(PackageFailure(code: 'package.no-tracks'));

    await notifier().export(_song);
    await settle();

    expect(events, [SongExportEvent.noTracks]);
    expect(sharer.shared, isEmpty);
    expect(
        container.read(songExportProvider('song-ave')), SongExportStatus.idle);
  });

  test('exporter failure: failed, the sharer is not called', () async {
    exporter.next =
        Result.failure(PackageFailure(code: 'package.build-failed'));

    await notifier().export(_song);
    await settle();

    expect(events, [SongExportEvent.failed]);
    expect(sharer.shared, isEmpty);
    expect(
        container.read(songExportProvider('song-ave')), SongExportStatus.idle);
  });

  test('a sharer failure: failed', () async {
    sharer.next = Result.failure(PackageFailure(code: 'package.share-failed'));

    await notifier().export(_song);
    await settle();

    expect(sharer.shared.single.$1, '/tmp/cantae-share/Ave Verum.cantae');
    expect(events, [SongExportEvent.failed]);
    expect(
        container.read(songExportProvider('song-ave')), SongExportStatus.idle);
  });

  test('dismissed: dismissed', () async {
    sharer.next = const Result.success(ShareOutcome.dismissed);

    await notifier().export(_song);
    await settle();

    expect(events, [SongExportEvent.dismissed]);
    expect(
        container.read(songExportProvider('song-ave')), SongExportStatus.idle);
  });

  test('shared: done, the pack is shared as a ZIP', () async {
    await notifier().export(_song);
    await settle();

    expect(events, [SongExportEvent.done]);
    expect(sharer.shared.single,
        ('/tmp/cantae-share/Ave Verum.cantae', 'application/zip'));
    expect(
        container.read(songExportProvider('song-ave')), SongExportStatus.idle);
  });

  test('a late listener does not receive a past event again', () async {
    await notifier().export(_song);
    await settle();
    final late = <SongExportEvent>[];
    final sub = notifier().events.listen(late.add);
    addTearDown(sub.cancel);
    await settle();

    expect(events, [SongExportEvent.done]);
    expect(late, isEmpty);
  });
}
