import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/library/track_file_importer.dart' show sha256OfFile;
import 'package:cantae/data/rehearsal_room/playback_applier.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/rehearsal_room/room_click_track.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_sender.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/entities/song_track.dart';
import 'package:cantae/domain/rehearsal_room/clock_offset_estimator.dart';
import 'package:cantae/domain/rehearsal_room/connection_quality_tracker.dart';
import 'package:cantae/domain/rehearsal_room/room_access_rules.dart';
import 'package:cantae/domain/rehearsal_room/room_idle_clock.dart';
import 'package:cantae/domain/rehearsal_room/room_failure.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_authority.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:cantae/domain/session/room_session_state_machine.dart';
import 'package:path/path.dart' as p;

/// Where one person stands with the room's song, as the master sees it.
enum PersonStatus { loading, ready, failed, offline }

/// One person in the master's room (a `ParticipantRow`).
final class RehearsalPerson {
  final ParticipantId id;
  final String name;
  final PersonStatus status;

  /// The naipe the person chose for the current song, if any (REH-34).
  final NaipeKey? naipe;

  /// Estimated one-way latency from the last probe, in ms (REH-42).
  final int? latencyMs;

  /// Latency over 150 ms or 3 probes unanswered in a row (REH-43/44).
  final bool weak;

  /// The approved room role and, for a Visitante, its audio (VIS-13).
  final MemberRole role;
  final AudioAccess audio;

  const RehearsalPerson({
    required this.id,
    required this.name,
    required this.status,
    this.naipe,
    this.latencyMs,
    this.weak = false,
    this.role = MemberRole.singer,
    this.audio = AudioAccess.none,
  });
}

/// What the master's room screen shows.
final class RehearsalHostView {
  /// The room's song, or none yet (REH-11).
  final Song? song;

  /// This device loaded the song (REH-16/17).
  final bool localReady;

  /// A track of the song does not open on this device (REH-70).
  final bool localLoadFailed;

  /// The room state in this device's clock.
  final RoomPlaybackState state;

  /// The loaded song's length, 0 while none is loaded; with [state] it
  /// gives the position (`state.positionAt(now, durationMs)`).
  final int durationMs;
  final List<RehearsalPerson> people;

  /// The loop start the master marked, kept on this device until the end
  /// is marked (CTL-01); `null` when none is marked.
  final int? pendingLoopStartMs;

  /// The song has a tempo but its click could not be prepared here
  /// (CTL-19): the voices play without it.
  final bool clickFailed;

  /// 25 min without activity: "A sala fecha em 5 min sem atividade"
  /// (CTL-27).
  final bool closingSoon;

  /// The room closed itself after 30 min without activity (CTL-29).
  final bool endedForInactivity;

  /// The name of the person the room is being passed to: the controls are
  /// locked, "Passando o mestre para Pedro…" (CTL-38); `null` otherwise.
  final String? handingOverTo;

  const RehearsalHostView({
    required this.song,
    required this.localReady,
    required this.localLoadFailed,
    required this.state,
    required this.durationMs,
    required this.people,
    this.pendingLoopStartMs,
    this.clickFailed = false,
    this.closingSoon = false,
    this.endedForInactivity = false,
    this.handingOverTo,
  });

  /// "N de M prontos": the master counts when its own device is ready;
  /// Visitantes are not counted (VIS-14).
  int get readyCount =>
      (localReady ? 1 : 0) +
      _singers.where((p) => p.status == PersonStatus.ready).length;

  /// Cantores connected plus the master (REH-07, VIS-14). "Na sala" counts
  /// everyone in [people] (VIS-15).
  int get totalCount =>
      1 + _singers.where((p) => p.status != PersonStatus.offline).length;

  Iterable<RehearsalPerson> get _singers =>
      people.where((p) => p.role == MemberRole.singer);
}

/// A finished "Passar mestre" (CTL-34/36): what the old master needs to
/// stay in the room as a singer of the new master.
final class HostHandover {
  const HostHandover({
    required this.roomId,
    required this.newMasterId,
    required this.newMasterName,
    required this.generation,
    required this.formerMasterKey,
    required this.song,
    required this.manifest,
    required this.state,
    required this.clickFailed,
  });

  final RoomId roomId;
  final ParticipantId newMasterId;
  final String newMasterName;
  final int generation;

  /// The old master's one-time key for its return.
  final Uint8List formerMasterKey;
  final Song? song;
  final RoomSongManifest? manifest;

  /// The room state in this device's clock.
  final RoomPlaybackState state;
  final bool clickFailed;
}

typedef _AdoptedRoom = ({
  Song? song,
  RoomSongManifest? manifest,
  RoomPlaybackState state,
  List<HandoverPerson> people,
  bool clickFailed,
});

/// A handover waiting for the chosen person's answer.
class _PendingHandover {
  _PendingHandover(this.to, this.name);

  final ParticipantId to;
  final String name;
  final accepted = Completer<bool>();

  void answer(bool yes) {
    if (!accepted.isCompleted) accepted.complete(yes);
  }
}

