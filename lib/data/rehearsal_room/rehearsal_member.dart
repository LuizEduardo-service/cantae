import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/rehearsal_room/playback_applier.dart';
import 'package:cantae/data/rehearsal_room/received_song_store.dart';
import 'package:cantae/data/rehearsal_room/room_handover.dart';
import 'package:cantae/data/rehearsal_room/room_click_track.dart';
import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/data/transfer/chunked_file_receiver.dart';
import 'package:cantae/data/transfer/library_storage_paths.dart';
import 'package:cantae/domain/audio/audio_playback_engine.dart';
import 'package:cantae/domain/audio/click_track_builder.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/song.dart';
import 'package:cantae/domain/rehearsal_room/manifest_planner.dart';
import 'package:cantae/domain/rehearsal_room/reconnect_policy.dart';
import 'package:cantae/domain/rehearsal_room/room_mix_plan.dart';
import 'package:cantae/domain/rehearsal_room/room_playback_state.dart';
import 'package:cantae/domain/rehearsal_room/room_song_manifest.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/transfer/file_transfer_state.dart';

/// Where the room's song stands on this device.
enum MemberLoad {
  /// The master has not chosen a song yet (REH-11).
  waiting,
  loading,
  ready,

  /// "Não deu para carregar a música." (REH-09).
  failed,

  /// A Visitante has the song data but neither the files nor the audio
  /// grant: nothing is requested or loaded (VIS-40/50).
  noAudio,
}

/// A Visitante's audio on this device (the audio card, VIS-28..35/48).
enum VisitorAudio {
  none,
  requested,

  /// The master granted audio until the Visitante leaves (D2/D3).
  granted,

  /// Every file of this song was already here: it plays without a grant,
  /// for this song only (VIS-47/49).
  ownSong,
}

/// The singer's link to the master (`StatusPill`).
enum MemberConnection {
  /// "Sincronizado" (REH-40).
  synced,

  /// "Conexão fraca": nothing from the master for 5 s (REH-41).
  weak,

  /// "× Sem rede": the connection dropped; the audio goes on and the
  /// member tries to return (REH-45/46).
  offline,

  /// "Não deu para voltar à sala." (REH-50).
  rejoinFailed,

  /// "O Mestre encerrou a sala." (REH-55).
  ended,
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

  /// "Reconectando… tentativa N" while [connection] is offline; 0 when no
  /// return was needed.
  final int attempt;

  /// The song has a tempo but its click could not be prepared here
  /// (CTL-19): the voices play without it.
  final bool clickFailed;

  /// Why the room ended, once [connection] is ended (CTL-29).
  final RoomEndReason? endReason;

  /// The new master's name after "Passar mestre" (CTL-37); `null` while
  /// the master is the one this device joined.
  final String? masterName;

  /// The master admitted this device as Visitante (VIS-05).
  final bool visitor;
  final VisitorAudio audio;

  /// A Cantor request the master approved as Visitante, for the toast
  /// "<Mestre> aprovou você como Visitante." (VIS-06).
  final bool approvedAsVisitorFromSinger;

  const RehearsalMemberView({
    required this.manifest,
    required this.song,
    required this.load,
    this.failureCode,
    this.state,
    this.durationMs = 0,
    this.connection = MemberConnection.synced,
    this.attempt = 0,
    this.clickFailed = false,
    this.endReason,
    this.masterName,
    this.visitor = false,
    this.audio = VisitorAudio.none,
    this.approvedAsVisitorFromSinger = false,
  });

  /// The room loop the master set, if any (CTL-08).
  int? get loopStartMs => state?.loopStartMs;
  int? get loopEndMs => state?.loopEndMs;

