import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cantae/domain/core/constant_time_equals.dart';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/session/envelope.dart';
import 'package:cantae/domain/session/envelope_authenticator.dart';
import 'package:cantae/domain/session/handover_secrets.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/domain/session/room_entry_rules.dart';
import 'package:cantae/domain/session/room_session_snapshot.dart';
import 'package:cantae/domain/session/room_session_state_machine.dart';
import 'package:cantae/domain/session/session_transport.dart';
import 'package:crypto/crypto.dart';

import 'frame_codec.dart';
import 'session_wire_message.dart';

class RoomSessionController {
  final SessionTransport _transport;
  final RoomDiscovery _discovery;
  final HandshakeService _handshakeService;
  final EnvelopeAuthenticator _authenticator;
  final DeviceId _selfDeviceId;
  final DateTime Function() _now;
  final Duration _tickInterval;
  final Random _random;

  RoomSessionStateMachine? _stateMachine;
  Timer? _tickTimer;

  final _snapshotsController =
      StreamController<RoomSessionSnapshot>.broadcast();
  RoomSessionSnapshot? _lastSnapshot;
  final _applicationMessagesController =
      StreamController<(ParticipantId, Uint8List)>.broadcast();
  final Map<RoomId, DiscoveredRoom> _knownRooms = {};

  /// Every transport subscription this controller opened; [dispose] cancels
  /// them so no frame is handled after the output streams close.
  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _disposed = false;
  final Map<ParticipantId, FrameReassembler> _reassemblers = {};

  // Master side: connection handle <-> admitted domain participant id.
  final Map<ParticipantId, ParticipantId> _connectionByParticipant = {};
  final Map<ParticipantId, ParticipantId> _participantByConnection = {};
  final Map<ParticipantId, EphemeralKeyPair> _pendingMasterKeyPairs = {};
  final Map<ParticipantId, int> _masterNextSequenceByParticipant = {};

  /// Master side: returns waiting for their proof, by connection (REH-47).
  final Map<ParticipantId, _PendingRejoin> _pendingRejoins = {};

  // Visitor side: this device's single connection to the master.
  ParticipantId? _masterConnection;
  Uint8List? _visitorSessionKey;
  int _visitorNextSequence = 0;
  int _visitorLastAcceptedFromMaster = -1;
  Completer<Result<Unit, Failure>>? _joinCompleter;
  Timer? _joinTimer;
  bool _listeningForMasterClose = false;
  final Duration _joinAnswerTimeout;
  final _masterLostController = StreamController<Unit>.broadcast();

  // Visitor side: what a return to the room needs (REH-47). Forgotten when
  // the person leaves on purpose.
  DiscoveredRoom? _lastRoom;
  Uint8List? _lastSessionKey;

  /// Set while a return waits for the master's challenge.
  Uint8List? _rejoinKey;

  /// After "Passar mestre" (AD-018): the oldest room generation a return
  /// accepts, and whether the last address is forgotten (the old master's).
  int _minGeneration = 0;
  bool _findRoomAgain = false;

  RoomSessionController({
    required SessionTransport transport,
    required RoomDiscovery discovery,
    required HandshakeService handshakeService,
    required DeviceId selfDeviceId,
    EnvelopeAuthenticator? authenticator,
    DateTime Function()? now,
    Duration tickInterval = const Duration(seconds: 5),
    Duration joinAnswerTimeout = const Duration(seconds: 75),
    Random? random,
  })  : _transport = transport,
        _joinAnswerTimeout = joinAnswerTimeout,
        _discovery = discovery,
        _handshakeService = handshakeService,
        _selfDeviceId = selfDeviceId,
        _authenticator = authenticator ?? EnvelopeAuthenticator(),
        _now = now ?? DateTime.now,
        _tickInterval = tickInterval,
        _random = random ?? Random.secure();

  Stream<RoomSessionSnapshot> get snapshots => _snapshotsController.stream;

  /// The most recently emitted [RoomSessionSnapshot], if any — lets a late
  /// subscriber (e.g. a room orchestrator constructed after the
  /// room's participants are already connected) read the current room state
  /// synchronously instead of waiting for the next broadcast-stream event,
  /// which `StreamController.broadcast()` never replays to new listeners.
  RoomSessionSnapshot? get currentSnapshot => _lastSnapshot;

  /// Emits (sender, payload) only after the inbound envelope has passed the
  /// existing verification gate — `acceptEnvelope` on the master side,
  /// `_authenticator.verify` on the visitor side. A rejected (bad HMAC,
  /// replay, or wrong-role) envelope never reaches this stream.
  Stream<(ParticipantId, Uint8List)> get applicationMessages =>
      _applicationMessagesController.stream;