class _Person {
  _Person(this.name);

  final String name;
  PersonStatus status = PersonStatus.loading;
  NaipeKey? naipe;
  MemberRole role = MemberRole.singer;
  AudioAccess audio = AudioAccess.none;

  /// A Visitante without audio sends no "ready" yet follows the room
  /// (VIS-20): it gets the state like a ready person.
  bool get getsState =>
      status == PersonStatus.ready ||
      (role == MemberRole.visitor && audio != AudioAccess.granted);
  final clock = ClockOffsetEstimator();
  final quality = ConnectionQualityTracker();

  /// Track sends for this person run one after the other.
  Future<void> sends = Future.value();

  /// A playing state waits for the first clock sample (or its miss), so it
  /// never goes out unshifted when a sample is about to arrive.
  bool stateDue = false;
}

/// The master's side of the rehearsal room (design "RehearsalHost"): sends
/// the song to every person, answers their track requests, follows who is
/// ready, plays the room for everyone (in each person's clock) and probes
/// each connection.
class RehearsalHost {
  /// Every connected person is probed this often (REH-42).
  static const defaultProbeInterval = Duration(seconds: 2);

  /// A probe with no reply by then counts as a miss (design, REH-42/43).
  static const defaultProbeTimeout = Duration(seconds: 1);

  RehearsalHost({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileSender sender,
    ClickTrackBuilder? clickBuilder,
    int Function()? nowMs,
    Future<String> Function(String path) hashFile = sha256OfFile,
    Duration probeInterval = defaultProbeInterval,
    Duration probeTimeout = defaultProbeTimeout,
    Duration handoverTimeout = RoomSessionStateMachine.handshakeTtl,
  }) : this._(
          controller: controller,
          engine: engine,
          sender: sender,
          clickBuilder: clickBuilder,
          nowMs: nowMs,
          hashFile: hashFile,
          probeInterval: probeInterval,
          probeTimeout: probeTimeout,
          handoverTimeout: handoverTimeout,
        );

  /// The new master after "Passar mestre" (CTL-34, CTL-48): the room
  /// continues here with [song] already loaded on [engine], the same
  /// [manifest], [state] (in this device's clock, revision kept) and
  /// [people] (everyone else, the old master included) listed "sem rede"
  /// until they return. The engine is not touched (AD-018) and the
  /// inactivity time starts at zero. A room with no song ([song] and
  /// [manifest] `null`) keeps its revisions all the same (CTL-31).
  RehearsalHost.adopt({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileSender sender,
    required Song? song,
    required RoomSongManifest? manifest,
    required RoomPlaybackState state,
    required List<HandoverPerson> people,
    bool clickFailed = false,
    ClickTrackBuilder? clickBuilder,
    int Function()? nowMs,
    Future<String> Function(String path) hashFile = sha256OfFile,
    Duration probeInterval = defaultProbeInterval,
    Duration probeTimeout = defaultProbeTimeout,
    Duration handoverTimeout = RoomSessionStateMachine.handshakeTtl,
  }) : this._(
          controller: controller,
          engine: engine,
          sender: sender,
          clickBuilder: clickBuilder,
          nowMs: nowMs,
          hashFile: hashFile,
          probeInterval: probeInterval,
          probeTimeout: probeTimeout,
          handoverTimeout: handoverTimeout,
          adopted: (
            song: song,
            manifest: manifest,
            state: state,
            people: people,
            clickFailed: clickFailed,
          ),
        );

  RehearsalHost._({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileSender sender,
    required ClickTrackBuilder? clickBuilder,
    required int Function()? nowMs,
    required Future<String> Function(String path) hashFile,
    required Duration probeInterval,
    required Duration probeTimeout,
    required Duration handoverTimeout,
    _AdoptedRoom? adopted,
  })  : _controller = controller,
        _engine = engine,
        _sender = sender,
        _clickBuilder = clickBuilder,
        _nowMs = nowMs ?? _systemNowMs,
        _hashFile = hashFile,
        _probeTimeout = probeTimeout,
        _handoverTimeout = handoverTimeout,
        _authority = RoomPlaybackAuthority(
          initial: adopted?.state ?? const RoomPlaybackState(),
        ) {
    _applier = PlaybackApplier(engine: engine, nowMs: _nowMs);
    if (adopted != null) _adopt(adopted);
    _subscriptions
      ..add(controller.snapshots.listen(_onSnapshot))
      ..add(controller.applicationMessages.listen(_onMessage))
      ..add(_applier.finished.listen((_) => _onSongFinished()));
    final snapshot = controller.currentSnapshot;
    if (snapshot != null) _onSnapshot(snapshot);
    _idle = RoomIdleClock(_nowMs());
    _probeTimer = Timer.periodic(probeInterval, (_) {
      _probeAll();
      _checkIdle();
    });
  }

  static int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

