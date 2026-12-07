// Failure modes (written before the code, CLAUDE.md rule 3),
// PKG-09/10/39:
// 1. A cancelled chooser is reported as an error: it must be `null`, so the
//    screen goes back with no toast (PKG-10).
// 2. A picked file loses its path or name on the way.
// 3. A file without a local path is passed on, so the importer cannot read
//    it: it must be `package.pick-failed`.
// 4. A chooser that cannot open escapes as an exception: it must be
//    `package.pick-failed` (PKG-39).
// 5. Clearing the chooser's copies throws: it must stay quiet.

import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:cantae/infrastructure/files/file_picker_song_package_picker.dart';
import 'package:flutter_test/flutter_test.dart';

String? _code(Result<PickedPackage?, PackageFailure> r) =>
    r.when(success: (_) => null, failure: (f) => f.code);

void main() {
  test('a cancelled chooser is null, not an error', () async {
    final r =
        await FilePickerSongPackagePicker(pickFile: () async => null).pick();
    expect(r.isSuccess, isTrue);
    expect(r.when(success: (v) => v, failure: (_) => fail('failure')), isNull);
  });

  test('a picked file comes back with its path and name', () async {
    final r = await FilePickerSongPackagePicker(
      pickFile: () async => (
        path: '/cache/Ave Verum Corpus.cantae',
        name: 'Ave Verum Corpus.cantae'
      ),
    ).pick();
    final picked = r.when(success: (v) => v, failure: (f) => fail(f.code));
    expect(picked?.path, '/cache/Ave Verum Corpus.cantae');
    expect(picked?.name, 'Ave Verum Corpus.cantae');
  });

  test('a file without a local path is pick-failed', () async {
    final r = await FilePickerSongPackagePicker(
      pickFile: () async => (path: null, name: 'Ave Verum Corpus.cantae'),
    ).pick();
    expect(_code(r), 'package.pick-failed');
  });

  test('a chooser that throws is pick-failed', () async {
    final r = await FilePickerSongPackagePicker(
      pickFile: () async => throw StateError('no activity'),
    ).pick();
    expect(_code(r), 'package.pick-failed');
  });

  test('a throwing release stays quiet', () async {
    var calls = 0;
    final picker = FilePickerSongPackagePicker(
      releaseTemporaryFiles: () async {
        calls++;
        throw StateError('cache gone');
      },
    );
    await expectLater(picker.releaseTemporaryFiles(), completes);
    expect(calls, 1);
  });
}
