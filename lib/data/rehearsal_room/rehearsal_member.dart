import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/playback_applier.dart';
import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/manifest_planner.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';

/// Where the room's song stands on this device.
enum MemberLoad {
  /// The master has not chosen a song yet (REH-11).
  waiting,
  loading,
  ready,

  /// "Não deu para carregar a música." (REH-09).
  failed,
}

/// The singer's link to the master (`StatusPill`).
enum MemberConnection {
  /// "Sincronizado" (REH-40).
  synced,

  /// "Conexão fraca": nothing from the master for 5 s (REH-41).
  weak,
}

/// What the singer's room screen shows.
final class RehearsalMemberView {
  /// The song data from the master, once it arrived.
  final RoomSongManifest? manifest;

  /// The song loaded on this device, with its local files; set when ready.
  final Song? song;
  final MemberLoad load;

  /// Why the song could not be loaded, when [load] is failed.
  final String? failureCode;

  /// The room state in this device's clock; `null` until the first one.
  /// With [durationMs] it gives the position the `PlaybackProgress` shows
  /// (`state.positionAt(now, durationMs)`, REH-27).
  final RoomPlaybackState? state;

  /// The loaded song's length, 0 while none is loaded.
  final int durationMs;
  final MemberConnection connection;

  const RehearsalMemberView({
    required this.manifest,
    required this.song,
    required this.load,
    this.failureCode,
    this.state,
    this.durationMs = 0,
    this.connection = MemberConnection.synced,
  });
}

/// One track being received: cancelling it stops the reception.
class _Reception {
  _Reception(this.trackId);

  final String trackId;
  late final StreamSubscription<TransferProgress> subscription;
  final done = Completer<TransferProgress?>();

  void cancel() {
    unawaited(subscription.cancel());
    if (!done.isCompleted) done.complete(null);
  }
}

/// The singer's side of the rehearsal room (design "RehearsalMember"):
/// receives the room's song, keeps it and loads it, and follows the room.
class RehearsalMember {
  /// [receiver] must not retry a whole track by itself
  /// (`maxWholeTrackRetries: 0`): nothing would resend it. The member asks
  /// the master again instead, [_rounds] times in all.
  RehearsalMember({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileReceiver receiver,
    required ReceivedSongStore store,
    required Directory storageRoot,
    int Function()? nowMs,
    Duration watchdogInterval = const Duration(seconds: 1),
  })  : assert(receiver.maxWholeTrackRetries == 0),
        _controller = controller,
        _engine = engine,
        _receiver = receiver,
        _store = store,
        _storageRoot = storageRoot,
        _nowMs = nowMs ?? _systemNowMs {
    _applier = PlaybackApplier(engine: engine, nowMs: _nowMs);
    _lastHeardMs = _nowMs();
    _subscriptions.add(controller.applicationMessages.listen(_onMessage));
    _watchdog = Timer.periodic(watchdogInterval, (_) => _checkSilence());
  }

  static int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

  /// One request plus two new attempts after a wrong hash (REH-09).
  static const _rounds = 3;

  /// Silence from the master that shows "Conexão fraca" (REH-41).
  static const weakAfterMs = 5000;

  final RoomSessionController _controller;
  final AudioPlaybackEngine _engine;
  final ChunkedFileReceiver _receiver;
  final ReceivedSongStore _store;
  final Directory _storageRoot;
  final int Function() _nowMs;
  late final PlaybackApplier _applier;
  late final Timer _watchdog;
  late int _lastHeardMs;
  RoomPlaybackState? _state;
  MemberConnection _connection = MemberConnection.synced;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _views = StreamController<RehearsalMemberView>.broadcast();

  RoomSongManifest? _manifest;
  Song? _song;
  MemberLoad _load = MemberLoad.waiting;
  String? _failureCode;

  /// Grows with every preparation started; an older one stops at its next
  /// step.
  int _preparation = 0;
  final _receptions = <_Reception>[];

  Stream<RehearsalMemberView> get view => _views.stream;

  RehearsalMemberView get current => RehearsalMemberView(
        manifest: _manifest,
        song: _song,
        load: _load,
        failureCode: _failureCode,
        state: _state,
        durationMs: _load == MemberLoad.ready ? _engine.durationMs ?? 0 : 0,
        connection: _connection,
      );