  void _adopt(_AdoptedRoom room) {
    _song = room.song;
    _manifest = room.manifest;
    _localReady = room.song != null;
    _clickFailed = room.clickFailed;
    for (final person in room.people) {
      _people[ParticipantId(person.deviceId)] = _Person(person.name)
        ..naipe = person.naipe
        ..status = PersonStatus.offline
        ..role = person.memberRole
        // A pending request does not travel (VIS-52).
        ..audio = person.audioGranted ? AudioAccess.granted : AudioAccess.none;
    }
    unawaited(_applier.adopt(room.state));
  }

  final RoomSessionController _controller;
  final AudioPlaybackEngine _engine;
  final ChunkedFileSender _sender;

  /// Builds the room click when the song loads; `null` loads no click.
  final ClickTrackBuilder? _clickBuilder;
  final int Function() _nowMs;
  final Future<String> Function(String path) _hashFile;
  final Duration _probeTimeout;
  final Duration _handoverTimeout;
  late final Timer _probeTimer;
  late final RoomIdleClock _idle;
  bool _closingSoon = false;
  bool _endedForInactivity = false;
  late final PlaybackApplier _applier;
  final RoomPlaybackAuthority _authority;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _views = StreamController<RehearsalHostView>.broadcast();
  final _departures = StreamController<String>.broadcast();
  final _audioRequests = StreamController<String>.broadcast();
  final _handovers = StreamController<HostHandover>.broadcast();

  _PendingHandover? _handover;

  /// The room went to another master: this host answers nothing more.
  bool _handedOver = false;

  final _people = <ParticipantId, _Person>{};

  /// People with a connection open now; a person entering this set gets
  /// the song data (REH-01).
  final _connected = <ParticipantId>{};

  /// Hash per track file, so a song chosen again is not hashed again.
  final _hashes = <String, String>{};

  Song? _song;
  RoomSongManifest? _manifest;
  bool _localReady = false;
  bool _localLoadFailed = false;
  bool _clickFailed = false;
  int? _pendingLoopStartMs;

  /// Probes waiting for their answer, by probe id.
  final _probes = <int, ({ParticipantId to, int t0, Timer timeout})>{};
  int _nextProbeId = 0;

  Stream<RehearsalHostView> get view => _views.stream;

  /// The name of each person who left on purpose ("<nome> saiu da sala.",
  /// REH-57).
  Stream<String> get departures => _departures.stream;

  /// The name of each Visitante who asked for audio ("<nome> pediu
  /// áudio.", VIS-31); a repeated request is not here (VIS-43).
  Stream<String> get audioRequests => _audioRequests.stream;

  /// Fires once when the room went to another master (CTL-34/36).
  Stream<HostHandover> get handovers => _handovers.stream;

  RehearsalHostView get current => RehearsalHostView(
        song: _song,
        localReady: _localReady,
        localLoadFailed: _localLoadFailed,
        state: _authority.state,
        durationMs: _localReady ? _engine.durationMs ?? 0 : 0,
        people: [
          for (final entry in _people.entries)
            RehearsalPerson(
              id: entry.key,
              name: entry.value.name,
              status: entry.value.status,
              naipe: entry.value.naipe,
              latencyMs: entry.value.clock.latencyMs,
              weak: entry.value.quality.weak,
              role: entry.value.role,
              audio: entry.value.audio,
            ),
        ],
        pendingLoopStartMs: _pendingLoopStartMs,
        clickFailed: _clickFailed,
        closingSoon: _closingSoon,
        endedForInactivity: _endedForInactivity,
        handingOverTo: _handover?.name,
      );

  /// Picks the room's song (REH-11/14): only while stopped or paused.
  /// Everyone goes back to loading; the song is hashed and loaded here,
  /// then its data goes to every person connected. Fails with
  /// `room.local-load-failed` when a track does not open here (REH-70).
  Future<Result<Unit, RoomFailure>> setSong(Song? song) async {
    if (_locked) return _lockedFailure();
    final changed = _authority.changeSong(
      song?.id,
      metronomeOn: song?.metronomeConfig?.enabledByDefault ?? false,
    );
    final refused = changed.when<RoomFailure?>(
      success: (_) => null,
      failure: (f) => f,
    );
    if (refused != null) return Result.failure(refused);
    _touch();
    final revision = _authority.state.songRevision;
    _song = song;
    _manifest = null;
    _localReady = false;
    _localLoadFailed = false;
    _clickFailed = false;
    _pendingLoopStartMs = null;
    for (final person in _people.values) {
      person.naipe = null;
      if (person.status != PersonStatus.offline) {
        person.status = PersonStatus.loading;
      }
    }
    _emit();
    unawaited(_controller.updateAnnouncement(songName: song?.name));
    unawaited(_applier.apply(_authority.state));
    if (song == null) {
      _sendStateToFollowers();
      return const Result.success(Unit());
    }

    final manifest = await _prepareHere(song, revision);
    if (revision != _authority.state.songRevision) {
      return const Result.success(Unit()); // another song was picked
    }
    if (manifest == null) {
      _localLoadFailed = true;
      _emit();
      return Result.failure(RoomFailure(code: 'room.local-load-failed'));
    }
    _manifest = manifest;
    _localReady = true;
    _emit();
    for (final id in _connected) {
      _sendManifestTo(id);
    }
    _sendStateToFollowers();
    return const Result.success(Unit());
  }

