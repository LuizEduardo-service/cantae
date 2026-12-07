// Failure modes (written before the code, CLAUDE.md rule 3), PKG-01/08:
// 1. A closed sheet is reported as shared (or as an error): it must be
//    `dismissed`, so the screen shows no toast (PKG-08).
// 2. Android often answers `unavailable` even when something was shared:
//    `success` and `unavailable` must both be `shared`.
// 3. A sheet that cannot open escapes as an exception: it must be
//    `package.share-failed`.
// 4. The file goes out without its path or MIME type: both must reach the
//    share call unchanged.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/infrastructure/files/share_plus_file_sharer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

const _path = '/tmp/cantae-share/Ave Verum Corpus.cantae';
const _mime = 'application/zip';

Future<Result<ShareOutcome, PackageFailure>> _shareWith(
  ShareResultStatus status,
) =>
    SharePlusFileSharer(
      share: (_) async => ShareResult('', status),
    ).share(_path, mimeType: _mime);

ShareOutcome? _outcome(Result<ShareOutcome, PackageFailure> r) =>
    r.when(success: (o) => o, failure: (_) => null);

void main() {
  test('a dismissed sheet is dismissed', () async {
    expect(_outcome(await _shareWith(ShareResultStatus.dismissed)),
        ShareOutcome.dismissed);
  });

  test('success is shared', () async {
    expect(_outcome(await _shareWith(ShareResultStatus.success)),
        ShareOutcome.shared);
  });

  test('unavailable is shared', () async {
    expect(_outcome(await _shareWith(ShareResultStatus.unavailable)),
        ShareOutcome.shared);
  });

  test('a throwing share call is share-failed', () async {
    final r = await SharePlusFileSharer(
      share: (_) async => throw StateError('no activity'),
    ).share(_path, mimeType: _mime);
    expect(r.when(success: (_) => null, failure: (f) => f.code),
        'package.share-failed');
  });

  test('the file path and MIME type reach the share call', () async {
    ShareParams? sent;
    await SharePlusFileSharer(
      share: (params) async {
        sent = params;
        return const ShareResult('', ShareResultStatus.success);
      },
    ).share(_path, mimeType: _mime);

    expect(sent?.files, hasLength(1));
    expect(sent!.files!.single.path, _path);
    expect(sent!.files!.single.mimeType, _mime);
  });
}