  /// What this room tells the Wi‑Fi; never the code (NET-01).
  RoomAnnouncement? _announcement;

  /// The 4-digit code of the room this controller hosts, if any.
  String? get roomCode => _stateMachine?.room.code;

  /// The generation of the room this controller hosts (AD-018); 0 when it
  /// hosts none or the room was never handed over.
  int get roomGeneration => _announcement?.generation ?? 0;

  /// Hosts a room announced as [masterName]'s, with [songName] if chosen.
  /// Fails with the discovery's code when the room cannot be announced; a
  /// retry needs a new controller.
  ///
  /// After "Passar mestre" (AD-018) the new master hosts the same room: the
  /// same [id] and [code], the next [generation], and everyone who was in
  /// it [returning] with their one-time key, without a new approval.
  Future<Result<RoomId, Failure>> createRoom({
    String masterName = '',
    String? songName,
    RoomId? id,
    String? code,
    int generation = 0,
    List<ReturningPerson> returning = const [],
  }) async {
    await _transport.listen(0);
    final roomId = id ?? RoomId(_generateRoomId());
    final room = Room(
      id: roomId,
      code: code ?? _generateCode(),
      masterId: _selfDeviceId,
      state: RoomLifecycle.advertising,
    );
    final machine = _stateMachine = RoomSessionStateMachine(room: room);
    for (final person in returning) {
      machine.seedReturning(person.id, person.displayName, person.key, _now(),
          memberRole: person.memberRole);
    }
    _emitSnapshot();
    final announcement = RoomAnnouncement(
      masterName: masterName,
      songName: songName,
      generation: generation,
    );
    final advertised = await _discovery.advertise(
      roomId,
      _transport.boundPort,
      announcement,
    );
    final advertiseFailure = advertised.when<Failure?>(
      success: (_) => null,
      failure: (f) => f,
    );
    if (advertiseFailure != null) {
      _stateMachine = null;
      return Result.failure(advertiseFailure);
    }
    _announcement = announcement;

    _subscriptions
      ..add(_transport.incomingConnections.listen(_handleIncomingConnection))
      ..add(_transport.closedConnections.listen(_handleConnectionClosed));
    _startTicking();

    return Result.success(roomId);
  }

  /// Announces the room again with [songName] (ROOM-09). The Wi‑Fi sees
  /// the room leave and come back.
  Future<void> updateAnnouncement({String? songName}) async {
    final current = _announcement;
    final machine = _stateMachine;
    if (current == null || machine == null) return;
    final next = RoomAnnouncement(
      masterName: current.masterName,
      songName: songName,
      generation: current.generation,
    );
    await _discovery.stopAdvertising();
    await _discovery.advertise(machine.room.id, _transport.boundPort, next);
    _announcement = next;
  }

  /// Rooms on the Wi‑Fi. After "Passar mestre" the old and the new master
  /// announce the same room id for a moment (AD-018); the old master's
  /// record leaving does not hide the newer one.
  Stream<DiscoveredRoom> discoverRooms() {
    return _discovery.discover().where((room) {
      if (room.available) {
        _knownRooms[room.id] = room;
        return true;
      }
      final known = _knownRooms[room.id];
      if (known != null && known.generation > room.generation) return false;
      _knownRooms.remove(room.id);
      return true;
    });
  }

  /// Asks [room] to let this device in, as [displayName] in [memberRole]
  /// (VIS-03; the master decides the role). Completes with
  /// success once the secure connection is ready, or with the reason the
  /// request ended: the master's refusal code, `session.connect-failed`,
  /// `session.connection-lost`, `session.request-expired` (no answer in
  /// [_joinAnswerTimeout]) or `session.join-cancelled`. A refused request
  /// leaves the controller ready to ask another room.
  Future<Result<Unit, Failure>> requestJoin(
    RoomId room,
    String code, {
    String displayName = '',
    MemberRole memberRole = MemberRole.singer,
  }) async {
    final discovered = _knownRooms[room];
    if (discovered == null) {
      return Result.failure(NotFoundFailure(code: 'session.room-not-found'));
    }
    _resetJoinerSide();
    _lastRoom = discovered;
    _lastSessionKey = null;
    _minGeneration = discovered.generation;
    _findRoomAgain = false;
    final completer = _joinCompleter = Completer<Result<Unit, Failure>>();
    _listenForMasterClose();

    final ParticipantId connection;
    try {
      connection = await _transport.connect(discovered.host, discovered.port);
    } on Object {
      _finishJoin(
          Result.failure(NetworkFailure(code: 'session.connect-failed')));
      return completer.future;
    }
    if (completer.isCompleted) {
      // Cancelled while connecting.
      unawaited(_transport.close(connection));
      return completer.future;
    }
    _attachMasterConnection(connection);
    _joinTimer = Timer(_joinAnswerTimeout, () {
      _finishJoin(
          Result.failure(NetworkFailure(code: 'session.request-expired')));
      _dropMasterConnection();
    });

    await _sendMessage(
      connection,
      JoinRequestMessage(
        deviceId: _selfDeviceId.value,
        code: code,
        displayName: displayName,
        memberRole: memberRole,
      ),
    );

    return completer.future;
  }