  /// Hashes the tracks for the song data and loads the song on this
  /// device. `null` when a track cannot be read.
  Future<RoomSongManifest?> _prepareHere(Song song, int revision) async {
    try {
      final tracks = <ManifestTrack>[];
      for (final track in _tracksOf(song)) {
        tracks.add(await _manifestTrack(track));
      }
      if (revision != _authority.state.songRevision) return null;
      await _engine.loadSong(song);
      await _loadClick(song);
      await _applier.songLoaded();
      return RoomSongManifest(
        songId: song.id,
        songRevision: revision,
        name: song.name,
        author: song.author,
        version: song.version,
        tracks: tracks,
        lyrics: song.lyrics,
        tempo: ManifestTempo.fromSong(song),
      );
    } on Object {
      // An unreadable or missing file (infrastructure) is a local failure.
      return null;
    }
  }

  /// Loads the click before any state plays, so it starts aligned; a click
  /// that fails leaves the voices playing (CTL-16, CTL-19).
  Future<void> _loadClick(Song song) async {
    final builder = _clickBuilder;
    if (builder == null || song.metronomeConfig == null) return;
    _clickFailed = !await RoomClickTrack.load(_engine, builder, song);
  }

  Future<ManifestTrack> _manifestTrack(SongTrack track) async {
    final size = await File(track.filePath).length();
    final hash = _hashes[track.filePath] ??= await _hashFile(track.filePath);
    return ManifestTrack(
      trackId: track.id,
      naipe: track.naipe,
      customNaipeName: track.customNaipe?.name,
      division: track.division,
      startDelayMs: track.startDelayMs,
      isPlayback: track.isPlayback,
      sha256: hash,
      sizeBytes: size,
      extension:
          p.extension(track.filePath).replaceFirst('.', '').toLowerCase(),
    );
  }

  static List<SongTrack> _tracksOf(Song song) => [
        ...song.tracks,
        if (song.playbackTrack != null) song.playbackTrack!,
      ];

  // --- Playback -----------------------------------------------------------

  /// "Iniciar/Continuar para todos" (REH-18/19/24): anchored 2 s ahead,
  /// played here and sent to every ready person. Refused while this device
  /// has not loaded the song (REH-16).
  Result<Unit, RoomFailure> start() {
    if (_locked) return _lockedFailure();
    if (!_localReady) {
      return Result.failure(RoomFailure(code: 'room.not-ready'));
    }
    _touch();
    return _transition(_authority.start(_nowMs()));
  }

  /// "Pausar para todos" at the position the room reached (REH-22).
  Result<Unit, RoomFailure> pause() {
    if (_locked) return _lockedFailure();
    _touch();
    return _transition(
      _authority.pause(_nowMs(), durationMs: _engine.durationMs ?? 0),
    );
  }

  /// "Marcar início do loop" (CTL-01): keeps the room position here and
  /// sends nothing. Only while the room plays.
  Result<Unit, RoomFailure> markLoopStart() {
    if (_locked) return _lockedFailure();
    final state = _authority.state;
    if (state.phase != RoomPhase.playing) {
      return Result.failure(RoomFailure(code: 'room.not-playing'));
    }
    _pendingLoopStartMs = state.positionAt(_nowMs(), _engine.durationMs ?? 0);
    _touch();
    _emit();
    return const Result.success(Unit());
  }

  /// "Marcar fim do loop" (CTL-02/03): the loop from the marked start to
  /// the room position goes to everyone. The marked start is dropped either
  /// way; an end at or before it fails with `room.loop-invalid`.
  Result<Unit, RoomFailure> markLoopEnd() {
    if (_locked) return _lockedFailure();
    final startMs = _pendingLoopStartMs;
    if (startMs == null) {
      return Result.failure(RoomFailure(code: 'room.no-loop-start'));
    }
    _pendingLoopStartMs = null;
    _touch();
    final nowMs = _nowMs();
    final durationMs = _engine.durationMs ?? 0;
    final endMs = _authority.state.positionAt(nowMs, durationMs);
    final result = _transition(
      _authority.setLoop(startMs, endMs, nowMs, durationMs: durationMs),
    );
    if (result.isFailure) _emit();
    return result;
  }

  /// "Desligar loop" (CTL-07): everyone continues from the room position.
  Result<Unit, RoomFailure> clearLoop() {
    if (_locked) return _lockedFailure();
    _touch();
    return _transition(
      _authority.clearLoop(_nowMs(), durationMs: _engine.durationMs ?? 0),
    );
  }

  /// The metronome button (CTL-15): on or off for everyone.
  Result<Unit, RoomFailure> toggleMetronome() {
    if (_locked) return _lockedFailure();
    _touch();
    return _transition(_authority.setMetronome(!_authority.state.metronomeOn));
  }

