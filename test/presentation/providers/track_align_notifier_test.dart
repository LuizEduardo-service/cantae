import 'dart:async';

import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/custom_naipe.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/repositories/song_repository.dart';
import 'package:cantae/presentation/providers/audio_playback_engine_provider.dart';
import 'package:cantae/presentation/providers/song_detail_providers.dart';
import 'package:cantae/presentation/providers/song_repository_provider.dart';
import 'package:cantae/presentation/providers/track_align_notifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAudioPlaybackEngine implements AudioPlaybackEngine {
  Song? loadedSong;
  bool throwOnLoad = false;
  int? durationMsValue;
  final List<String> playAtCalls = [];
  final List<int> seekAllToCalls = [];
  bool stopped = false;
  bool paused = false;
  final Map<String, bool> mutedCalls = {};
  final Map<String, bool> soloCalls = {};
  final Map<String, int> startDelayCalls = {};
  final _positionController = StreamController<int>.broadcast();

  void emitPosition(int ms) => _positionController.add(ms);
  bool get hasPositionListener => _positionController.hasListener;

  @override
  Future<void> loadSong(Song song) async {
    if (throwOnLoad) throw Exception('load failed');
    loadedSong = song;
  }

  @override
  Future<void> playAt(DateTime scheduledStart) async {
    playAtCalls.add(scheduledStart.toIso8601String());
  }

  @override
  Future<void> pause() async {
    paused = true;
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }

  @override
  Future<void> seekAllTo(int timelineMs) async {
    seekAllToCalls.add(timelineMs);
  }

  @override
  Future<void> setTrackMuted(String trackId, bool muted) async {
    mutedCalls[trackId] = muted;
  }

  @override
  Future<void> setTrackSolo(String trackId, bool solo) async {
    soloCalls[trackId] = solo;
  }

  @override
  Future<void> setTrackVolume(String trackId, double volume) async {}

  @override
  Future<void> addTrack(SongTrack track, {bool exemptFromSolo = false}) async {}

  @override
  Future<void> setDucked(bool ducked) async {}

  @override
  Future<void> removeTrack(String trackId) async {}

  @override
  Future<void> setTrackStartDelayMs(String trackId, int startDelayMs) async {
    startDelayCalls[trackId] = startDelayMs;
  }

  @override
  int? get durationMs => durationMsValue;

  final Map<String, int> trackDurations = {};

  @override
  int? trackDurationMs(String trackId) => trackDurations[trackId];

  @override
  Stream<int> get positionMs => _positionController.stream;
}

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository({required this.initialSong, this.saveResult});

  Song? initialSong;
  Result<Unit, StorageFailure>? saveResult;
  Song? savedSong;

  @override
  Future<Result<Song, Failure>> getById(String id) async {
    final song = initialSong;
    if (song == null) {
      return Result.failure(NotFoundFailure(code: 'song_not_found'));
    }
    return Result.success(song);
  }

  @override
  Future<Result<Unit, StorageFailure>> save(Song song) async {
    savedSong = song;
    return saveResult ?? const Result.success(Unit());
  }

  @override
  Future<Result<List<Song>, StorageFailure>> getAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<Unit, StorageFailure>> deleteAll() =>
      throw UnimplementedError();

  @override
  Future<Result<Unit, Failure>> markRehearsed(String id, DateTime at) =>
      throw UnimplementedError();
}

Song _songWith({int sopranoDelayMs = 0}) => Song(
      id: 'song-1',
      name: 'Ave Maria',
      author: 'Caccini',
      tracks: [
        SongTrack(
          id: 'soprano',
          filePath: '/tmp/soprano.mp3',
          naipe: Naipe.soprano,
          startDelayMs: sopranoDelayMs,
        ),
        const SongTrack(
          id: 'contralto',
          filePath: '/tmp/contralto.mp3',
          naipe: Naipe.contralto,
        ),
      ],
    );

({
  ProviderContainer container,
  _FakeAudioPlaybackEngine engine,
  _FakeSongRepository repo
}) _setUp({
  Song? initialSong,
  bool songNotFound = false,
  Result<Unit, StorageFailure>? saveResult,
}) {
  final engine = _FakeAudioPlaybackEngine();
  final repo = _FakeSongRepository(
    initialSong: songNotFound ? null : (initialSong ?? _songWith()),
    saveResult: saveResult,
  );
  final container = ProviderContainer(
    overrides: [
      audioPlaybackEngineProvider.overrideWithValue(engine),
      songRepositoryProvider.overrideWithValue(repo),
    ],
  );
  return (container: container, engine: engine, repo: repo);
}