  /// Returns to the room this device dropped from (REH-46/47): connects to
  /// its last address, or finds the room again by its id, proves the
  /// previous session key and makes a new handshake. Completes with
  /// success once the new secure connection is ready, or with
  /// `session.rejoin-refused` (no room to return to, or the master said
  /// no), `session.rejoin-timeout` (nothing within [timeout]),
  /// `session.connect-failed` or `session.connection-lost`.
  Future<Result<Unit, Failure>> rejoin({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final target = _lastRoom;
    final key = _lastSessionKey;
    if (target == null || key == null) {
      return Result.failure(ValidationFailure(code: 'session.rejoin-refused'));
    }
    _resetJoinerSide();
    _rejoinKey = key;
    final completer = _joinCompleter = Completer<Result<Unit, Failure>>();
    _listenForMasterClose();
    _armRejoinTimer(timeout);

    final connection = await _connectToRoom(target, timeout);
    if (connection == null) {
      _finishJoin(
          Result.failure(NetworkFailure(code: 'session.connect-failed')));
      return completer.future;
    }
    if (completer.isCompleted) {
      unawaited(_transport.close(connection));
      return completer.future;
    }
    _attachMasterConnection(connection);
    await _sendMessage(
      connection,
      RejoinRequestMessage(deviceId: _selfDeviceId.value),
    );
    return completer.future;
  }

  /// The return gives up after [timeout] and closes its connection.
  void _armRejoinTimer(Duration timeout) {
    _joinTimer?.cancel();
    _joinTimer = Timer(timeout, () {
      _finishJoin(
          Result.failure(NetworkFailure(code: 'session.rejoin-timeout')));
      _dropMasterConnection();
    });
  }

  /// Connects to [room]; if its address no longer answers, looks for the
  /// same room id at another address (the master's Wi‑Fi address changed).
  /// After "Passar mestre" it goes straight to the search and takes only a
  /// record of the expected generation or newer (AD-018).
  Future<ParticipantId?> _connectToRoom(
    DiscoveredRoom room,
    Duration timeout,
  ) async {
    if (!_findRoomAgain) {
      try {
        return await _transport.connect(room.host, room.port);
      } on Object {
        // Old address gone; try to find the room again below.
      }
    }
    final DiscoveredRoom moved;
    try {
      moved = await _discovery
          .discover()
          .firstWhere((r) =>
              r.id == room.id &&
              r.available &&
              r.generation >= _minGeneration &&
              (_findRoomAgain || r.host != room.host || r.port != room.port))
          .timeout(timeout);
    } on Object {
      return null;
    }
    _lastRoom = moved;
    try {
      return await _transport.connect(moved.host, moved.port);
    } on Object {
      return null;
    }
  }

  void _attachMasterConnection(ParticipantId connection) {
    _masterConnection = connection;
    _subscriptions.add(_transport.receive(connection).listen((chunk) {
      for (final frame in _reassemble(connection, chunk)) {
        if (connection != _masterConnection) return;
        final message = SessionWireMessage.tryDecode(frame);
        if (message != null) unawaited(_handleVisitorMessage(message));
      }
    }));
  }

  /// The master passed the room on (AD-018): the next [rejoin] looks for
  /// the room again, accepts only announcements of [generation] or newer,
  /// and proves the one-time [key]. [roomId] is needed only by a device
  /// that never joined through this controller (the old master turned
  /// singer); otherwise the room is the one this device was in.
  // SPEC_DEVIATION: design.md names only `generation` and `key`.
  // Reason: the old master's new joiner controller never joined, so it has
  // no room id of its own to return to.
  void expectHandover({
    required int generation,
    required Uint8List key,
    RoomId? roomId,
  }) {
    final id = roomId ?? _lastRoom?.id;
    if (id == null) return;
    _lastRoom = DiscoveredRoom(
      id: id,
      host: '',
      port: 0,
      generation: generation,
    );
    _lastSessionKey = key;
    _minGeneration = generation;
    _findRoomAgain = true;
  }

  /// This device's one-time key for the handover to [newMaster], from the
  /// current session key (AD-018); `null` when not in a room.
  Uint8List? handoverKey(Uint8List nonce, DeviceId newMaster) {
    final key = _visitorSessionKey;
    if (key == null) return null;
    return HandoverSecrets.personKey(key, nonce, newMaster.value);
  }

  /// Seals [bytes] so only the master can open them (AD-018).
  Future<Result<Uint8List, Failure>> sealForMaster(Uint8List bytes) async {
    final key = _visitorSessionKey;
    if (key == null) return _notConnected();
    return Result.success(await HandoverSecrets.seal(key, bytes));
  }

  /// Opens bytes the master sealed for this device; fails closed.
  Future<Result<Uint8List, Failure>> openFromMaster(Uint8List sealed) async {
    final key = _visitorSessionKey;
    if (key == null) return _notConnected();
    return HandoverSecrets.open(key, sealed);
  }

  /// "Cancelar pedido" (ROOM-30): ends a request still waiting.
  Future<void> cancelJoin() async {
    _finishJoin(
        Result.failure(ValidationFailure(code: 'session.join-cancelled')));
    _dropMasterConnection();
  }

  /// "Sair da sala" (ROOM-43): closes this device's connection to the master.
  /// Leaving on purpose is not reported on [masterConnectionLost].
  /// No return is possible afterwards (REH-48).
  Future<void> leaveRoom() async {
    _finishJoin(
        Result.failure(ValidationFailure(code: 'session.join-cancelled')));
    _dropMasterConnection();
    _visitorSessionKey = null;
    _lastRoom = null;
    _lastSessionKey = null;
    _rejoinKey = null;
  }

  /// Fires once when the master's connection closes after this device got
  /// in: the room ended or the network dropped (ROOM-44).
  Stream<Unit> get masterConnectionLost => _masterLostController.stream;

  void _finishJoin(Result<Unit, Failure> result) {
    _joinTimer?.cancel();
    _joinTimer = null;
    final completer = _joinCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  /// Forgets the previous request's connection and keys before a new one.
  void _resetJoinerSide() {
    _finishJoin(
        Result.failure(ValidationFailure(code: 'session.join-cancelled')));
    _dropMasterConnection();
    _visitorSessionKey = null;
    _rejoinKey = null;
    _visitorNextSequence = 0;
    _visitorLastAcceptedFromMaster = -1;
  }

  void _dropMasterConnection() {
    final connection = _masterConnection;
    _masterConnection = null;
    if (connection != null) unawaited(_transport.close(connection));
  }

  void _listenForMasterClose() {
    if (_listeningForMasterClose) return;
    _listeningForMasterClose = true;
    _subscriptions.add(_transport.closedConnections.listen((connection) {
      if (connection != _masterConnection) return;
      final wasIn = _joinCompleter?.isCompleted ?? false;
      _finishJoin(
          Result.failure(NetworkFailure(code: 'session.connection-lost')));
      if (wasIn && _visitorSessionKey != null && !_disposed) {
        _visitorSessionKey = null;
        _masterLostController.add(const Unit());
      }
    }));
  }

  /// Signs and sends an application-level envelope from this visitor to the
  /// master (NET-10), advancing this visitor's own outgoing sequence number.
  Future<Result<Unit, Failure>> sendEnvelope(
    Uint8List payload, {
    bool requiresMasterRole = false,
  }) async {
    final sessionKey = _visitorSessionKey;
    final connection = _masterConnection;
    if (sessionKey == null || connection == null) {
      return Result.failure(
        NetworkFailure(code: 'session.handshake-failed'),
      );
    }
    final envelope = _authenticator.sign(
      ParticipantId(_selfDeviceId.value),
      _visitorNextSequence++,
      payload,
      sessionKey,
    );
    await _sendMessage(
      connection,
      EnvelopeMessage(
        requiresMasterRole: requiresMasterRole,
        senderId: envelope.senderId,
        sequence: envelope.sequence,
        hmac: envelope.hmac,
        payload: envelope.payload,
      ),
    );
    return const Result.success(Unit());
  }

  /// Master-side counterpart to the visitor's `sendEnvelope`: signs and sends
  /// an application-level envelope to exactly one connected participant,
  /// advancing that participant's own outgoing sequence number.
  Future<Result<Unit, Failure>> sendEnvelopeTo(
    ParticipantId participant,
    Uint8List payload, {
    bool requiresMasterRole = false,
  }) async {
    final session = _stateMachine?.participant(participant);
    final sessionKey = session?.sessionKey;
    final connection = _connectionByParticipant[participant];
    if (session == null ||
        session.state != ParticipantState.connected ||
        sessionKey == null ||
        connection == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }

    final sequence = _masterNextSequenceByParticipant[participant] ?? 0;
    _masterNextSequenceByParticipant[participant] = sequence + 1;
    final envelope = _authenticator.sign(
      ParticipantId(_selfDeviceId.value),
      sequence,
      payload,
      sessionKey,
    );
    await _sendMessage(
      connection,
      EnvelopeMessage(
        requiresMasterRole: requiresMasterRole,
        senderId: envelope.senderId,
        sequence: envelope.sequence,
        hmac: envelope.hmac,
        payload: envelope.payload,
      ),
    );
    return const Result.success(Unit());
  }

  /// Master-side broadcast: sends the same application-level envelope to
  /// every currently-connected participant, each signed with that
  /// participant's own session key and sequence counter.
  Future<void> broadcastEnvelope(
    Uint8List payload, {
    bool requiresMasterRole = false,
  }) async {
    final machine = _stateMachine;
    if (machine == null) {
      return;
    }
    final connected = machine.allParticipants
        .where((p) => p.state == ParticipantState.connected);
    for (final participant in connected) {
      await sendEnvelopeTo(
        participant.id,
        payload,
        requiresMasterRole: requiresMasterRole,
      );
    }
  }

  /// Test/debug only: this visitor's negotiated session key, for asserting
  /// both sides derived the same key.
  Uint8List? get debugSessionKey => _visitorSessionKey;

  /// Test/debug only: this visitor's connection handle to the master. The
  /// normal API (sendEnvelope) always produces well-formed frames; adversarial
  /// integration tests need this to craft malformed ones directly.
  ParticipantId? get debugMasterConnection => _masterConnection;

  /// Test/debug only: sends an arbitrary, already-built wire message over
  /// this visitor's connection to the master, bypassing sendEnvelope()'s
  /// signing/sequencing — used to simulate adversarial traffic.
  Future<void> debugSendRaw(SessionWireMessage message) {
    return _sendMessage(_masterConnection!, message);
  }

  /// Admits [id]; [asVisitor] admits a Cantor request as Visitante
  /// (VIS-11). A Visitante request is always admitted as Visitante.
  Future<Result<Unit, Failure>> approve(
    ParticipantId id, {
    bool asVisitor = false,
  }) {
    final result = _stateMachine!.approve(id, _now(), asVisitor: asVisitor);
    return result.when(
      success: _sendHandshakeInit,
      failure: (f) => Future.value(Result.failure(f)),
    );
  }

  Result<Unit, Failure> reject(ParticipantId id) {
    final result = _stateMachine!.reject(id);
    if (result.isSuccess) {
      unawaited(_refuseAndClose(id, 'session.rejected'));
      _emitSnapshot();
    }
    return result;
  }

  /// Refuses every request still waiting for approval with [reasonCode]
  /// (CTL-41: the master changed, so the approval is no longer theirs).
  void refusePending(String reasonCode) {
    final machine = _stateMachine;
    if (machine == null) return;
    for (final person in machine.allParticipants.toList()) {
      if (person.state != ParticipantState.pendingApproval) continue;
      machine.reject(person.id);
      unawaited(_refuseAndClose(person.id, reasonCode));
    }
    _emitSnapshot();
  }

  /// The one-time key [id] will prove to [newMaster] after "Passar mestre"
  /// (AD-018), from this room's session key with [id]; `null` when [id] is
  /// not connected.
  Uint8List? handoverKeyFor(
    ParticipantId id,
    Uint8List nonce,
    DeviceId newMaster,
  ) {
    final key = _connectedKey(id);
    if (key == null) return null;
    return HandoverSecrets.personKey(key, nonce, newMaster.value);
  }

  /// Seals [bytes] so only the connected [id] can open them (AD-018).
  Future<Result<Uint8List, Failure>> sealFor(
    ParticipantId id,
    Uint8List bytes,
  ) async {
    final key = _connectedKey(id);
    if (key == null) return _notConnected();
    return Result.success(await HandoverSecrets.seal(key, bytes));
  }

  /// Opens bytes the connected [id] sealed; fails closed.
  Future<Result<Uint8List, Failure>> openFrom(
    ParticipantId id,
    Uint8List sealed,
  ) async {
    final key = _connectedKey(id);
    if (key == null) return _notConnected();
    return HandoverSecrets.open(key, sealed);
  }

  Uint8List? _connectedKey(ParticipantId id) {
    final session = _stateMachine?.participant(id);
    if (session?.state != ParticipantState.connected) return null;
    return session?.sessionKey;
  }

  static Result<Uint8List, Failure> _notConnected() =>
      Result.failure(NotFoundFailure(code: 'session.participant-not-found'));

  /// The person left on purpose (REH-57): out at once, slot free, no return.
  Result<Unit, Failure> removeParticipant(ParticipantId id) {
    final machine = _stateMachine;
    if (machine == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    final result = machine.leave(id);
    if (result.isSuccess) {
      _closeConnectionFor(id);
      _emitSnapshot();
    }
    return result;
  }

  /// Tells a joiner why it is out (ROOM-13, ROOM-15), then closes. The
  /// connection leaves the maps first, so a tick during the send cannot
  /// close the socket under it.
  Future<void> _refuseAndClose(ParticipantId id, String reasonCode) async {
    final connection = _connectionByParticipant.remove(id);
    if (connection == null) return;
    _participantByConnection.remove(connection);
    try {
      await _sendMessage(
        connection,
        JoinRejectedMessage(reasonCode: reasonCode),
      );
    } on Object {
      // The joiner is already gone; closing below is all that is left.
    }
    unawaited(_transport.close(connection));
  }

  /// NET-20: transitions every participant to disconnected, closes every
  /// connection, and stops mDNS advertisement.
  Future<void> endRoom() async {
    _stateMachine?.endRoom();
    for (final connection in _connectionByParticipant.values.toList()) {
      unawaited(_transport.close(connection));
    }
    _connectionByParticipant.clear();
    _participantByConnection.clear();
    _tickTimer?.cancel();
    await _discovery.stopAdvertising();
    _emitSnapshot();
  }

  void _closeConnectionFor(ParticipantId id) {
    final connection = _connectionByParticipant.remove(id);
    if (connection != null) {
      _participantByConnection.remove(connection);
      unawaited(_transport.close(connection));
    }
  }

  Future<Result<Unit, Failure>> _sendHandshakeInit(ParticipantId id) async {
    final keyPair = await _handshakeService.generateEphemeralKeyPair();
    _pendingMasterKeyPairs[id] = keyPair;
    // A new channel (first join or a return) restarts its sequence.
    _masterNextSequenceByParticipant.remove(id);
    final connection = _connectionByParticipant[id];
    if (connection == null) {
      return Result.failure(
        NotFoundFailure(code: 'session.participant-not-found'),
      );
    }
    await _sendMessage(
      connection,
      HandshakeInitMessage(publicKey: keyPair.publicKeyBytes),
    );
    _emitSnapshot();
    return const Result.success(Unit());
  }

  void _handleIncomingConnection(ParticipantId connection) {
    _subscriptions.add(_transport.receive(connection).listen((chunk) {
      for (final frame in _reassemble(connection, chunk)) {
        final message = SessionWireMessage.tryDecode(frame);
        if (message != null) {
          unawaited(_handleMasterMessage(connection, message));
        }
      }
    }));
  }

  Future<void> _handleMasterMessage(
    ParticipantId connection,
    SessionWireMessage message,
  ) async {
    if (message is JoinRequestMessage) {
      final result = _stateMachine!.requestJoin(
        DeviceId(message.deviceId),
        message.code,
        _now(),
        displayName: sanitizeRemoteDisplayName(message.displayName),
        protocolVersion: message.protocolVersion,
        memberRole: message.memberRole,
      );
      if (result.isFailure) {
        result.when(
          success: (_) {},
          failure: (f) async {
            await _sendMessage(
              connection,
              JoinRejectedMessage(reasonCode: f.code),
            );
            await _transport.close(connection);
          },
        );
        return;
      }
      final participantId = ParticipantId(message.deviceId);
      _connectionByParticipant[participantId] = connection;
      _participantByConnection[connection] = participantId;
      _emitSnapshot();
      return;
    }

    if (message is RejoinRequestMessage) {
      _beginRejoin(connection, message);
      return;
    }

    if (message is RejoinProofMessage) {
      await _checkRejoinProof(connection, message);
      return;
    }

    if (message is HandshakeResponseMessage) {
      final participantId = _participantByConnection[connection];
      final keyPair = participantId == null
          ? null
          : _pendingMasterKeyPairs.remove(participantId);
      if (participantId == null || keyPair == null) {
        return;
      }
      final derived = await _handshakeService.deriveSessionKey(
        keyPair,
        message.publicKey,
      );
      derived.when(
        success: (key) {
          _stateMachine!.completeHandshake(participantId, key);
          _emitSnapshot();
        },
        failure: (_) {},
      );
      return;
    }

    if (message is EnvelopeMessage) {
      final envelope = Envelope(
        senderId: message.senderId,
        sequence: message.sequence,
        payload: message.payload,
        hmac: message.hmac,
      );
      final result = _stateMachine!.acceptEnvelope(
        envelope,
        _now(),
        requiresMasterRole: message.requiresMasterRole,
      );
      if (result.isSuccess) {
        _publishApplicationMessage(message.senderId, message.payload);
      }
      _emitSnapshot();
    }
  }

  Future<void> _handleVisitorMessage(SessionWireMessage message) async {
    if (message is JoinRejectedMessage) {
      _finishJoin(
        Result.failure(ValidationFailure(code: message.reasonCode)),
      );
      return;
    }

    if (message is RejoinChallengeMessage) {
      final key = _rejoinKey;
      final connection = _masterConnection;
      _rejoinKey = null;
      if (key == null || connection == null) return;
      // Once the proof is out the master may accept it at any time, and a
      // socket closed in the middle of the handshake shuts this device out
      // (AD-017). From here the return waits as long as the master waits
      // for a handshake.
      if (_joinTimer != null) {
        _armRejoinTimer(RoomSessionStateMachine.handshakeTtl);
      }
      await _sendMessage(
        connection,
        RejoinProofMessage(
          hmac: rejoinProof(key, message.nonce, _selfDeviceId.value),
        ),
      );
      return;
    }

    if (message is HandshakeInitMessage) {
      final keyPair = await _handshakeService.generateEphemeralKeyPair();
      final derived = await _handshakeService.deriveSessionKey(
        keyPair,
        message.publicKey,
      );
      await derived.when(
        success: (key) async {
          _visitorSessionKey = key;
          _lastSessionKey = key;
          // Back in: a later return tries this address first. Until then a
          // refused attempt (a stale host) searches the Wi‑Fi again.
          _findRoomAgain = false;
          await _sendMessage(
            _masterConnection!,
            HandshakeResponseMessage(publicKey: keyPair.publicKeyBytes),
          );
          _finishJoin(const Result.success(Unit()));
        },
        failure: (f) async {
          _finishJoin(Result.failure(f));
        },
      );
      return;
    }

    if (message is EnvelopeMessage) {
      final sessionKey = _visitorSessionKey;
      if (sessionKey == null) {
        return;
      }
      final envelope = Envelope(
        senderId: message.senderId,
        sequence: message.sequence,
        payload: message.payload,
        hmac: message.hmac,
      );
      final result = _authenticator.verify(
        envelope,
        sessionKey,
        _visitorLastAcceptedFromMaster,
      );
      result.when(
        success: (_) {
          _visitorLastAcceptedFromMaster = message.sequence;
          _publishApplicationMessage(message.senderId, message.payload);
        },
        failure: (_) {},
      );
    }
  }

  /// A device that dropped asks to return: challenge it with a fresh nonce,
  /// or refuse (REH-47, REH-48).
  void _beginRejoin(ParticipantId connection, RejoinRequestMessage message) {
    if (_participantByConnection.containsKey(connection)) return;
    final id = ParticipantId(message.deviceId);
    final begun =
        _stateMachine!.beginRejoin(id, message.protocolVersion, _now());
    final previousKey = begun.when<Uint8List?>(
      success: (key) => key,
      failure: (_) => null,
    );
    if (previousKey == null) {
      unawaited(_refuseRejoin(connection));
      return;
    }
    final nonce = Uint8List.fromList(
      List.generate(rejoinNonceLength, (_) => _random.nextInt(256)),
    );
    _pendingRejoins[connection] = _PendingRejoin(id, previousKey, nonce);
    unawaited(_sendMessage(connection, RejoinChallengeMessage(nonce: nonce)));
  }

  /// The proof matches the previous key: the device goes straight to the
  /// handshake, with no new approval. Anything else is refused.
  Future<void> _checkRejoinProof(
    ParticipantId connection,
    RejoinProofMessage message,
  ) async {
    final pending = _pendingRejoins.remove(connection);
    if (pending == null) return;
    final expected =
        rejoinProof(pending.previousKey, pending.nonce, pending.id.value);
    final proved = constantTimeEquals(expected, message.hmac);
    if (!proved || _stateMachine!.acceptRejoin(pending.id, _now()).isFailure) {
      await _refuseRejoin(connection);
      return;
    }
    // A stale socket of the same device (no close after a Wi‑Fi drop)
    // leaves the maps first, so its close does not make the device away.
    _closeConnectionFor(pending.id);
    _connectionByParticipant[pending.id] = connection;
    _participantByConnection[connection] = pending.id;
    await _sendHandshakeInit(pending.id);
  }

  Future<void> _refuseRejoin(ParticipantId connection) async {
    try {
      await _sendMessage(
        connection,
        const JoinRejectedMessage(reasonCode: 'session.rejoin-refused'),
      );
    } on Object {
      // Already gone; closing is all that is left.
    }
    unawaited(_transport.close(connection));
  }

  void _handleConnectionClosed(ParticipantId connection) {
    _pendingRejoins.remove(connection);
    final participantId = _participantByConnection.remove(connection);
    if (participantId != null) {
      _connectionByParticipant.remove(participantId);
      _stateMachine?.disconnect(participantId, _now());
      _emitSnapshot();
    }
  }

  List<Uint8List> _reassemble(ParticipantId connection, Uint8List chunk) {
    final reassembler = _reassemblers.putIfAbsent(
      connection,
      () => FrameReassembler(),
    );
    return reassembler.addChunk(chunk);
  }

  Future<void> _sendMessage(
    ParticipantId connection,
    SessionWireMessage message,
  ) {
    return _transport.send(connection, encodeFrame(message.encode()));
  }

  void _startTicking() {
    _tickTimer = Timer.periodic(_tickInterval, (_) {
      final pendingBefore = _pendingIds();
      _stateMachine?.tick(_now());
      _closeConnectionsForTerminatedParticipants(
          expiredRequests: pendingBefore);
      _emitSnapshot();
    });
  }

  /// NET-16/NET-07: tick() may silently move a participant to `expired` (30min
  /// inactivity) or `rejected` (a stalled handshake past its 10s timeout, or an
  /// expired pending-approval request past 60s) without the controller's
  /// knowledge — close their transport connection, if still open, when that
  /// happens so a TTL expiry actually drops the socket, not just the domain state.
  ///
  /// A request that was pending before this tick ([expiredRequests]) and is
  /// now terminal ran out of time: the joiner is told so (ROOM-35). A
  /// stalled handshake just closes.
  void _closeConnectionsForTerminatedParticipants({
    Set<ParticipantId> expiredRequests = const {},
  }) {
    final machine = _stateMachine;
    if (machine == null) {
      return;
    }
    for (final participant in machine.allParticipants) {
      final isTerminal = participant.state == ParticipantState.expired ||
          participant.state == ParticipantState.rejected;
      if (!isTerminal ||
          !_connectionByParticipant.containsKey(participant.id)) {
        continue;
      }
      if (expiredRequests.contains(participant.id)) {
        unawaited(_refuseAndClose(participant.id, 'session.request-expired'));
      } else {
        _closeConnectionFor(participant.id);
      }
    }
  }

  Set<ParticipantId> _pendingIds() => {
        for (final p
            in _stateMachine?.allParticipants ?? const <ParticipantSession>[])
          if (p.state == ParticipantState.pendingApproval) p.id,
      };

  /// A frame already being verified when [dispose] ran may finish after
  /// it; its result is dropped instead of added to a closed stream.
  void _publishApplicationMessage(ParticipantId sender, Uint8List payload) {
    if (_disposed) return;
    _applicationMessagesController.add((sender, payload));
  }

  void _emitSnapshot() {
    final machine = _stateMachine;
    if (machine == null || _disposed) {
      return;
    }
    final snapshot = RoomSessionSnapshot(
      room: machine.room,
      participants: machine.allParticipants,
    );
    _lastSnapshot = snapshot;
    _snapshotsController.add(snapshot);
  }

  String _generateRoomId() => List.generate(
        16,
        (_) => _random.nextInt(16).toRadixString(16),
      ).join();

  String _generateCode() => (1000 + _random.nextInt(9000)).toString();

  void dispose() {
    _disposed = true;
    _tickTimer?.cancel();
    _joinTimer?.cancel();
    unawaited(_masterLostController.close());
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    unawaited(_snapshotsController.close());
    unawaited(_applicationMessagesController.close());
  }
}

/// `HMAC-SHA-256(previousKey, nonce ‖ deviceId)`: proves the returning
/// device held the dropped connection's key (AD-017).
Uint8List rejoinProof(
        Uint8List previousKey, Uint8List nonce, String deviceId) =>
    Uint8List.fromList(
      Hmac(sha256, previousKey)
          .convert([...nonce, ...utf8.encode(deviceId)]).bytes,
    );

/// Someone the new master expects back after "Passar mestre" (AD-018).
class ReturningPerson {
  const ReturningPerson({
    required this.id,
    required this.displayName,
    required this.key,
    this.memberRole = MemberRole.singer,
  });

  final ParticipantId id;
  final String displayName;

  /// The room role the person had with the old master (VIS-51).
  final MemberRole memberRole;

  /// The one-time key the person proves on return.
  final Uint8List key;
}

class _PendingRejoin {
  const _PendingRejoin(this.id, this.previousKey, this.nonce);

  final ParticipantId id;
  final Uint8List previousKey;
  final Uint8List nonce;
}