  /// A master action outside playback (approve, reject, "Manter aberta"):
  /// the room counts as active again (CTL-25, CTL-28).
  void noteActivity() {
    _touch();
    _emit();
  }

  /// "Liberar áudio" (VIS-32): until the Visitante leaves, for every song.
  /// Also when its request was just cancelled: the master's answer wins
  /// (Edge Case). Counts as master activity.
  Result<Unit, RoomFailure> grantAudio(ParticipantId id) =>
      _answerAudio(id, AudioAccess.granted, AudioAccessGrant.granted);

  /// "Recusar" an open audio request (VIS-33): the Visitante may ask again.
  Result<Unit, RoomFailure> refuseAudio(ParticipantId id) =>
      _answerAudio(id, AudioAccess.none, AudioAccessGrant.refused);

  Result<Unit, RoomFailure> _answerAudio(
    ParticipantId id,
    AudioAccess audio,
    AudioAccessGrant told,
  ) {
    final person = _people[id];
    final code = switch (person) {
      null => 'room.person-not-found',
      _Person(role: MemberRole.singer) => 'room.not-a-visitor',
      // The grant is never taken back (D3).
      _Person(audio: AudioAccess.granted) => 'room.audio-already-granted',
      // A refusal answers an open request only, never a withdrawn one.
      _Person(audio: AudioAccess.none) when told == AudioAccessGrant.refused =>
        'room.no-audio-request',
      _ => null,
    };
    if (code != null) return Result.failure(RoomFailure(code: code));
    person!.audio = audio;
    _touch();
    _send(id, RoomAccessMessage(role: person.role, audio: told));
    _emit();
    return const Result.success(Unit());
  }

  /// Any master action restarts the inactivity time and hides the warning
  /// (CTL-25, CTL-30).
  void _touch() {
    _idle.touch(_nowMs());
    _closingSoon = false;
  }

  /// On every probe tick: the warning at 25 min, the close at 30 min; the
  /// room playing counts as activity (CTL-26, CTL-27, CTL-29).
  void _checkIdle() {
    final status = _idle.status(
      _nowMs(),
      playing: _authority.state.phase == RoomPhase.playing,
    );
    if (status == RoomIdleStatus.expired) {
      _endedForInactivity = true;
      _closingSoon = false;
      _emit();
      unawaited(end(reason: RoomEndReason.inactivity));
      return;
    }
    final closingSoon = status == RoomIdleStatus.warning;
    if (closingSoon == _closingSoon) return;
    _closingSoon = closingSoon;
    _emit();
  }

  /// The song reached its end: everyone stops at 0:00 and a marked loop
  /// start is dropped (CTL-44).
  void _onSongFinished() {
    _pendingLoopStartMs = null;
    _transition(_authority.end());
  }

  Result<Unit, RoomFailure> _transition(
    Result<RoomPlaybackState, RoomFailure> moved,
  ) =>
      moved.when(
        success: (state) {
          unawaited(_applier.apply(state));
          for (final id in _connected) {
            if (_people[id]?.getsState ?? false) _sendStateOnTime(id);
          }
          _emit();
          return const Result.success(Unit());
        },
        failure: (f) => Result.failure(f),
      );

  /// Sends the state now, or — while playing with no clock sample yet —
  /// once the probe in flight answers or misses. With no probe in flight
  /// the last one already missed: waiting for the next periodic probe
  /// would start this person late.
  void _sendStateOnTime(ParticipantId id) {
    final person = _people[id];
    if (person == null) return;
    if (_authority.state.phase == RoomPhase.playing &&
        person.clock.offsetMs == null &&
        _probes.values.any((p) => p.to == id)) {
      person.stateDue = true;
      return;
    }
    _sendStateTo(id);
  }

  void _sendDueState(ParticipantId id, _Person person) {
    if (!person.stateDue) return;
    person.stateDue = false;
    if (person.getsState) _sendStateTo(id);
  }

  /// After a song change everyone is loading: only each Visitante without
  /// audio, who sends no "ready", gets the new state now.
  void _sendStateToFollowers() {
    for (final id in _connected) {
      if (_people[id]?.getsState ?? false) _sendStateOnTime(id);
    }
  }

  /// The current state in [id]'s clock (AD-016); 0 before any probe answer.
  /// Only a playing state's instant matters, so only that one is shifted
  /// (a stopped state's instant 0 never goes negative on the wire).
  void _sendStateTo(ParticipantId id) {
    final state = _authority.state;
    final offset = _people[id]?.clock.offsetMs ?? 0;
    _send(
      id,
      RoomPlaybackStateMessage(
        state.phase == RoomPhase.playing ? state.shiftedBy(offset) : state,
      ),
    );
  }

