// SPIKE, not product code: is flutter_soloud a safe replacement for one
// just_audio player per naipe? Device only. Results: `[spike]` lines.
// Always run with --no-uninstall: Flutter once removed the real Cantaê app
// from the phone after a run, with its data.
//
// Failure modes, written first:
//  1. a resume leaves two naipes apart (the 21 ms bug)
//  2. a seek, paused or playing, leaves them apart
//  3. a muted naipe stops moving and comes back out of place
//  4. a naipe with a start delay enters at the wrong time, also after a pause
//  5. a format the app accepts does not load, or starts at another point
//  6. the detector is blind (control: a known 21 ms offset must be seen)
//  7. eight long tracks use too much memory/CPU or load slowly
//  8. a track that ended cannot come back after a seek
//  9. it does not live with just_audio in the same process
// 10. it stops in the background or with the screen off
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/domain/audio/metronome_pulse_generator.dart';
import 'package:cantae/domain/audio/playback_remote.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/infrastructure/audio/background_audio_bootstrap.dart';
import 'package:cantae/infrastructure/audio/click_track_wav.dart';
import 'package:cantae/infrastructure/audio/multi_track_audio_engine.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';

final so = SoLoud.instance;
const rate = 44100;

// ignore: avoid_print
void log(String s) => print('[spike] $s');
Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
Duration dms(int v) => Duration(milliseconds: v);

Future<String> clickWav(Directory dir, String name, int durationMs) async {
  final bytes = ClickTrackWav.encode(
    pulses: [
      for (var t = 100; t < durationMs; t += 250)
        MetronomePulse(positionMs: t, isDownbeat: false),
    ],
    durationMs: durationMs,
    sampleRate: rate,
  );
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes);
  return f.path;
}

Future<void> ff(List<String> args) async {
  final s = await FFmpegKit.executeWithArguments(['-y', ...args]);
  expect(ReturnCode.isSuccess(await s.getReturnCode()), isTrue,
      reason: await s.getAllLogsAsString());
}

Future<Float32List> capture(Future<void> Function() body) async {
  final out = BytesBuilder();
  final sub = so.startMixerOutputStream().listen(out.add);
  await body();
  so.stopMixerOutputStream();
  await wait(50);
  await sub.cancel();
  final bytes = out.takeBytes();
  return bytes.buffer.asFloat32List(0, bytes.length ~/ 4);
}

List<int> onsets(Float32List s, int ch) {
  var peak = 0.0;
  for (var i = ch; i < s.length; i += 2) {
    peak = max(peak, s[i].abs());
  }
  final out = <int>[];
  if (peak < 1e-6) return out;
  var last = -100000;
  for (var i = ch, n = 0; i < s.length; i += 2, n++) {
    if (s[i].abs() < peak * 0.3) continue;
    if (n - last > rate * 50 ~/ 1000) out.add(n);
    last = n;
  }
  return out;
}

class Offsets {
  Offsets(Float32List pcm)
      : left = onsets(pcm, 0),
        right = onsets(pcm, 1) {
    for (final l in left) {
      if (right.isEmpty) break;
      final r = right.reduce((a, b) => (a - l).abs() <= (b - l).abs() ? a : b);
      if ((r - l).abs() < rate * 120 ~/ 1000) diffs.add(r - l);
    }
  }
  final List<int> left, right;
  final diffs = <int>[];
  int get worst =>
      diffs.isEmpty ? 1 << 30 : diffs.map((d) => d.abs()).reduce(max);
  double get medianMs =>
      (diffs.toList()..sort())[diffs.length ~/ 2] * 1000 / rate;
  @override
  String toString() => 'pairs=${diffs.length} left=${left.length} '
      'right=${right.length} worst=$worst samples '
      '(${(worst * 1000 / rate).toStringAsFixed(3)} ms)';
}