/// `trackAlignProvider` is `autoDispose` (so a loop test stops when the
/// real screen unmounts) — a bare `container.read` would tear it right back
/// down with no listener attached. `container.listen` pins it alive for the
/// container's lifetime, same as the real screen's `ref.watch` would.
/// Constructs the notifier, waits for `songByIdProvider` to resolve, then
/// flushes the microtask queue a few more times so
/// `TrackAlignNotifier._onSongLoaded`'s own `await engine.loadSong(...)`
/// tail has a chance to complete too.
Future<void> _settle(ProviderContainer container, String id) async {
  container.listen(trackAlignProvider(id), (_, __) {});
  await container.read(songByIdProvider(id).future);
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('TrackAlignNotifier states', () {
    test('noTracks when the song has no tracks', () async {
      final setup = _setUp(
        initialSong: const Song(id: 's', name: 'N', author: 'A'),
      );
      addTearDown(setup.container.dispose);

      await _settle(setup.container, 's');
      final state = setup.container.read(trackAlignProvider('s'));

      expect(state.status, TrackAlignStatus.noTracks);
    });

    test('notFound when the repository returns NotFoundFailure', () async {
      final setup = _setUp(songNotFound: true);
      addTearDown(setup.container.dispose);

      await _settle(setup.container, 'missing');
      final state = setup.container.read(trackAlignProvider('missing'));

      expect(state.status, TrackAlignStatus.notFound);
    });

    test('error when the engine fails to load', () async {
      final setup = _setUp();
      setup.engine.throwOnLoad = true;
      addTearDown(setup.container.dispose);

      await _settle(setup.container, 'song-1');
      final state = setup.container.read(trackAlignProvider('song-1'));

      expect(state.status, TrackAlignStatus.error);
    });

    test('loaded once the song and engine resolve successfully', () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);

      await _settle(setup.container, 'song-1');
      final state = setup.container.read(trackAlignProvider('song-1'));

      expect(state.status, TrackAlignStatus.loaded);
      expect(setup.engine.loadedSong?.id, 'song-1');
    });
  });

  group('setOffset', () {
    test('a valid edit updates the draft and marks unsaved', () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');

      await notifier.setOffset('soprano', 1500);

      final state = setup.container.read(trackAlignProvider('song-1'));
      expect(state.startDelayMsByTrackId['soprano'], 1500);
      expect(state.hasUnsavedChanges, isTrue);
      expect(setup.engine.startDelayCalls['soprano'], 1500);
    });

    test('a negative value is rejected, keeping the last valid value',
        () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');

      await notifier.setOffset('soprano', -10);

      final state = setup.container.read(trackAlignProvider('song-1'));
      expect(state.startDelayMsByTrackId['soprano'], 0);
      expect(state.hasUnsavedChanges, isFalse);
    });
  });

  group('mute', () {
    test('setMuted calls engine.setTrackMuted and updates visual state',
        () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');

      await notifier.setMuted('soprano', true);

      expect(setup.engine.mutedCalls['soprano'], isTrue);
      expect(
        setup.container
            .read(trackAlignProvider('song-1'))
            .mutedByTrackId['soprano'],
        isTrue,
      );
    });

    // Failure modes (LST-09, 11): muting one track touches another's state
    // or engine flag; the engine still gets a solo call.
    test('muting one track changes only that track, never solo (LST-11)',
        () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      TrackAlignState state() =>
          setup.container.read(trackAlignProvider('song-1'));

      await notifier.setMuted('soprano', true);
      expect(setup.engine.mutedCalls, {'soprano': true});
      expect(state().mutedByTrackId, {'soprano': true, 'contralto': false});

      await notifier.setMuted('contralto', true);
      expect(setup.engine.mutedCalls, {'soprano': true, 'contralto': true});
      expect(state().mutedByTrackId, {'soprano': true, 'contralto': true});

      await notifier.setMuted('soprano', false);
      expect(state().mutedByTrackId, {'soprano': false, 'contralto': true});
      expect(setup.engine.soloCalls, isEmpty);
    });
  });

  // Edge case (spec): with every track muted the loop keeps running in
  // silence. Failure mode: muting the last track stops or pauses the test,
  // or freezes the position.
  test('every track muted: the loop keeps running and the position moves',
      () async {
    final setup = _setUp();
    setup.engine.durationMsValue = 10000;
    addTearDown(setup.container.dispose);
    final notifier =
        setup.container.read(trackAlignProvider('song-1').notifier);
    await _settle(setup.container, 'song-1');
    notifier.setLoopEnd(4000);
    await notifier.toggleTest();

    await notifier.setMuted('soprano', true);
    await notifier.setMuted('contralto', true);
    setup.engine.emitPosition(1500);
    await Future<void>.delayed(Duration.zero);

    expect(setup.container.read(trackAlignProvider('song-1')).testing, isTrue);
    expect(setup.engine.stopped, isFalse);
    expect(setup.engine.paused, isFalse);
    expect(notifier.position.value, 1500);
  });

  group('loop region + test', () {
    test('rejects end <= start, keeping the last valid value', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');

      expect(notifier.setLoopEnd(0), isFalse);

      expect(
          setup.container.read(trackAlignProvider('song-1')).loopEndMs, 2000);
    });

    test('an end past the song end becomes the song end (TCF-23)', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 5000;
      addTearDown(setup.container.dispose);
      await _settle(setup.container, 'song-1');

      expect(
          setup.container
              .read(trackAlignProvider('song-1').notifier)
              .setLoopEnd(6000),
          isTrue);

      expect(
          setup.container.read(trackAlignProvider('song-1')).loopEndMs, 5000);
    });

    for (final (duration, end) in [(40000, 32000), (31000, 31000)]) {
      test(
          'a start past the end pushes the end, song of $duration ms '
          '(TCF-22)', () async {
        final setup = _setUp();
        setup.engine.durationMsValue = duration;
        addTearDown(setup.container.dispose);
        await _settle(setup.container, 'song-1');

        setup.container
            .read(trackAlignProvider('song-1').notifier)
            .setLoopStart(30000);

        final state = setup.container.read(trackAlignProvider('song-1'));
        expect((state.loopStartMs, state.loopEndMs), (30000, end));
      });
    }

    test('a start at or past the song end is refused (TCF-22)', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 5000;
      addTearDown(setup.container.dispose);
      await _settle(setup.container, 'song-1');

      expect(
          setup.container
              .read(trackAlignProvider('song-1').notifier)
              .setLoopStart(5000),
          isFalse);

      final state = setup.container.read(trackAlignProvider('song-1'));
      expect((state.loopStartMs, state.loopEndMs), (0, 2000));
    });

    test(
        'toggleTest seeks to start and plays, then stop cancels the subscription',
        () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      notifier.setLoopStart(0);
      notifier.setLoopEnd(2000);

      await notifier.toggleTest();

      expect(setup.engine.seekAllToCalls, contains(0));
      expect(setup.engine.playAtCalls, isNotEmpty);
      expect(
          setup.container.read(trackAlignProvider('song-1')).testing, isTrue);

      await notifier.toggleTest();

      expect(setup.engine.stopped, isTrue);
      expect(
          setup.container.read(trackAlignProvider('song-1')).testing, isFalse);
    });

    test('reaching the loop end repositions to the loop start', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      notifier.setLoopStart(500);
      notifier.setLoopEnd(2000);

      await notifier.toggleTest();
      setup.engine.emitPosition(2500);
      await Future<void>.delayed(Duration.zero);

      expect(setup.engine.seekAllToCalls.last, 500);
    });
  });

  group('save', () {
    test(
        'calls SongRepository.save with the rebuilt song; success invalidates '
        'songsProvider and clears unsaved', () async {
      final setup = _setUp();
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      await notifier.setOffset('soprano', 1500);

      await notifier.save();

      final savedTrack =
          setup.repo.savedSong!.tracks.firstWhere((t) => t.id == 'soprano');
      expect(savedTrack.startDelayMs, 1500);
      final state = setup.container.read(trackAlignProvider('song-1'));
      expect(state.hasUnsavedChanges, isFalse);
      expect(state.saveError, isNull);
    });

    // Regression: saving rebuilt each track with only id, file, naipe,
    // delay and playback, dropping the division (DIV-11), the extra naipe,
    // the file name and the size.
    test('saving keeps every other field of each track', () async {
      final setup = _setUp(
        initialSong: const Song(
          id: 'song-1',
          name: 'Ave Maria',
          author: 'Arcadelt',
          tracks: [
            SongTrack(
              id: 'soprano',
              filePath: '/tmp/s2.mp3',
              naipe: Naipe.soprano,
              division: 2,
              fileName: 'soprano2.mp3',
              fileSizeBytes: 2048,
            ),
            SongTrack(
              id: 'solista',
              filePath: '/tmp/sol.mp3',
              naipe: Naipe.custom,
              customNaipe: CustomNaipe(id: 'n-sol', name: 'Solista'),
            ),
          ],
        ),
      );
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      await notifier.setOffset('soprano', 1500);

      await notifier.save();

      final saved = setup.repo.savedSong!.tracks;
      final soprano = saved.firstWhere((t) => t.id == 'soprano');
      expect(soprano.startDelayMs, 1500);
      expect(soprano.division, 2);
      expect(soprano.fileName, 'soprano2.mp3');
      expect(soprano.fileSizeBytes, 2048);
      expect(saved.firstWhere((t) => t.id == 'solista').customNaipe?.name,
          'Solista');
    });

    test('failure keeps the state and exposes an error', () async {
      final setup = _setUp(
        saveResult: Result.failure(StorageFailure(code: 'save_failed')),
      );
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      await notifier.setOffset('soprano', 1500);

      await notifier.save();

      final state = setup.container.read(trackAlignProvider('song-1'));
      expect(state.hasUnsavedChanges, isTrue);
      expect(state.saveError, isNotNull);
    });
  });

  group('hasUnsavedChanges', () {
    test('mute/loop edits never set hasUnsavedChanges', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');

      await notifier.setMuted('soprano', true);
      notifier.setLoopStart(100);
      notifier.setLoopEnd(2000);

      expect(
        setup.container.read(trackAlignProvider('song-1')).hasUnsavedChanges,
        isFalse,
      );
    });
  });

  // Position failure modes (ALT-07, 08, 18, 20): the clock never leaves 0
  // or ignores the Início while idle; engine ticks never reach it; it
  // freezes on the last tick after stopping; late ticks after stop move it;
  // each tick rebuilds the whole state; the listenable outlives the screen;
  // the per-track durations never reach the state.
  group('position', () {
    Future<
        ({
          TrackAlignNotifier notifier,
          _FakeAudioPlaybackEngine engine,
          ProviderContainer container
        })> loaded() async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      setup.engine.trackDurations
        ..['soprano'] = 9000
        ..['contralto'] = 8800;
      addTearDown(setup.container.dispose);
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await _settle(setup.container, 'song-1');
      return (
        notifier: notifier,
        engine: setup.engine,
        container: setup.container
      );
    }

    test('is the Início while idle and follows a new Início (ALT-07)',
        () async {
      final s = await loaded();
      expect(s.notifier.position.value, 0);

      s.notifier.setLoopEnd(4000);
      s.notifier.setLoopStart(1500);
      expect(s.notifier.position.value, 1500);

      s.notifier.setLoopStart(-1);
      expect(s.notifier.position.value, 1500);
    });

    test('follows the engine ticks while testing', () async {
      final s = await loaded();
      s.notifier.setLoopEnd(4000);
      await s.notifier.toggleTest();

      s.engine.emitPosition(1234);
      await Future<void>.delayed(Duration.zero);
      expect(s.notifier.position.value, 1234);
    });

    test('goes back to the Início on stop and ignores late ticks (ALT-08)',
        () async {
      final s = await loaded();
      s.notifier.setLoopEnd(4000);
      s.notifier.setLoopStart(500);
      await s.notifier.toggleTest();
      s.engine.emitPosition(2100);
      await Future<void>.delayed(Duration.zero);

      await s.notifier.toggleTest();
      expect(s.notifier.position.value, 500);

      s.engine.emitPosition(3000);
      await Future<void>.delayed(Duration.zero);
      expect(s.notifier.position.value, 500);
    });

    test('a tick never changes the state (ALT-18)', () async {
      final s = await loaded();
      s.notifier.setLoopEnd(4000);
      await s.notifier.toggleTest();
      var changes = 0;
      s.container.listen(trackAlignProvider('song-1'), (_, __) => changes++);

      for (var ms = 100; ms <= 1000; ms += 100) {
        s.engine.emitPosition(ms);
      }
      await Future<void>.delayed(Duration.zero);

      expect(changes, 0);
      expect(s.notifier.position.value, 1000);
    });

    test('the state carries each track\'s file duration (ALT-05)', () async {
      final s = await loaded();
      expect(
        s.container.read(trackAlignProvider('song-1')).trackDurationMsByTrackId,
        {'soprano': 9000, 'contralto': 8800},
      );
    });

    test('is disposed with the notifier (ALT-20)', () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      final subscription =
          setup.container.listen(trackAlignProvider('song-1'), (_, __) {});
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await setup.container.read(songByIdProvider('song-1').future);
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final position = notifier.position as ChangeNotifier;
      notifier.setLoopEnd(4000);
      await notifier.toggleTest();
      expect(setup.engine.hasPositionListener, isTrue);

      subscription.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      setup.container.dispose();

      expect(setup.engine.hasPositionListener, isFalse);
      expect(() => position.addListener(() {}), throwsFlutterError);
    });
  });

  group('autoDispose', () {
    test('stops playback once nothing is watching the provider anymore',
        () async {
      final setup = _setUp();
      setup.engine.durationMsValue = 10000;
      addTearDown(setup.container.dispose);
      final subscription =
          setup.container.listen(trackAlignProvider('song-1'), (_, __) {});
      final notifier =
          setup.container.read(trackAlignProvider('song-1').notifier);
      await setup.container.read(songByIdProvider('song-1').future);
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      notifier.setLoopStart(0);
      notifier.setLoopEnd(2000);
      await notifier.toggleTest();
      expect(
          setup.container.read(trackAlignProvider('song-1')).testing, isTrue);

      subscription.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(setup.engine.stopped, isTrue);
    });
  });
}