  /// "Encerrar" (REH-54), or the room idle for 30 min (CTL-29, [reason]
  /// inactivity): every person hears the room ended, and why, before the
  /// connections close, so nobody tries to return; this device's audio
  /// stops.
  Future<void> end({RoomEndReason reason = RoomEndReason.master}) async {
    _probeTimer.cancel();
    final ended = RoomEndedMessage(reason: reason).encode();
    // Everyone at once, and for a bounded time: a frozen phone must not
    // hold the others nor the end (as in the handover, phase 5 review).
    await Future.wait([
      for (final id in _connected.toList())
        _controller.sendEnvelopeTo(id, ended),
    ]).timeout(_handoverTimeout, onTimeout: () => const []);
    await _engine.stop();
    await _controller.endRoom();
  }

  // --- Passar mestre -----------------------------------------------------

  /// While the room is being passed on, or once it was, the master's
  /// controls do nothing (CTL-38).
  bool get _locked => _handover != null || _handedOver;

  static Result<Unit, RoomFailure> _lockedFailure() =>
      Result.failure(RoomFailure(code: 'room.handing-over'));

  /// [id] can take the room: a Cantor connected and with the song ready,
  /// or any connected Cantor while the room has no song (CTL-31). Never a
  /// Visitante (VIS-16).
  bool canReceiveMaster(ParticipantId id) =>
      _connected.contains(id) &&
      _people[id]?.role == MemberRole.singer &&
      (_song == null || _people[id]?.status == PersonStatus.ready);

  /// "Passar mestre" (CTL-34): offers the room to [to] and waits up to
  /// [_handoverTimeout] for the answer. On "accepted" pending requests are
  /// refused (CTL-41), each other person is told to return to [to]
  /// (CTL-35), this device stops hosting and [handovers] fires. A timeout,
  /// a refusal or [to] leaving cancels it: everyone stays here and it
  /// fails with `room.handover-failed` (CTL-39). [myName] and [myNaipe]
  /// are this device's, kept for its return as a singer (CTL-36).
  Future<Result<Unit, RoomFailure>> handOver(
    ParticipantId to, {
    String myName = '',
    NaipeKey? myNaipe,
  }) async {
    if (_locked) return _lockedFailure();
    final person = _people[to];
    if (person == null || !canReceiveMaster(to)) {
      return Result.failure(RoomFailure(code: 'room.handover-not-eligible'));
    }
    _touch();
    final pending = _handover = _PendingHandover(to, person.name);
    _dropAudioRequests();
    _emit();
    final state = _authority.state;
    final built = await RoomHandover.build(
      controller: _controller,
      to: to,
      toName: person.name,
      people: [
        for (final id in _connected)
          if (id != to && _people[id] != null)
            (
              id: id,
              name: _people[id]!.name,
              naipe: _people[id]!.naipe,
              role: _people[id]!.role,
              audioGranted: _people[id]!.audio == AudioAccess.granted,
            ),
      ],
      state: state.phase == RoomPhase.playing
          ? state.shiftedBy(person.clock.offsetMs ?? 0)
          : state,
      formerMasterName: myName,
      formerMasterNaipe: myNaipe,
    );
    final plan = built.when<HandoverPlan?>(
      success: (p) => p,
      failure: (_) => null,
    );
    if (plan == null) return _cancelHandover(to);
    _send(to, HandoverOfferMessage(plan.sealedOffer));
    final accepted = await pending.accepted.future
        .timeout(_handoverTimeout, onTimeout: () => false);
    if (!accepted) return _cancelHandover(to);
    await _completeHandover(pending, plan);
    return const Result.success(Unit());
  }

  /// A pending audio request does not travel to the new master: the
  /// Visitante hears it is back to no audio before the offer (VIS-52).
  void _dropAudioRequests() {
    for (final MapEntry(key: id, value: person) in _people.entries) {
      if (person.audio != AudioAccess.requested) continue;
      person.audio = AudioAccess.none;
      if (_connected.contains(id)) _sendAccessTo(id, person);
    }
  }

  /// Everyone stays here; [to], if it opened a host, closes it (CTL-39).
  Result<Unit, RoomFailure> _cancelHandover(ParticipantId to) {
    _handover = null;
    _send(to, const HandoverCancelledMessage());
    _emit();
    return Result.failure(RoomFailure(code: 'room.handover-failed'));
  }

  Future<void> _completeHandover(
    _PendingHandover pending,
    HandoverPlan plan,
  ) async {
    _handedOver = true;
    _probeTimer.cancel();
    _controller.refusePending('session.master-changed');
    // Everyone at once, and for a bounded time: a frozen phone must not
    // hold the others nor this device (ponytail review, phase 5).
    await Future.wait([
      for (final id in _connected.toList())
        if (id != pending.to && plan.nonces[id] != null)
          _controller.sendEnvelopeTo(
            id,
            MasterChangedMessage(
              newMasterDeviceId: pending.to.value,
              newMasterName: pending.name,
              generation: plan.generation,
              nonce: plan.nonces[id]!,
            ).encode(),
          ),
    ]).timeout(_handoverTimeout, onTimeout: () => const []);
    final roomId = _controller.currentSnapshot?.room.id;
    // Stops announcing and closes the old connections; everyone returns to
    // the new master by itself.
    await _controller.endRoom();
    _handover = null;
    if (roomId != null && !_handovers.isClosed) {
      _handovers.add(HostHandover(
        roomId: roomId,
        newMasterId: pending.to,
        newMasterName: pending.name,
        generation: plan.generation,
        formerMasterKey: plan.formerMasterKey,
        song: _song,
        manifest: _manifest,
        state: _authority.state,
        clickFailed: _clickFailed,
      ));
    }
  }

