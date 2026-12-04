import 'dart:io';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/profile/profile_photo_files.dart';
import 'package:cantae/infrastructure/files/file_picker_profile_photo_files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (PRF-39..43, PRF-50):
// - a cancelled picker is reported as an error (a toast on cancel);
// - a picker that cannot open escapes as an exception;
// - an invalid type, or a photo over 10 MB, is still copied into the app;
// - a stored photo reuses a name, so the image cache shows the old photo;
// - the stored copy differs from the chosen file, or lands outside
//   <docs>/profile;
// - the picker's temporary copies are left behind after a store;
// - deleting a file that is already gone fails;
// - a photo file that vanished resolves to a path the avatar cannot load.
void main() {
  late Directory docs;
  late Directory source;
  late int ids;
  late int releases;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('cantae_photo_docs');
    source = Directory.systemTemp.createTempSync('cantae_photo_src');
    ids = 0;
    releases = 0;
    addTearDown(() {
      docs.deleteSync(recursive: true);
      source.deleteSync(recursive: true);
    });
  });

  FilePickerProfilePhotoFiles files({Future<PickedPhoto?> Function()? pick}) =>
      FilePickerProfilePhotoFiles(
        newId: () => 'id-${ids++}',
        documents: () async => docs,
        pickImage: pick ?? () async => null,
        releaseTemporaryFiles: () async => releases++,
      );

  PickedPhoto picked(String name, {int sizeBytes = 1024}) {
    final file = File(p.join(source.path, name))
      ..writeAsBytesSync(List<int>.generate(sizeBytes, (i) => i % 251));
    return PickedPhoto(path: file.path, name: name);
  }

  Directory profileDir() => Directory(p.join(docs.path, 'profile'));

  List<String> storedNames() => profileDir().existsSync()
      ? profileDir().listSync().map((e) => p.basename(e.path)).toList()
      : <String>[];

  String? code<T>(Result<T, StorageFailure> r) =>
      r.when(success: (_) => null, failure: (f) => f.code);

  group('pick (PRF-41)', () {
    test('a cancelled picker returns null with no failure', () async {
      final r = await files().pick();
      expect(r.when(success: (v) => v, failure: (f) => fail(f.code)), isNull);
    });

    test('the chosen image comes back as picked', () async {
      final photo = picked('ana.png');
      final r = await files(pick: () async => photo).pick();
      final value = r.when(success: (v) => v, failure: (f) => fail(f.code));
      expect(value!.path, photo.path);
      expect(value.name, 'ana.png');
    });

    test('a picker that cannot open fails with picker_failed', () async {
      final r = await files(pick: () async => throw StateError('no ui')).pick();
      expect(code(r), 'picker_failed');
    });
  });

  group('store (PRF-39, PRF-40, PRF-43)', () {
    test('copies the photo into <docs>/profile under a fresh name', () async {
      final photo = picked('Ana.PNG');
      final photoFiles = files();

      final first = (await photoFiles.store(photo))
          .when(success: (v) => v, failure: (f) => fail(f.code));
      final second = (await photoFiles.store(photo))
          .when(success: (v) => v, failure: (f) => fail(f.code));

      expect(first, 'photo-id-0.png');
      expect(second, 'photo-id-1.png');
      expect(
        File(p.join(profileDir().path, first)).readAsBytesSync(),
        File(photo.path).readAsBytesSync(),
      );
      expect(storedNames()..sort(), ['photo-id-0.png', 'photo-id-1.png']);
      expect(releases, 2);
    });

    test('an invalid type is refused and nothing is copied', () async {
      final r = await files().store(picked('partitura.pdf'));

      expect(code(r), 'profile.photo-invalid');
      expect(storedNames(), isEmpty);
    });

    test('a photo of 11 MB is refused and nothing is copied', () async {
      final r = await files().store(picked('ana.jpg', sizeBytes: 11 << 20));

      expect(code(r), 'profile.photo-invalid');
      expect(storedNames(), isEmpty);
    });

    test('a chosen file that cannot be read fails with photo-store-failed',
        () async {
      final r = await files().store(
        PickedPhoto(path: p.join(source.path, 'gone.png'), name: 'gone.png'),
      );

      expect(code(r), 'profile.photo-store-failed');
      expect(storedNames(), isEmpty);
    });
  });

  group('delete and resolve (PRF-42, PRF-50)', () {
    test('delete removes the file and a second delete is fine', () async {
      final photoFiles = files();
      final name = (await photoFiles.store(picked('ana.heic')))
          .when(success: (v) => v, failure: (f) => fail(f.code));
      expect(await photoFiles.resolve(name), p.join(profileDir().path, name));

      await photoFiles.delete(name);
      await photoFiles.delete(name);

      expect(storedNames(), isEmpty);
      expect(await photoFiles.resolve(name), isNull);
    });

    test('a missing file resolves to null', () async {
      expect(await files().resolve('photo-never.png'), isNull);
    });
  });
}