  /// "Tentar de novo" (REH-10): asks again only for what is missing.
  Future<void> retryLoad() async {
    final manifest = _manifest;
    if (_load != MemberLoad.failed || manifest == null) return;
    await _startPreparing(manifest);
  }

  /// Tells the master the naipe chosen here (REH-34).
  Future<void> chooseNaipe(NaipeKey key) async {
    final manifest = _manifest;
    if (manifest == null) return;
    await _send(NaipeChoiceMessage(
      songId: manifest.songId,
      naipe: key.naipe,
      customNaipeName: key.customName,
    ));
  }

  /// Only the master reaches this stream (its envelope key), so no role
  /// check is needed (REH-15).
  void _onMessage((ParticipantId, Uint8List) event) {
    _heard();
    final message = RoomApplicationMessage.tryDecode(event.$2);
    switch (message) {
      case final SongManifestMessage m:
        unawaited(_onManifest(m.manifest));
      case final RoomPlaybackStateMessage m:
        _onState(m.state);
      case final ClockProbeMessage m:
        unawaited(
            _send(ClockProbeReplyMessage(probeId: m.probeId, t1: _nowMs())));
      default:
        return;
    }
  }

  // --- Following the room ---------------------------------------------------

  /// A state for the song loaded here goes to the engine (REH-20/22/24);
  /// the applier drops repeated or older ones.
  void _onState(RoomPlaybackState state) {
    final manifest = _manifest;
    if (manifest == null ||
        state.songId != manifest.songId ||
        state.songRevision != manifest.songRevision) {
      return;
    }
    final current = _state;
    if (current == null || state.stateRevision > current.stateRevision) {
      _state = state;
      _emit();
    }
    unawaited(_applier.apply(state));
  }

  void _heard() {
    _lastHeardMs = _nowMs();
    if (_connection == MemberConnection.weak) {
      _connection = MemberConnection.synced;
      _emit();
    }
  }

  void _checkSilence() {
    final silentMs = _nowMs() - _lastHeardMs;
    if (_connection == MemberConnection.synced && silentMs >= weakAfterMs) {
      _connection = MemberConnection.weak;
      _emit();
    }
  }

  // --- Preparation ----------------------------------------------------------

  Future<void> _onManifest(RoomSongManifest manifest) async {
    final current = _manifest;
    if (current != null && manifest.songRevision < current.songRevision) {
      return; // a replaced song (REH-67)
    }
    if (current != null &&
        manifest.songRevision == current.songRevision &&
        _load == MemberLoad.ready) {
      // The same song again (back after a drop): ready as before.
      await _send(ReadyMessage(
        songId: manifest.songId,
        songRevision: manifest.songRevision,
      ));
      return;
    }
    await _startPreparing(manifest);
  }

  Future<void> _startPreparing(RoomSongManifest manifest) async {
    final preparation = ++_preparation;
    final replaced = _manifest?.songRevision != manifest.songRevision;
    await _cancelReceptions();
    _manifest = manifest;
    if (replaced) _song = null;
    _load = MemberLoad.loading;
    _failureCode = null;
    _emit();
    final valid = RoomSongManifest.validate(manifest);
    if (valid.isFailure) {
      return _fail(manifest, preparation, 'room.manifest-invalid');
    }
    final paths = _pathsOf(manifest);
    final failure = await _receiveMissing(manifest, paths, preparation);
    if (preparation != _preparation) return;
    if (failure != null) return _fail(manifest, preparation, failure);
    await _loadSong(manifest, paths, preparation);
  }

  /// Every track id → its content-addressed file here; tracks sharing a
  /// hash share the file (REH-02).
  Map<String, String> _pathsOf(RoomSongManifest manifest) => {
        for (final t in manifest.tracks)
          t.trackId: LibraryStoragePaths.trackFilePath(
            root: _storageRoot,
            sha256: t.sha256,
            extension: t.extension,
          ),
      };