  void _onHandoverAnswer(ParticipantId sender, bool accepted) {
    final pending = _handover;
    if (pending != null && pending.to == sender) {
      pending.answer(accepted);
    } else if (accepted) {
      // Too late, or not asked: whoever opened a host must close it.
      _send(sender, const HandoverCancelledMessage());
    }
  }

  // --- Probes -------------------------------------------------------------

  /// One probe to each person connected (REH-42); no answer within the
  /// probe timeout counts as a miss (REH-43).
  void _probeAll() {
    for (final id in _connected) {
      _probe(id);
    }
  }

  void _probe(ParticipantId id) {
    final probeId = _nextProbeId++;
    final t0 = _nowMs();
    _probes[probeId] = (
      to: id,
      t0: t0,
      timeout: Timer(_probeTimeout, () => _onProbeMissed(probeId)),
    );
    _send(id, ClockProbeMessage(probeId: probeId, t0: t0));
  }

  void _onProbeMissed(int probeId) {
    final probe = _probes.remove(probeId);
    final person = probe == null ? null : _people[probe.to];
    if (person == null) return;
    person.quality.onMiss();
    // No sample to shift by: send unshifted rather than never.
    _sendDueState(probe!.to, person);
    _emit();
  }

  void _onProbeReply(
    ParticipantId sender,
    _Person person,
    ClockProbeReplyMessage m,
  ) {
    final probe = _probes[m.probeId];
    if (probe == null || probe.to != sender) return;
    _probes.remove(m.probeId);
    probe.timeout.cancel();
    person.clock.addSample(t0: probe.t0, t1: m.t1, t3: _nowMs());
    final latency = person.clock.latencyMs;
    if (latency != null) person.quality.onReply(latency);
    _sendDueState(sender, person);
    _emit();
  }

  // --- People -------------------------------------------------------------

  void _onSnapshot(RoomSessionSnapshot snapshot) {
    if (_handedOver) return;
    var changed = false;
    final seen = <ParticipantId>{};
    for (final session in snapshot.participants) {
      if (session.role != ParticipantRole.visitor) continue;
      seen.add(session.id);
      changed = _onParticipant(session) || changed;
    }
    for (final id in _people.keys.toList()) {
      if (!seen.contains(id)) changed = _forget(id) || changed;
    }
    final pending = _handover;
    if (pending != null && !_connected.contains(pending.to)) {
      pending.answer(false); // the chosen person left (CTL-39)
    }
    if (changed) _emit();
  }

  /// Returns whether the view changed.
  bool _onParticipant(ParticipantSession session) {
    final id = session.id;
    switch (session.state) {
      case ParticipantState.connected:
        if (_connected.contains(id)) return false;
        final person = _people.putIfAbsent(
          id,
          () => _Person(session.displayName),
        );
        _connected.add(id);
        person
          ..status = PersonStatus.loading
          ..role = session.memberRole;
        // The access message cannot say "requested", so a request open
        // across a drop closes here, as the device shows it.
        if (person.audio == AudioAccess.requested) {
          person.audio = AudioAccess.none;
        }
        // The role first, so the device never starts loading as a Cantor.
        _sendAccessTo(id, person);
        _sendManifestTo(id);
        // The first clock sample must not wait for the periodic probe.
        _probe(id);
        if (person.getsState) _sendStateOnTime(id);
        return true;
      case ParticipantState.away || ParticipantState.approved:
        final person = _people[id];
        _connected.remove(id);
        if (person == null || person.status == PersonStatus.offline) {
          return false;
        }
        person.status = PersonStatus.offline;
        return true;
      case ParticipantState.pendingApproval:
        return false;
      case ParticipantState.rejected ||
            ParticipantState.disconnected ||
            ParticipantState.expired:
        return _forget(id);
    }
  }

  bool _forget(ParticipantId id) {
    _connected.remove(id);
    return _people.remove(id) != null;
  }

  void _sendManifestTo(ParticipantId id) {
    final manifest = _manifest;
    if (manifest == null) return;
    _send(id, SongManifestMessage(manifest));
  }

  void _sendAccessTo(ParticipantId id, _Person person) => _send(
        id,
        RoomAccessMessage(
          role: person.role,
          audio: person.audio == AudioAccess.granted
              ? AudioAccessGrant.granted
              : AudioAccessGrant.none,
        ),
      );

  void _send(ParticipantId id, RoomApplicationMessage message) =>
      unawaited(_controller.sendEnvelopeTo(id, message.encode()));

  // --- Messages from the people -------------------------------------------

