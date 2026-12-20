import 'dart:io';

import 'package:cantae/infrastructure/studio/studio_bootstrap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes (STU-60, AD-023): a run folder or file an interrupted
// extraction left in `<temp>/studio/` survives the next start; a missing
// `studio/` folder makes the start fail; files outside `studio/` are
// deleted; the FFmpegKit LGPL notice is missing from the licenses page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('cantae_studio_boot'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('deletes leftover run folders and files, and nothing else', () async {
    final run = Directory(p.join(temp.path, 'studio', 'run-1'))
      ..createSync(recursive: true);
    File(p.join(run.path, 'seg-1.m4a')).writeAsBytesSync([1, 2, 3]);
    File(p.join(temp.path, 'studio', 'waveform-1.pcm')).writeAsBytesSync([4]);
    final other = File(p.join(temp.path, 'picker', 'ensaio.mp3'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([5]);

    await bootstrapStudio(tempDir: () async => temp);

    expect(Directory(p.join(temp.path, 'studio')).existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
    expect(other.readAsBytesSync(), [5]);
  });

  test('a missing studio folder is fine', () async {
    await expectLater(bootstrapStudio(tempDir: () async => temp), completes);
    expect(temp.existsSync(), isTrue);
  });

  test('registers the FFmpegKit license notice', () async {
    await bootstrapStudio(tempDir: () async => temp);

    final entries = await LicenseRegistry.licenses.toList();
    final ffmpeg = entries
        .where((e) => e.packages.contains('ffmpeg_kit_flutter_new_audio'));
    expect(ffmpeg, isNotEmpty);
    final text = ffmpeg.first.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('LGPL-3.0'));
  });
}