  /// Requests the tracks not on this device yet, again after a wrong hash.
  /// Returns the failure code, or `null` when every file is here.
  Future<String?> _receiveMissing(
    RoomSongManifest manifest,
    Map<String, String> paths,
    int preparation,
  ) async {
    String? failure;
    for (var round = 0; round < _rounds; round++) {
      final onDevice = <String>{};
      for (final t in manifest.tracks) {
        if (await File(paths[t.trackId]!).exists()) onDevice.add(t.sha256);
      }
      if (preparation != _preparation) return null;
      final missing = ManifestPlanner.missingTrackIds(manifest, onDevice);
      if (missing.isEmpty) return null;
      failure = await _receive(manifest, missing);
      if (failure != 'transfer.hash-mismatch') return failure;
    }
    return failure;
  }

  /// Opens a reception for each track before asking for it, so no chunk
  /// can arrive first.
  Future<String?> _receive(
    RoomSongManifest manifest,
    List<String> trackIds,
  ) async {
    final byId = {for (final t in manifest.tracks) t.trackId: t};
    final receptions = [
      for (final id in trackIds) _openReception(byId[id]!),
    ];
    await _send(TrackRequestMessage(
      songId: manifest.songId,
      songRevision: manifest.songRevision,
      trackIds: trackIds,
    ));
    final outcomes = await Future.wait(receptions.map((r) => r.done.future));
    _receptions.removeWhere(receptions.contains);
    for (final outcome in outcomes) {
      if (outcome == null) return 'room.load-cancelled';
      if (outcome.phase != TransferPhase.available) {
        return outcome.failureCode ?? 'transfer.failed';
      }
    }
    return null;
  }

  _Reception _openReception(ManifestTrack track) {
    final reception = _Reception(track.trackId);
    TransferProgress? last;
    reception.subscription = _receiver
        .receiveTrack(
      trackId: track.trackId,
      expectedSha256: track.sha256,
      totalSizeBytes: track.sizeBytes,
      extension: track.extension,
    )
        .listen(
      (progress) => last = progress,
      onDone: () {
        if (!reception.done.isCompleted) reception.done.complete(last);
      },
    );
    _receptions.add(reception);
    return reception;
  }

  /// Stops the receptions of an older preparation and deletes their
  /// partial files (REH-66).
  Future<void> _cancelReceptions() async {
    final old = List.of(_receptions);
    _receptions.clear();
    for (final reception in old) {
      reception.cancel();
      final partial = File(
        '${_storageRoot.path}${Platform.pathSeparator}'
        '${reception.trackId}.partial',
      );
      try {
        if (await partial.exists()) await partial.delete();
      } on FileSystemException {
        // Already gone.
      }
    }
  }

  /// Keeps the song in the library and loads it, then tells the master
  /// (REH-03/04).
  Future<void> _loadSong(
    RoomSongManifest manifest,
    Map<String, String> paths,
    int preparation,
  ) async {
    final stored = await _store.store(manifest, paths);
    if (preparation != _preparation) return;
    final song = stored.when<Song?>(success: (s) => s, failure: (_) => null);
    if (song == null) {
      final code = stored.when(success: (_) => '', failure: (f) => f.code);
      return _fail(manifest, preparation, code);
    }
    try {
      await _engine.loadSong(song);
    } on Object {
      // A file the engine cannot open (infrastructure) is a load failure.
      return _fail(manifest, preparation, 'room.load-failed');
    }
    if (preparation != _preparation) return;
    _song = song;
    _load = MemberLoad.ready;
    _emit();
    await _applier.songLoaded();
    await _send(ReadyMessage(
      songId: manifest.songId,
      songRevision: manifest.songRevision,
    ));
  }

  Future<void> _fail(
    RoomSongManifest manifest,
    int preparation,
    String code,
  ) async {
    if (preparation != _preparation) return;
    _load = MemberLoad.failed;
    _failureCode = code;
    _emit();
    await _send(LoadFailedMessage(
      songId: manifest.songId,
      songRevision: manifest.songRevision,
      reasonCode: code,
    ));
  }

  Future<void> _send(RoomApplicationMessage message) =>
      _controller.sendEnvelope(message.encode());

  void _emit() {
    if (!_views.isClosed) _views.add(current);
  }

  void dispose() {
    _watchdog.cancel();
    _preparation++;
    for (final reception in _receptions) {
      reception.cancel();
    }
    _receptions.clear();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _applier.dispose();
    unawaited(_views.close());
  }
}