  /// Only what a singer may send is handled; master-only messages from a
  /// singer (song data, room state, probe, ended) are ignored (REH-15).
  /// The rest goes through [RoomAccessRules] first (VIS-41–44): a refusal
  /// is logged by code only.
  void _onMessage((ParticipantId, Uint8List) event) {
    final (sender, payload) = event;
    final person = _people[sender];
    if (person == null || _handedOver) return;
    final message = RoomApplicationMessage.tryDecode(payload);
    final kind = _kindOf(message);
    if (kind == null) return;
    final refused = RoomAccessRules.check(person.role, person.audio, kind)
        .when<String?>(success: (_) => null, failure: (f) => f.code);
    if (refused != null) {
      developer.log(refused, name: 'cantae.room');
      return;
    }
    switch (message) {
      case final TrackRequestMessage m:
        _onTrackRequest(sender, person, m);
      case final ReadyMessage m:
        if (!_isCurrent(m.songId, m.songRevision)) return;
        person.status = PersonStatus.ready;
        // Covers a late join and the return after a drop (REH-26/49).
        _sendStateOnTime(sender);
        _emit();
      case final LoadFailedMessage m:
        if (!_isCurrent(m.songId, m.songRevision)) return;
        person.status = PersonStatus.failed;
        _emit();
      case final NaipeChoiceMessage m:
        _onNaipeChoice(person, m);
      case final ClockProbeReplyMessage m:
        _onProbeReply(sender, person, m);
      case LeaveRoomMessage():
        _onLeave(sender, person);
      case HandoverAcceptedMessage():
        _onHandoverAnswer(sender, true);
      case HandoverCancelledMessage():
        _onHandoverAnswer(sender, false);
      // Passed the access rule: a request with none, a cancel of a request.
      case AudioRequestMessage():
        person.audio = AudioAccess.requested;
        if (!_audioRequests.isClosed) _audioRequests.add(person.name);
        _emit();
      case AudioRequestCancelledMessage():
        person.audio = AudioAccess.none;
        _emit();
      default:
        return;
    }
  }

  static RoomRequestKind? _kindOf(RoomApplicationMessage? message) =>
      switch (message) {
        TrackRequestMessage() => RoomRequestKind.trackRequest,
        ReadyMessage() => RoomRequestKind.ready,
        LoadFailedMessage() => RoomRequestKind.loadFailed,
        NaipeChoiceMessage() => RoomRequestKind.naipeChoice,
        ClockProbeReplyMessage() => RoomRequestKind.probeReply,
        LeaveRoomMessage() => RoomRequestKind.leave,
        HandoverAcceptedMessage() ||
        HandoverCancelledMessage() =>
          RoomRequestKind.handoverAnswer,
        AudioRequestMessage() => RoomRequestKind.audioRequest,
        AudioRequestCancelledMessage() => RoomRequestKind.audioRequestCancel,
        // Master-only messages, from anyone (REH-15).
        _ => null,
      };

  bool _isCurrent(String songId, int songRevision) {
    final manifest = _manifest;
    return manifest != null &&
        manifest.songId == songId &&
        manifest.songRevision == songRevision;
  }

  /// Sends the requested tracks one by one; a request for a replaced song
  /// is ignored, and a song change stops the sends still queued (REH-66/67).
  void _onTrackRequest(
    ParticipantId id,
    _Person person,
    TrackRequestMessage m,
  ) {
    final song = _song;
    if (song == null || !_isCurrent(m.songId, m.songRevision)) return;
    final byId = {for (final t in _tracksOf(song)) t.id: t};
    final tracks = [
      for (final trackId in m.trackIds)
        if (byId[trackId] != null) byId[trackId]!,
    ];
    if (tracks.isEmpty) return;
    person.sends = person.sends.then((_) async {
      for (final track in tracks) {
        if (!_isCurrent(m.songId, m.songRevision)) return;
        try {
          await _sender.sendTrack(songId: m.songId, track: track, to: id);
        } on Object {
          // The file went away mid-send; the singer reports the failure.
        }
      }
    });
  }

  /// Out at once with the slot free (REH-57); a drop instead keeps the
  /// person as "sem rede" for 2 min (REH-51/52, from the snapshots).
  void _onLeave(ParticipantId id, _Person person) {
    _controller.removeParticipant(id);
    _forget(id);
    if (!_departures.isClosed) _departures.add(person.name);
    _emit();
  }

  void _onNaipeChoice(_Person person, NaipeChoiceMessage m) {
    final song = _song;
    if (song == null || song.id != m.songId) return;
    final key =
        NaipeKey(m.naipe, customName: m.customNaipeName, division: m.division);
    if (!RoomMixPlan.options(song).contains(key)) return;
    person.naipe = key;
    _emit();
  }

  void _emit() {
    if (!_views.isClosed) _views.add(current);
  }

  void dispose() {
    _probeTimer.cancel();
    for (final probe in _probes.values) {
      probe.timeout.cancel();
    }
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _handover?.answer(false);
    _applier.dispose();
    unawaited(_views.close());
    unawaited(_departures.close());
    unawaited(_audioRequests.close());
    unawaited(_handovers.close());
  }
}