class Pair {
  Pair(AudioSource a, AudioSource b)
      : l = so.play(a, pan: -1, paused: true),
        r = so.play(b, pan: 1, paused: true) {
    group = so.createVoiceGroup();
    so.addVoicesToGroup(group, [l, r]);
  }
  final SoundHandle l, r;
  late final SoundHandle group;
  void resume() => so.setPause(group, false);
  void pause() => so.setPause(group, true);
  void seek(int ms, {int extraR = 0}) {
    unawaited(so.seek(l, dms(ms)));
    unawaited(so.seek(r, dms(ms + extraR)));
  }

  Future<void> close() async {
    await so.stop(l);
    await so.stop(r);
    so.destroyVoiceGroup(group);
  }
}

int cpuTicks() {
  final f = File('/proc/self/stat').readAsStringSync();
  final p = f.substring(f.lastIndexOf(')') + 2).split(' ');
  return int.parse(p[11]) + int.parse(p[12]);
}

int rssMb() => ProcessInfo.currentRss ~/ (1024 * 1024);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() async {
    dir = Directory('${(await getTemporaryDirectory()).path}/spike')
      ..createSync(recursive: true);
    await so.init();
    so.setGlobalVolume(0.05); // quiet; the capture is float
  });

  testWidgets('alignment', (tester) async {
    final wavA = await clickWav(dir, 'a.wav', 60000);
    final wavB = await clickWav(dir, 'b.wav', 60000);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-ar',
      '44100',
      '${dir.path}/a.m4a'
    ]);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-ar',
      '44100',
      '${dir.path}/b.m4a'
    ]);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'libmp3lame',
      '-b:a',
      '192k',
      '${dir.path}/a.mp3'
    ]);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-f',
      'adts',
      '${dir.path}/a.aac'
    ]);

    final a = await so.loadFile('${dir.path}/a.m4a', mode: LoadMode.disk);
    final b = await so.loadFile('${dir.path}/b.m4a', mode: LoadMode.disk);
    final rnd = Random(7);
    final failures = <String>[];
    void check(String name, bool ok, Object detail) {
      log('${ok ? "OK  " : "FAIL"} $name: $detail');
      if (!ok) failures.add(name);
    }

    // 6. control first
    var p = Pair(a, b)..seek(1000, extraR: 21);
    var o = Offsets(await capture(() async {
      p.resume();
      await wait(1500);
    }));
    await p.close();
    check(
        'control 21 ms seen',
        o.diffs.isNotEmpty && (o.medianMs.abs() - 21).abs() < 1,
        'median=${o.medianMs.toStringAsFixed(2)} ms $o');

    // 1. resumes with no seek: nothing re-aligns them
    p = Pair(a, b);
    o = Offsets(await capture(() async {
      for (var i = 0; i < 60; i++) {
        p.resume();
        await wait(350 + rnd.nextInt(60));
        p.pause();
        await wait(20 + rnd.nextInt(60));
      }
    }));
    await p.close();
    check('60 pause/resume', o.diffs.length >= 50 && o.worst <= 1, o);

    // 2. seeks
    p = Pair(a, b);
    o = Offsets(await capture(() async {
      for (var i = 0; i < 15; i++) {
        p.pause();
        p.seek(rnd.nextInt(50000));
        p.resume();
        await wait(500);
      }
    }));
    check('15 seeks while playing (pause, seek, resume)',
        o.diffs.length >= 15 && o.worst <= 1, o);

    // 3. mute
    p.pause();
    p.seek(5000);
    o = Offsets(await capture(() async {
      p.resume();
      await wait(500);
      so.setVolume(p.r, 0);
      await wait(1500);
      so.setVolume(p.r, 1);
      await wait(1000);
    }));
    check(
        'mute 1.5 s and back',
        o.diffs.length >= 4 && o.right.length < o.left.length && o.worst <= 1,
        o);
    await p.close();

    // 4. start delay of 1000 ms, paused twice before the entry
    late SoundHandle l, r;
    final delayed = await capture(() async {
      final t0 = so.getEngineTime() + dms(200);
      l = so.playScheduled(a, t0, pan: -1);
      r = so.playScheduled(b, t0 + dms(1000), pan: 1);
      final g = so.createVoiceGroup();
      so.addVoicesToGroup(g, [l, r]);
      await wait(500);
      so.setPause(g, true);
      await wait(700);
      so.setPause(g, false);
      await wait(200);
      so.setPause(g, true);
      await wait(300);
      so.setPause(g, false);
      await wait(1500);
      so.destroyVoiceGroup(g);
    });
    await so.stop(l);
    await so.stop(r);
    o = Offsets(delayed);
    final before = o.right.isEmpty
        ? -1
        : o.left.where((x) => x < o.right.first - 2000).length;
    check('entry 1000 ms late, 2 pauses before it', before == 4 && o.worst <= 2,
        'clicks before entry=$before (want 4) $o');

    // 8. the short track ends, then the song goes back
    final short = await clickWav(dir, 'short.wav', 600);
    final s = await so.loadFile(short, mode: LoadMode.disk);
    final h = so.play(s);
    await wait(1200);
    log('INFO handle valid after the track ended: ${so.getIsValidVoiceHandle(h)}');
    p = Pair(a, s)..seek(0);
    o = Offsets(await capture(() async {
      p.resume();
      await wait(900);
    }));
    check('ended track plays again with a new voice',
        o.diffs.isNotEmpty && o.worst <= 2, o);
    await p.close();

    // 5. formats against WAV
    final wav = await so.loadFile(wavA, mode: LoadMode.disk);
    for (final f in ['m4a', 'mp3', 'aac']) {
      final src = await so.loadFile('${dir.path}/a.$f', mode: LoadMode.disk);
      for (final at in [0, 30000]) {
        p = Pair(wav, src)..seek(at);
        o = Offsets(await capture(() async {
          p.resume();
          await wait(1500);
        }));
        await p.close();
        final m = o.diffs.isEmpty ? double.nan : o.medianMs;
        check('$f vs wav from ${at ~/ 1000}s', m.abs() < 5,
            'median=${m.toStringAsFixed(2)} ms, length=${so.getLength(src).inMilliseconds} ms');
      }
      await so.disposeSource(src);
    }

    // 9. together with just_audio
    final player = ja.AudioPlayer(handleInterruptions: false);
    await player.setFilePath(wavB);
    await player.setVolume(0.05);
    p = Pair(a, b);
    o = Offsets(await capture(() async {
      p.resume();
      unawaited(player.play());
      await wait(2000);
    }));
    check(
        'with a just_audio player running',
        o.worst <= 1 && player.position.inMilliseconds > 1000,
        'just_audio at ${player.position.inMilliseconds} ms $o');
    await player.dispose();
    await p.close();
    await so.disposeAllSources();
    expect(failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 4)));

  // Follow-up: after a seek to 30 s, M4A was 92.88 ms off WAV. Is it constant,
  // and does decoding to memory avoid it? 137 ms apart = two start delays.
  testWidgets('m4a seek', (tester) async {
    final wavA = await clickWav(dir, 'a.wav', 60000);
    final m4a = '${dir.path}/a.m4a';
    await ff(['-i', wavA, '-c:a', 'aac', '-b:a', '192k', '-ar', '44100', m4a]);
    final wav = await so.loadFile(wavA, mode: LoadMode.disk);
    for (final mode in LoadMode.values) {
      final src = await so.loadFile(m4a, mode: mode);
      final other = await so.loadFile(m4a, mode: mode);
      for (final at in [10, 50, 200, 1000, 5000, 12345, 30000, 47011]) {
        for (final (name, left, extra) in [
          ('wav', wav, 0),
          ('m4a+137', other, 137)
        ]) {
          final p = Pair(left, src)..seek(at, extraR: extra);
          final o = Offsets(await capture(() async {
            p.resume();
            await wait(800);
          }));
          await p.close();
          final m = o.diffs.isEmpty ? double.nan : o.medianMs;
          log('M4A ${mode.name} at $at ms vs $name: '
              '${m.toStringAsFixed(2)} ms (want ${extra == 0 ? 0 : '-137 or +113'})');
        }
      }
    }
    await so.disposeAllSources();
  }, timeout: const Timeout(Duration(minutes: 3)));

  // Is the M4A delay after a seek the disk decoder not being ready yet?
  // If so it shrinks when the seek is done some time before the resume.
  // Six more silent M4A voices seek too, like a real song with 8 tracks.
  testWidgets('seek settle', (tester) async {
    final wavA = await clickWav(dir, 'a.wav', 60000);
    final m4a = '${dir.path}/a.m4a';
    await ff(['-i', wavA, '-c:a', 'aac', '-b:a', '192k', '-ar', '44100', m4a]);
    final wav = await so.loadFile(wavA, mode: LoadMode.disk);
    final src = [
      for (var i = 0; i < 7; i++) await so.loadFile(m4a, mode: LoadMode.disk),
    ];
    final rnd = Random(3);
    for (final (name, left) in [('wav', wav), ('m4a', src[6])]) {
      for (final settle in [0, 50, 150, 300, 600]) {
        final p = Pair(left, src[0]);
        final others = [
          for (final s in src.sublist(1, 6))
            so.play(s, volume: 0, paused: true),
        ];
        so.addVoicesToGroup(p.group, others);
        final ms = <String>[];
        for (var i = 0; i < 6; i++) {
          final at = 2000 + rnd.nextInt(50000);
          p.pause();
          p.seek(at);
          for (final h in others) {
            unawaited(so.seek(h, dms(at)));
          }
          await wait(settle);
          final o = Offsets(await capture(() async {
            p.resume();
            await wait(700);
          }));
          ms.add(o.diffs.isEmpty ? 'none' : o.medianMs.toStringAsFixed(1));
        }
        for (final h in others) {
          await so.stop(h);
        }
        await p.close();
        log('SETTLE $settle ms, 7 voices, m4a vs $name: $ms');
      }
    }
    await so.disposeAllSources();
  }, timeout: const Timeout(Duration(minutes: 3)));

  // Way out for M4A: play a decoded 16-bit WAV copy. 8 voices, 40 seeks per
  // row, every seek checked. L = voice 0, R = one of the other seven by turns.
  testWidgets('wav copy', (tester) async {
    final wavA = await clickWav(dir, 'a.wav', 300000);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-ac',
      '2',
      '-ar',
      '44100',
      '${dir.path}/c.m4a'
    ]);
    await ff([
      '-i',
      wavA,
      '-c:a',
      'libmp3lame',
      '-b:a',
      '192k',
      '-ac',
      '2',
      '${dir.path}/c.mp3'
    ]);
    final w = Stopwatch()..start();
    await ff(
        ['-i', '${dir.path}/c.m4a', '-c:a', 'pcm_s16le', '${dir.path}/c.wav']);
    log('WAV copy of 5 min stereo: ${w.elapsedMilliseconds} ms, '
        '${File('${dir.path}/c.wav').lengthSync() ~/ 1000000} MB');
    final rnd = Random(5);
    for (final (ext, settle) in [('wav', 0), ('mp3', 0), ('m4a', 600)]) {
      final src = [
        for (var i = 0; i < 8; i++)
          await so.loadFile('${dir.path}/c.$ext', mode: LoadMode.disk),
      ];
      final hs = [for (final s in src) so.play(s, paused: true, volume: 0)];
      final g = so.createVoiceGroup();
      so.addVoicesToGroup(g, hs);
      so.setPan(hs[0], -1);
      so.setVolume(hs[0], 1);
      var bad = 0, none = 0, worst = 0;
      for (var i = 0; i < 40; i++) {
        final other = hs[1 + i % 7];
        final at = 2000 + rnd.nextInt(290000);
        so.setPause(g, true);
        so.setPan(other, 1);
        so.setVolume(other, 1);
        for (final h in hs) {
          unawaited(so.seek(h, dms(at)));
        }
        await wait(settle);
        final o = Offsets(await capture(() async {
          so.setPause(g, false);
          await wait(450);
        }));
        so.setVolume(other, 0);
        if (o.diffs.isEmpty) {
          none++;
        } else {
          worst = max(worst, o.worst);
          if (o.worst > 2) bad++;
        }
      }
      log('SEEK x40, 8 voices, $ext, settle $settle ms: apart=$bad '
          'unmeasured=$none worst=${(worst * 1000 / rate).toStringAsFixed(1)} ms');
      await so.disposeAllSources();
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  // Does the WAV copy start at the same point as the original, per format?
  // Then: 8 WAV copies stay together for 30 s, and real memory (PSS).
  testWidgets('copy fidelity and memory', (tester) async {
    int pssMb() {
      final line = File('/proc/self/smaps_rollup')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('Pss:'));
      return int.parse(RegExp(r'\d+').firstMatch(line)!.group(0)!) ~/ 1024;
    }

    final wavA = await clickWav(dir, 'a.wav', 60000);
    final wav = await so.loadFile(wavA, mode: LoadMode.disk);
    for (final (ext, args) in [
      ('m4a', ['-c:a', 'aac', '-b:a', '192k']),
      ('aac', ['-c:a', 'aac', '-b:a', '192k', '-f', 'adts']),
      ('mp3', ['-c:a', 'libmp3lame', '-b:a', '192k']),
    ]) {
      final enc = '${dir.path}/f.$ext';
      await ff(['-i', wavA, ...args, enc]);
      await ff(['-i', enc, '-c:a', 'pcm_s16le', '$enc.wav']);
      final src = await so.loadFile('$enc.wav', mode: LoadMode.disk);
      for (final at in [0, 30000]) {
        final p = Pair(wav, src)..seek(at);
        final o = Offsets(await capture(() async {
          p.resume();
          await wait(1200);
        }));
        await p.close();
        log('COPY $ext->wav vs original at $at ms: '
            '${o.diffs.isEmpty ? 'none' : o.medianMs.toStringAsFixed(2)} ms, '
            'length ${so.getLength(src).inMilliseconds} ms');
      }
    }
    await so.disposeAllSources();

    final long = await clickWav(dir, 'l.wav', 300000);
    final st = '${dir.path}/l_st.wav';
    await ff(['-i', long, '-ac', '2', '-c:a', 'pcm_s16le', st]);
    await wait(3000);
    var before = pssMb();
    final src = [
      for (var i = 0; i < 8; i++) await so.loadFile(st, mode: LoadMode.disk),
    ];
    final hs = [for (final s in src) so.play(s, paused: true, volume: 0)];
    so.setPan(hs[0], -1);
    so.setVolume(hs[0], 1);
    so.setPan(hs[7], 1);
    so.setVolume(hs[7], 1);
    final g = so.createVoiceGroup();
    so.addVoicesToGroup(g, hs);
    so.setPause(g, false);
    await wait(5000);
    log('MEMORY soloud 8 WAV: ${pssMb() - before} MB over $before MB');
    log('30 s of 8 WAV: ${Offsets(await capture(() => wait(30000)))}');
    await so.disposeAllSources();
    await wait(3000);

    before = pssMb();
    final engine = MultiTrackAudioEngine();
    await engine.loadSong(Song(id: 's', name: 's', author: 's', tracks: [
      for (var i = 0; i < 8; i++)
        SongTrack(id: '$i', filePath: st, naipe: Naipe.values[i % 4]),
    ]));
    for (var i = 0; i < 8; i++) {
      await engine.setTrackVolume('$i', 0.02);
    }
    await engine.playAt(DateTime.now());
    await wait(5000);
    log('MEMORY current engine 8 WAV: ${pssMb() - before} MB over $before MB');
    await engine.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('load: 8 tracks of 5 min', (tester) async {
    final src = '${dir.path}/long0.m4a';
    await ff([
      '-f', 'lavfi', '-i', 'anoisesrc=d=300:c=pink:r=44100:a=0.3', //
      '-c:a', 'aac', '-b:a', '192k', '-ac', '2', '-ar', '44100', src,
    ]);
    await ff(['-i', src, '-c:a', 'copy', '-f', 'adts', '${dir.path}/long.aac']);
    for (var i = 1; i < 8; i++) {
      File(src).copySync('${dir.path}/long$i.m4a');
    }
    final paths = [for (var i = 0; i < 8; i++) '${dir.path}/long$i.m4a'];

    Future<void> measure(String name, int rss0, int loadMs) async {
      await wait(1000);
      final t0 = cpuTicks();
      await wait(8000);
      log('$name: load=$loadMs ms, app memory +${rssMb() - rss0} MB, '
          'app CPU ${((cpuTicks() - t0) / 8).toStringAsFixed(1)}% of one core');
    }

    var rss = rssMb();
    var w = Stopwatch()..start();
    final sources = await Future.wait(
        [for (final p in paths) so.loadFile(p, mode: LoadMode.disk)]);
    final hs = [for (final s in sources) so.play(s, paused: true)];
    final load = w.elapsedMilliseconds;
    final g = so.createVoiceGroup();
    so.addVoicesToGroup(g, hs);
    so.setPause(g, false);
    await measure('soloud 8xM4A disk', rss, load);
    final pos = [for (final h in hs) so.getPosition(h).inMilliseconds];
    log('positions after ~9 s: $pos');
    w = Stopwatch()..start();
    so.setPause(g, true);
    for (final h in hs) {
      unawaited(so.seek(h, dms(240000)));
    }
    so.setPause(g, false);
    log('seek of 8 tracks to 4:00 blocked ${w.elapsedMilliseconds} ms');
    await wait(500);
    log('positions after seek: '
        '${[for (final h in hs) so.getPosition(h).inMilliseconds]}');
    await so.disposeAllSources();
    await wait(1000);

    rss = rssMb();
    w = Stopwatch()..start();
    final raw = await so.loadFile('${dir.path}/long.aac', mode: LoadMode.disk);
    log('soloud 1x raw AAC 5 min: load=${w.elapsedMilliseconds} ms, '
        'app memory +${rssMb() - rss} MB');
    await so.disposeSource(raw);
    await wait(1000);

    rss = rssMb();
    final engine = MultiTrackAudioEngine();
    w = Stopwatch()..start();
    await engine.loadSong(Song(id: 's', name: 's', author: 's', tracks: [
      for (final (i, p) in paths.indexed)
        SongTrack(id: '$i', filePath: p, naipe: Naipe.values[i % 4]),
    ]));
    final jaLoad = w.elapsedMilliseconds;
    for (var i = 0; i < 8; i++) {
      await engine.setTrackVolume('$i', 0.02);
    }
    await engine.playAt(DateTime.now());
    await measure('current engine 8xM4A', rss, jaLoad);
    await engine.dispose();
    expect(pos.toSet(), hasLength(1));
    expect(pos.first, greaterThan(8000));
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('background', (tester) async {
    final audio = await bootstrapBackgroundAudio();
    log('audio_service: ${audio.remote.runtimeType}');
    final wavA = await clickWav(dir, 'bg.wav', 120000);
    final s = await so.loadFile(wavA, mode: LoadMode.disk);
    final h = so.play(s);
    audio.remote.publish(const NowPlaying(
        title: 'Teste',
        subtitle: 'Spike',
        durationMs: 120000,
        positionMs: 0,
        playing: true));
    log('BACKGROUND_READY'); // the host sends HOME, then turns the screen off
    final clock = Stopwatch()..start();
    var worstGap = 0;
    for (var i = 0; i < 9; i++) {
      await wait(5000);
      final gap =
          (clock.elapsedMilliseconds - so.getPosition(h).inMilliseconds).abs();
      worstGap = max(worstGap, gap);
      log('t=${clock.elapsedMilliseconds} ms position='
          '${so.getPosition(h).inMilliseconds} ms');
    }
    audio.remote.clear();
    log('background worst gap $worstGap ms');
    expect(worstGap, lessThan(500));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
