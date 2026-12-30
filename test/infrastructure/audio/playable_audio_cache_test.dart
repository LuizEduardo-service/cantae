import 'dart:io';

import 'package:cantae/infrastructure/audio/playable_audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

// Failure modes: MP3/WAV copied for nothing; a copy made twice; a copy cut
// short played later; a failed copy blocking the song; a replaced file
// playing its old copy; the folder growing without limit, or losing a copy
// that is about to play.
void main() {
  late Directory temp;
  late List<String> decoded;
  late bool decodes;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('playable');
    addTearDown(() => temp.delete(recursive: true));
    decoded = [];
    decodes = true;
  });

  PlayableAudioCache cache({int maxBytes = 1000}) => PlayableAudioCache(
        temporary: () async => temp,
        maxBytes: maxBytes,
        decode: (source, output) async {
          decoded.add(p.basename(source));
          await File(output).writeAsBytes(List.filled(100, 1));
          return decodes;
        },
      );

  Future<String> track(String name, [int size = 10]) async {
    final file = File(p.join(temp.path, name));
    await file.writeAsBytes(List.filled(size, 0));
    return file.path;
  }

  List<String> copies() => [
        for (final f in Directory(p.join(temp.path, 'playback')).listSync())
          p.basename(f.path),
      ];

  test('MP3 and WAV play as they are', () async {
    final sources = [await track('a.mp3'), await track('b.wav')];
    expect(await cache().pathsFor(sources), sources);
    expect(decoded, isEmpty);
  });

  test('M4A and AAC play from a WAV copy made once, in order', () async {
    final sources = [
      await track('a.m4a'),
      await track('b.mp3'),
      await track('c.aac'),
    ];
    final first = await cache().pathsFor(sources);
    expect(p.extension(first[0]), '.wav');
    expect(first[1], sources[1]);
    expect(p.basename(first[2]), startsWith('c-'));

    expect(await cache().pathsFor(sources), first);
    expect(decoded, unorderedEquals(['a.m4a', 'c.aac']));
  });

  test('the same file asked twice at once is copied once', () async {
    final source = await track('a.m4a');
    final paths = await cache().pathsFor([source, source]);
    expect(paths.toSet(), hasLength(1));
    expect(decoded, hasLength(1));
  });

  test('a failed copy plays the original and leaves nothing behind', () async {
    decodes = false;
    final source = await track('a.m4a');
    expect(await cache().pathsFor([source]), [source]);
    expect(copies(), isEmpty);
  });

  test('a replaced file gets a new copy', () async {
    final source = await track('a.m4a');
    final old = await cache().pathsFor([source]);
    await track('a.m4a', 11);
    expect(await cache().pathsFor([source]), isNot(old));
  });

  test('the least recently used copies go first, never those in use', () async {
    final small = cache(maxBytes: 250);
    final [a, b] =
        await small.pathsFor([await track('a.m4a'), await track('b.m4a')]);
    final now = DateTime.now();
    await File(a).setLastModified(now.subtract(const Duration(hours: 2)));
    await File(b).setLastModified(now.subtract(const Duration(hours: 1)));

    await small.pathsFor([await track('c.m4a')]);
    expect(File(a).existsSync(), isFalse);
    expect(File(b).existsSync(), isTrue);

    final many = [
      for (final n in ['d', 'e', 'f']) await track('$n.m4a')
    ];
    for (final path in await small.pathsFor(many)) {
      expect(File(path).existsSync(), isTrue);
    }
  });
}
