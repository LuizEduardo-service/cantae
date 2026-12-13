import 'package:cantae/infrastructure/audio/ffmpeg_audio_toolkit.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (STU-32, STU-58): the cut command is built as one string or
// splits a path with spaces or `;` into several arguments (command
// injection); a time loses its milliseconds or is rounded; the duration is
// wrong; the output is not re-encoded to AAC 192 kbps 44.1 kHz; a negative
// start, an end not after the start or a relative path reaches FFmpeg.
void main() {
  test('cutArguments builds the design argument list', () {
    expect(
      cutArguments(
        source: '/data/studio/ave/source.mp3',
        startMs: 600500,
        endMs: 900250,
        output: '/cache/studio/run-1/seg-1.m4a',
      ),
      [
        '-y',
        '-ss',
        '600.500',
        '-i',
        '/data/studio/ave/source.mp3',
        '-t',
        '299.750',
        '-vn',
        '-c:a',
        'aac',
        '-b:a',
        '192k',
        '-ar',
        '44100',
        '/cache/studio/run-1/seg-1.m4a',
      ],
    );
  });

  test('600500 ms is formatted as 600.500 s', () {
    expect(
      cutArguments(
          source: '/s.mp3',
          startMs: 600500,
          endMs: 600600,
          output: '/o.m4a')[2],
      '600.500',
    );
    expect(
      cutArguments(
          source: '/s.mp3', startMs: 0, endMs: 600500, output: '/o.m4a')[6],
      '600.500',
    );
  });

  test('a path with spaces and ";" stays one argument', () {
    const source = '/data/Ensaio geral; rm -rf x/source.mp3';
    const output = '/cache/run 1;ls/seg.m4a';
    final args = cutArguments(
      source: source,
      startMs: 0,
      endMs: 1000,
      output: output,
    );

    expect(args, hasLength(15));
    expect(args[4], source);
    expect(args.last, output);
  });

  test('extract refuses a relative path or bad times before running FFmpeg',
      () async {
    const toolkit = FfmpegAudioToolkit();
    final jobs = [
      toolkit.extract(
          source: 'source.mp3', startMs: 0, endMs: 1000, output: '/o.m4a'),
      toolkit.extract(
          source: '/s.mp3', startMs: 0, endMs: 1000, output: '-f.m4a'),
      toolkit.extract(
          source: '/s.mp3', startMs: -1, endMs: 1000, output: '/o.m4a'),
      toolkit.extract(
          source: '/s.mp3', startMs: 1000, endMs: 1000, output: '/o.m4a'),
    ];

    for (final job in jobs) {
      final code =
          (await job.done).when(success: (_) => null, failure: (f) => f.code);
      expect(code, 'studio.extract_failed');
    }
  });
}