  /// The room metronome is on (CTL-16/18).
  bool get metronomeOn => state?.metronomeOn ?? false;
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
    ClickTrackBuilder? clickBuilder,
    int Function()? nowMs,
    Duration watchdogInterval = const Duration(seconds: 1),
    Duration? retryDelay,
    Duration? attemptTimeout,
    MemberRole memberRole = MemberRole.singer,
  })  : assert(receiver.maxWholeTrackRetries == 0),
        _controller = controller,
        _engine = engine,
        _receiver = receiver,
        _store = store,
        _storageRoot = storageRoot,
        _clickBuilder = clickBuilder,
        _nowMs = nowMs ?? _systemNowMs,
        _retryDelay = retryDelay,
        _attemptTimeout = attemptTimeout,
        _askedRole = memberRole,
        _role = memberRole {
    _applier = PlaybackApplier(engine: engine, nowMs: _nowMs);
    _lastHeardMs = _nowMs();
    _subscriptions
      ..add(controller.applicationMessages.listen(_onMessage))
      ..add(controller.masterConnectionLost.listen((_) => _lost()));
    _watchdog = Timer.periodic(watchdogInterval, (_) => _checkSilence());
  }

  /// The old master after "Passar mestre" (CTL-36): a singer of the new
  /// master [masterName] from the start, with [song] already loaded on
  /// [engine], the same [manifest] and [state]. It returns to the room
  /// [roomId] at [generation] or newer with its one-time [key], without a
  /// new approval, and the engine is not touched (AD-018). With no song
  /// ([song] and [manifest] `null`, CTL-31) it waits for the new master's.
  factory RehearsalMember.adopt({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileReceiver receiver,
    required ReceivedSongStore store,
    required Directory storageRoot,
    required Song? song,
    required RoomSongManifest? manifest,
    required RoomPlaybackState state,
    required RoomId roomId,
    required int generation,
    required Uint8List key,
    required String masterName,
    bool clickFailed = false,
    ClickTrackBuilder? clickBuilder,
    int Function()? nowMs,
    Duration watchdogInterval = const Duration(seconds: 1),
    Duration? retryDelay,
    Duration? attemptTimeout,
  }) {
    final member = RehearsalMember(
      controller: controller,
      engine: engine,
      receiver: receiver,
      store: store,
      storageRoot: storageRoot,
      clickBuilder: clickBuilder,
      nowMs: nowMs,
      watchdogInterval: watchdogInterval,
      retryDelay: retryDelay,
      attemptTimeout: attemptTimeout,
    )
      .._song = song
      .._manifest = manifest
      .._load = song == null ? MemberLoad.waiting : MemberLoad.ready
      .._state = state
      .._clickFailed = clickFailed
      .._masterName = masterName;
    unawaited(member._applier.adopt(state));
    controller.expectHandover(generation: generation, key: key, roomId: roomId);
    member._startChangingMaster();
    return member;
  }

  /// The chosen person after its "accepted" came too late (design,
  /// CTL-39): it closed its copy of the room and is a singer of the old
  /// master [masterName] again (`null`: the master it joined). It returns
  /// on [controller] by the AD-017 path with its previous key, with [song]
  /// still loaded on [engine], the same [manifest] and [state] (in this
  /// device's clock); the engine is not touched.
  factory RehearsalMember.resume({
    required RoomSessionController controller,
    required AudioPlaybackEngine engine,
    required ChunkedFileReceiver receiver,
    required ReceivedSongStore store,
    required Directory storageRoot,
    required Song? song,
    required RoomSongManifest? manifest,
    required RoomPlaybackState state,
    required String? masterName,
    bool clickFailed = false,
    ClickTrackBuilder? clickBuilder,
    int Function()? nowMs,
  }) {
    final member = RehearsalMember(
      controller: controller,
      engine: engine,
      receiver: receiver,
      store: store,
      storageRoot: storageRoot,
      clickBuilder: clickBuilder,
      nowMs: nowMs,
    )
      .._song = song
      .._manifest = manifest
      .._load = song == null ? MemberLoad.waiting : MemberLoad.ready
      .._state = state
      .._clickFailed = clickFailed
      .._masterName = masterName;
    unawaited(member._applier.adopt(state));
    member._startChangingMaster();
    return member;
  }

  static int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

  /// One request plus two new attempts after a wrong hash (REH-09).
  static const _rounds = 3;

  /// Silence from the master that shows "Conexão fraca" (REH-41).
  static const weakAfterMs = 5000;

  /// Silence after which the connection counts as dropped even if the
  /// socket is still open (5 missed probes, REH-72).
  static const lostAfterMs = 10000;

  final RoomSessionController _controller;
  final AudioPlaybackEngine _engine;
  final ChunkedFileReceiver _receiver;
  final ReceivedSongStore _store;
  final Directory _storageRoot;

  /// Builds the room click when the song loads; `null` loads no click.
  final ClickTrackBuilder? _clickBuilder;
  final int Function() _nowMs;
  late final PlaybackApplier _applier;
  late final Timer _watchdog;
  final Duration? _retryDelay;
  final Duration? _attemptTimeout;

  /// Set while offline: the pace and the count of the attempts to return.
  ReconnectPolicy? _policy;

  /// Completed to end the wait between two attempts ("Reconectar agora").
  Completer<void>? _wake;

  /// Left, ended or disposed: no return is tried any more.
  bool _closed = false;
  late int _lastHeardMs;
  RoomPlaybackState? _state;
  MemberConnection _connection = MemberConnection.synced;
  final _subscriptions = <StreamSubscription<Object?>>[];
  final _views = StreamController<RehearsalMemberView>.broadcast();

  RoomSongManifest? _manifest;
  Song? _song;
  MemberLoad _load = MemberLoad.waiting;
  String? _failureCode;
  bool _clickFailed = false;
  RoomEndReason? _endReason;
  String? _masterName;

  /// The role this device asked for, and the one the master approved
  /// (`RoomAccessMessage`, VIS-12).
  final MemberRole _askedRole;
  MemberRole _role;
  VisitorAudio _audio = VisitorAudio.none;

  /// Until the master's access message after a (re)connect, a request
  /// waits here: that message is "none" and would undo it (VIS-29).
  bool _accessKnown = false;
  bool _requestHeld = false;
  final _audioRefusals = StreamController<Unit>.broadcast();

  bool get _hasAudio =>
      _role == MemberRole.singer || _audio == VisitorAudio.granted;

  /// Returning to a new master after "Passar mestre" (CTL-35): the audio
  /// and the status stay as they are, and a refusal is tried again.
  bool _changingMaster = false;
  final _offers = StreamController<HandoverOffer>.broadcast();
  final _offerCancels = StreamController<Unit>.broadcast();
  final _masterChanges = StreamController<String>.broadcast();

  /// Grows with every preparation started; an older one stops at its next
  /// step.
  int _preparation = 0;
  final _receptions = <_Reception>[];

  Stream<RehearsalMemberView> get view => _views.stream;

  /// The master offers this device the room, already opened (CTL-34). The
  /// owner opens a host for it and answers with [answerHandover].
  Stream<HandoverOffer> get handoverOffers => _offers.stream;

  /// The master called an offer off (timeout or a late answer, CTL-39):
  /// the owner closes the host it opened for it.
  Stream<Unit> get handoverCancels => _offerCancels.stream;

  /// The name of each new master, for "Pedro agora é o Mestre." (CTL-37).
  Stream<String> get masterChanges => _masterChanges.stream;

  // SPEC_DEVIATION: design lists `audioRefused` as a one-shot view field.
  // Reason: a view field cannot fire once; a stream like [masterChanges] can.
  /// The master refused the audio request, for "<Mestre> não liberou o
  /// áudio." (VIS-33).
  Stream<Unit> get audioRefusals => _audioRefusals.stream;

  RehearsalMemberView get current => RehearsalMemberView(
        manifest: _manifest,
        song: _song,
        load: _load,
        failureCode: _failureCode,
        state: _state,
        durationMs: _load == MemberLoad.ready ? _engine.durationMs ?? 0 : 0,
        connection: _connection,
        attempt: _policy?.attempt ?? 0,
        clickFailed: _clickFailed,
        endReason: _endReason,
        masterName: _masterName,
        visitor: _role == MemberRole.visitor,
        audio: _audio,
        approvedAsVisitorFromSinger:
            _askedRole == MemberRole.singer && _role == MemberRole.visitor,
      );

  /// Tells the master whether this device took the room it offered.
  Future<void> answerHandover({required bool accepted}) => _send(accepted
      ? const HandoverAcceptedMessage()
      : const HandoverCancelledMessage());

  /// "Pedir áudio" (VIS-29): one request, shown as sent at once. Nothing
  /// for a Cantor, a request already sent or audio already here.
  Future<void> requestAudio() async {
    if (_role != MemberRole.visitor || _audio != VisitorAudio.none) return;
    _audio = VisitorAudio.requested;
    _emit();
    if (!_accessKnown) {
      _requestHeld = true;
      return;
    }
    await _send(const AudioRequestMessage());
  }

  /// "Cancelar pedido" (VIS-30). A grant crossing it wins: the master drops
  /// the cancel and its access message sets the audio (Edge Case).
  Future<void> cancelAudioRequest() async {
    if (_audio != VisitorAudio.requested) return;
    _audio = VisitorAudio.none;
    _emit();
    if (_requestHeld) {
      _requestHeld = false;
      return;
    }
    await _send(const AudioRequestCancelledMessage());
  }

  /// "Tentar de novo" (REH-10): asks again only for what is missing.
  Future<void> retryLoad() async {
    final manifest = _manifest;
    if (_load != MemberLoad.failed || manifest == null) return;
    await _startPreparing(manifest);
  }

  /// "Reconectar agora" (REH-46): ends the wait for the next attempt.
  Future<void> reconnectNow() async {
    final wake = _wake;
    if (_connection == MemberConnection.offline &&
        wake != null &&
        !wake.isCompleted) {
      wake.complete();
    }
  }

  /// "Sair" (REH-56): tells the master, closes the connection and stops the
  /// audio. No return is tried afterwards.
  Future<void> leave() async {
    _stopReturning();
    await _send(const LeaveRoomMessage());
    await _controller.leaveRoom();
    await _engine.stop();
  }

  /// Tells the master the naipe chosen here (REH-34).
  Future<void> chooseNaipe(NaipeKey key) async {
    final manifest = _manifest;
    if (manifest == null) return;
    await _send(NaipeChoiceMessage(
      songId: manifest.songId,
      naipe: key.naipe,
      customNaipeName: key.customName,
      division: key.division,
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
      case final RoomEndedMessage m:
        unawaited(_onEnded(m.reason));
      case final HandoverOfferMessage m:
        unawaited(_onOffer(m.sealed));
      case HandoverCancelledMessage():
        if (!_offerCancels.isClosed) _offerCancels.add(const Unit());
      case final MasterChangedMessage m:
        _onMasterChanged(m);
      case final RoomAccessMessage m:
        _onAccess(m);
      default:
        return;
    }
  }

  // --- Following the room ---------------------------------------------------

  /// A state for the song loaded here goes to the engine (REH-20/22/24);
  /// the applier drops repeated or older ones. A loop past the end of the
  /// loaded song is ignored (CTL-12).
  void _onState(RoomPlaybackState state) {
    final manifest = _manifest;
    if (manifest == null ||
        state.songId != manifest.songId ||
        state.songRevision != manifest.songRevision) {
      return;
    }
    final durationMs = _engine.durationMs ?? 0;
    // Without audio the engine may still hold an older song (VIS-49).
    final followsEngine = _load != MemberLoad.noAudio;
    if (_load == MemberLoad.ready &&
        state.hasLoop &&
        state.loopEndMs! > durationMs) {
      return;
    }
    final current = _state;
    if (current == null || state.stateRevision > current.stateRevision) {
      _state = state;
      _emit();
    }
    if (followsEngine) unawaited(_applier.apply(state));
  }

  /// The role and audio the master decided (AD-020). A grant prepares the
  /// song waiting without audio (VIS-32); a refusal or a dropped request
  /// goes back to none (VIS-33/52). A song already here stays playable.
  void _onAccess(RoomAccessMessage m) {
    _accessKnown = true;
    final held = _requestHeld;
    _requestHeld = false;
    _role = m.role;
    final manifest = _manifest;
    switch (m.audio) {
      case AudioAccessGrant.granted:
        _audio = VisitorAudio.granted;
        if (manifest != null && _load == MemberLoad.noAudio) {
          unawaited(_startPreparing(manifest));
        }
      case AudioAccessGrant.none || AudioAccessGrant.refused:
        if (_audio != VisitorAudio.ownSong) _audio = VisitorAudio.none;
        if (m.audio == AudioAccessGrant.refused && !_audioRefusals.isClosed) {
          _audioRefusals.add(const Unit());
        }
    }
    if (held && _role == MemberRole.visitor && _audio == VisitorAudio.none) {
      _audio = VisitorAudio.requested;
      unawaited(_send(const AudioRequestMessage()));
    }
    _emit();
  }

  void _heard() {
    _lastHeardMs = _nowMs();
    if (_connection == MemberConnection.weak) {
      _connection = MemberConnection.synced;
      _emit();
    }
  }

  void _checkSilence() {
    if (_changingMaster) return;
    final listening = _connection == MemberConnection.synced ||
        _connection == MemberConnection.weak;
    if (!listening) return;
    final silentMs = _nowMs() - _lastHeardMs;
    if (silentMs >= lostAfterMs) {
      // The socket may never close after a Wi‑Fi drop; the first attempt
      // to return closes it (REH-72).
      _lost();
    } else if (_connection == MemberConnection.synced &&
        silentMs >= weakAfterMs) {
      _connection = MemberConnection.weak;
      _emit();
    }
  }

  // --- Away from the room ---------------------------------------------------

  /// The connection dropped without "room ended": the engine is left alone
  /// (REH-45) and the member tries to return (REH-46).
  void _lost() {
    if (_closed || _changingMaster || _connection == MemberConnection.offline) {
      return;
    }
    _connection = MemberConnection.offline;
    _policy = ReconnectPolicy(lostAtMs: _nowMs());
    _emit();
    unawaited(_returnToRoom(_policy!));
  }

  /// One attempt after another, [ReconnectPolicy.retryDelay] apart, each
  /// waiting up to [ReconnectPolicy.attemptTimeout], for 2 min (REH-46/50).
  /// Back in, the master sends the song again and, once ready, the room
  /// state (REH-49).
  Future<void> _returnToRoom(ReconnectPolicy policy) async {
    _accessKnown = false; // this master, or the new one, tells it again
    while (!_closed && _policy == policy) {
      if (policy.expired(_nowMs())) return _endReturn(policy, null);
      final result = await _controller.rejoin(
        timeout: _attemptTimeout ?? policy.attemptTimeout,
      );
      if (_closed || _policy != policy) return;
      final code = result.when(success: (_) => null, failure: (f) => f.code);
      if (code == null) return _endReturn(policy, MemberConnection.synced);
      if (code == 'session.rejoin-refused' && !_changingMaster) {
        return _endReturn(policy, null);
      }
      final wake = _wake = Completer<void>();
      final timer = Timer(_retryDelay ?? policy.retryDelay, () {
        if (!wake.isCompleted) wake.complete();
      });
      await wake.future;
      timer.cancel();
      if (_closed || _policy != policy) return;
      policy.nextAttempt();
      _emit();
    }
  }

  /// [to] = synced when back in; `null` = the return failed.
  void _endReturn(ReconnectPolicy policy, MemberConnection? to) {
    if (_policy != policy) return;
    final changingMaster = _changingMaster;
    _changingMaster = false;
    if (to == MemberConnection.synced) {
      _policy = null;
      _lastHeardMs = _nowMs();
      // After a master change the state revision is the same: nothing to
      // realign, and the engine must not restart (CTL-35).
      if (!changingMaster) unawaited(_applier.realign());
    }
    _connection = to ?? MemberConnection.rejoinFailed;
    _emit();
  }

  // --- Passar mestre -------------------------------------------------------

  Future<void> _onOffer(Uint8List sealed) async {
    final opened = await RoomHandover.open(_controller, sealed);
    final offer = opened.when<HandoverOffer?>(
      success: (o) => o,
      failure: (_) => null, // tampered: the master times out (CTL-42)
    );
    if (offer != null && !_offers.isClosed) _offers.add(offer);
  }

  /// The master passed the room on (CTL-35, CTL-37, CTL-40): this device
  /// returns to the new master with its one-time key, without stopping
  /// the audio, for up to 2 min.
  void _onMasterChanged(MasterChangedMessage m) {
    final key = _controller.handoverKey(
      m.nonce,
      DeviceId(m.newMasterDeviceId),
    );
    if (_closed || key == null) return;
    _controller.expectHandover(generation: m.generation, key: key);
    _masterName = m.newMasterName;
    _startChangingMaster();
    if (!_masterChanges.isClosed) _masterChanges.add(m.newMasterName);
  }

  void _startChangingMaster() {
    _changingMaster = true;
    final policy = _policy = ReconnectPolicy(lostAtMs: _nowMs());
    _emit();
    unawaited(_returnToRoom(policy));
  }

  /// "O Mestre encerrou a sala." (REH-55) or closed for inactivity
  /// (CTL-29): the audio stops and no return is tried.
  Future<void> _onEnded(RoomEndReason reason) async {
    _stopReturning();
    _connection = MemberConnection.ended;
    _endReason = reason;
    _emit();
    await _controller.leaveRoom();
    await _engine.stop();
  }

  void _stopReturning() {
    _closed = true;
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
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
    if (replaced && _audio == VisitorAudio.ownSong) _audio = VisitorAudio.none;
    _load = MemberLoad.loading;
    _failureCode = null;
    _clickFailed = false;
    _emit();
    final valid = RoomSongManifest.validate(manifest);
    if (valid.isFailure) {
      return _fail(manifest, preparation, 'room.manifest-invalid');
    }
    final paths = _pathsOf(manifest);
    if (!_hasAudio) {
      final here = await _hasEveryFile(manifest, paths);
      if (preparation != _preparation) return;
      // A grant may have come during the check: then it loads as granted.
      if (!_hasAudio) {
        if (!here) {
          _load = MemberLoad.noAudio;
          return _emit();
        }
        _audio = VisitorAudio.ownSong;
      }
    }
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

  /// Every track's file is already here (VIS-47); some is not all (VIS-50).
  Future<bool> _hasEveryFile(
    RoomSongManifest manifest,
    Map<String, String> paths,
  ) async {
    for (final t in manifest.tracks) {
      if (!await File(paths[t.trackId]!).exists()) return false;
    }
    return true;
  }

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
    await _loadClick(song);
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

  /// Loads the click before any state plays, so it starts aligned; a click
  /// that fails leaves the voices playing and the singer ready (CTL-16,
  /// CTL-19).
  Future<void> _loadClick(Song song) async {
    final builder = _clickBuilder;
    if (builder == null || song.metronomeConfig == null) return;
    _clickFailed = !await RoomClickTrack.load(_engine, builder, song);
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

  /// A write to a connection the master already closed (room ended or
  /// passed on in the middle) fails in the transport: the connection is
  /// gone, and its close or "room ended" says what comes next.
  Future<void> _send(RoomApplicationMessage message) async {
    try {
      await _controller.sendEnvelope(message.encode());
    } on Object {
      return;
    }
  }

  void _emit() {
    if (!_views.isClosed) _views.add(current);
  }

  void dispose() {
    _stopReturning();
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
    unawaited(_offers.close());
    unawaited(_offerCancels.close());
    unawaited(_masterChanges.close());
    unawaited(_audioRefusals.close());
  }
}
