// Failure modes (written before the code, CLAUDE.md rule 3):
// PKG-35: a second tap while exporting writes the file twice, or the
//         state stays `exporting` after the end.
// PKG-34: a failed write or a share sheet that cannot open ends silent.
// a dismissed share sheet shows the failure toast.
// a success shows the failure toast, or the file is shared as anything
// but the JSON the exporter wrote (PKG-31).

import 'dart:async';

import 'package:cantae/data/package/personal_data_exporter.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/presentation/providers/personal_data_export_notifier.dart';
import 'package:cantae/presentation/providers/song_export_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _file = '/tmp/cantae-share/cantae-meus-dados-2026-12-07.json';

class _FakeExporter implements PersonalDataExporter {
  Completer<Result<String, PackageFailure>>? gate;
  Result<String, PackageFailure> next = const Result.success(_file);
  var exports = 0;

  @override
  Future<Result<String, PackageFailure>> export() async {
    exports++;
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

void main() {
  late _FakeExporter exporter;
  late _FakeSharer sharer;
  late ProviderContainer container;
  late int failures;

  setUp(() {
    exporter = _FakeExporter();
    sharer = _FakeSharer();
    container = ProviderContainer(overrides: [
      personalDataExporterProvider.overrideWithValue(exporter),
      fileSharerProvider.overrideWithValue(sharer),
    ]);
    addTearDown(container.dispose);
    container.listen(personalDataExportProvider, (_, __) {});
    failures = 0;
    final sub = container
        .read(personalDataExportProvider.notifier)
        .failures
        .listen((_) => failures++);
    addTearDown(sub.cancel);
  });

  PersonalDataExportNotifier notifier() =>
      container.read(personalDataExportProvider.notifier);
  PersonalDataExportStatus status() =>
      container.read(personalDataExportProvider);

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a second tap while exporting is ignored', () async {
    exporter.gate = Completer();

    final first = notifier().export();
    expect(status(), PersonalDataExportStatus.exporting);
    await notifier().export();
    expect(exporter.exports, 1);

    exporter.gate!.complete(exporter.next);
    await first;
    expect(exporter.exports, 1);
    expect(sharer.shared.length, 1);
    expect(status(), PersonalDataExportStatus.idle);
  });

  test('exporter failure: one failure event, nothing shared', () async {
    exporter.next =
        Result.failure(PackageFailure(code: 'package.build-failed'));

    await notifier().export();
    await settle();

    expect(failures, 1);
    expect(sharer.shared, isEmpty);
    expect(status(), PersonalDataExportStatus.idle);
  });

  test('sharer failure: one failure event', () async {
    sharer.next = Result.failure(PackageFailure(code: 'package.share-failed'));

    await notifier().export();
    await settle();

    expect(failures, 1);
    expect(status(), PersonalDataExportStatus.idle);
  });

  test('dismissed: no event', () async {
    sharer.next = const Result.success(ShareOutcome.dismissed);

    await notifier().export();
    await settle();

    expect(failures, 0);
    expect(status(), PersonalDataExportStatus.idle);
  });

  test('success: the JSON file is shared, no event', () async {
    await notifier().export();
    await settle();

    expect(sharer.shared.single, (_file, 'application/json'));
    expect(failures, 0);
    expect(status(), PersonalDataExportStatus.idle);
  });
}
