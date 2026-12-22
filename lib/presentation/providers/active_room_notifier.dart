import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../data/rehearsal_room/received_song_store.dart';
import '../../data/rehearsal_room/rehearsal_host.dart';
import '../../data/rehearsal_room/rehearsal_member.dart';
import '../../data/session/room_application_message.dart';
import '../../data/session/room_session_controller.dart';
import '../../data/transfer/chunked_file_receiver.dart';
import '../../data/transfer/chunked_file_sender.dart';
import '../../data/transfer/library_storage_paths.dart';
import '../../domain/audio/audio_playback_engine.dart';
import '../../domain/audio/click_track_builder.dart';
import '../../domain/core/failures.dart';
import '../../domain/core/result.dart';
import '../../domain/core/unit.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/local_profile_repository.dart';
import '../../domain/rehearsal_room/room_playback_state.dart';
import '../../domain/session/ids.dart';
import '../../domain/session/participant_session.dart' show MemberRole;
import '../../domain/session/room.dart';
import '../../domain/session/room_discovery.dart';
import '../../domain/session/room_entry_rules.dart';
import '../../domain/session/room_session_state_machine.dart';
import 'audio_playback_engine_provider.dart';
import 'click_track_builder_provider.dart';
import 'room_exit_notice.dart';
import 'room_listening.dart';
import 'room_providers.dart';
import 'song_repository_provider.dart';
import 'track_upload_providers.dart';

enum RoomRole { host, member }

/// The one room this device is in (ROOM-47).
class ActiveRoom {
  final RoomRole role;
  final RoomSessionController controller;
  final RoomId roomId;

  /// The room's code; known only to the host.
  final String? code;
  final String masterName;
  final String? songId;
  final String? songName;

  /// The rehearsal: the master's [host] or the singer's [member]; none when
  /// the notifier was built without [RoomRehearsals].
  final RehearsalHost? host;
  final RehearsalMember? member;

  /// What this device hears of the room: one per room, kept across the
  /// master and singer screens (CTL-36) and disposed with the room; none
  /// without [RoomRehearsals].
  final RoomListening? listening;

  const ActiveRoom({
    required this.role,
    required this.controller,
    required this.roomId,
    required this.masterName,
    this.code,
    this.songId,
    this.songName,
    this.host,
    this.member,
    this.listening,
  });

  ActiveRoom withSong(String? song, {String? id}) => ActiveRoom(
        role: role,
        controller: controller,
        roomId: roomId,
        masterName: masterName,
        code: code,
        songId: id,
        songName: song,
        host: host,
        member: member,
        listening: listening,
      );
}

/// Builds the rehearsal of a room on this device's engine and library.
class RoomRehearsals {
  RoomRehearsals({
    required this.engine,
    required ReceivedSongStore store,
    required this.storageRoot,
    ClickTrackBuilder? clickBuilder,
    Duration? probeInterval,
    Duration? probeTimeout,
    Duration? handoverTimeout,
    this.handoverConfirmTimeout = defaultHandoverConfirmTimeout,
  })  : _store = store,
        _clickBuilder = clickBuilder,
        _probeInterval = probeInterval,
        _probeTimeout = probeTimeout,
        _handoverTimeout = handoverTimeout;

  /// The old master answers within its handover timeout and then tells
  /// everyone, bounded by the same timeout, before it closes the old
  /// connection: two of them, plus a margin.
  static const defaultHandoverConfirmTimeout = Duration(seconds: 25);

  final AudioPlaybackEngine engine;
  final ReceivedSongStore _store;

  /// Loads the room click with every song (CTL-16); none loads no click.
  final ClickTrackBuilder? _clickBuilder;

  /// Null keeps the host's own values (REH-42); tests pass short ones.
  final Duration? _probeInterval;
  final Duration? _probeTimeout;

  /// Null keeps the host's own value (CTL-39); tests pass short ones.
  final Duration? _handoverTimeout;

  /// How long the new master waits, after "accepted", for the old master
  /// to close the old connection (the swap is confirmed) before it gives
  /// the room back (design, CTL-39).
  final Duration handoverConfirmTimeout;

  /// Where received tracks are kept (`library/tracks/`).
  final Future<Directory> Function() storageRoot;

  RehearsalHost host(RoomSessionController controller) => RehearsalHost(
        controller: controller,
        engine: engine,
        sender: ChunkedFileSender(controller: controller),
        clickBuilder: _clickBuilder,
        probeInterval: _probeInterval ?? RehearsalHost.defaultProbeInterval,
        probeTimeout: _probeTimeout ?? RehearsalHost.defaultProbeTimeout,
        handoverTimeout:
            _handoverTimeout ?? RoomSessionStateMachine.handshakeTtl,
      );

  /// The new master after "Passar mestre" (CTL-34): the room of [offer]
  /// continues on [controller] with the song [from] already loaded here.
  RehearsalHost adoptHost(
    RoomSessionController controller, {
    required HandoverOffer offer,
    required RehearsalMemberView from,
  }) =>
      RehearsalHost.adopt(
        controller: controller,
        engine: engine,
        sender: ChunkedFileSender(controller: controller),
        song: from.song,
        manifest: from.manifest,
        state: offer.state,
        people: [...offer.people, offer.formerMaster],
        clickFailed: from.clickFailed,
        clickBuilder: _clickBuilder,
        probeInterval: _probeInterval ?? RehearsalHost.defaultProbeInterval,
        probeTimeout: _probeTimeout ?? RehearsalHost.defaultProbeTimeout,
      );

  /// The old master after "Passar mestre" (CTL-36): a singer of the new
  /// master on [controller], returning with its one-time key.
  RehearsalMember adoptMember(
    RoomSessionController controller,
    Directory root,
    HostHandover handover,
  ) =>
      RehearsalMember.adopt(
        controller: controller,
        engine: engine,
        receiver: ChunkedFileReceiver(
          controller: controller,
          storageRoot: root,
          maxWholeTrackRetries: 0,
        ),
        store: _store,
        storageRoot: root,
        song: handover.song,
        manifest: handover.manifest,
        state: handover.state,
        roomId: handover.roomId,
        generation: handover.generation,
        key: handover.formerMasterKey,
        masterName: handover.newMasterName,
        clickFailed: handover.clickFailed,
        clickBuilder: _clickBuilder,
      );

  /// The chosen person after a late "accepted" (CTL-39): a singer of the
  /// old master again on [controller], with the song [from] still loaded
  /// and the room [state] its copy had.
  RehearsalMember resumeMember(
    RoomSessionController controller,
    Directory root,
    RehearsalMemberView from,
    RoomPlaybackState state,
  ) =>
      RehearsalMember.resume(
        controller: controller,
        engine: engine,
        receiver: ChunkedFileReceiver(
          controller: controller,
          storageRoot: root,
          maxWholeTrackRetries: 0,
        ),
        store: _store,
        storageRoot: root,
        song: from.song,
        manifest: from.manifest,
        state: state,
        masterName: from.masterName,
        clickFailed: from.clickFailed,
        clickBuilder: _clickBuilder,
      );

  /// The receiver never retries a whole track itself: the member asks the
  /// master again.
  Future<RehearsalMember> member(
    RoomSessionController controller, {
    MemberRole memberRole = MemberRole.singer,
  }) async {
    final root = await storageRoot();
    return RehearsalMember(
      controller: controller,
      memberRole: memberRole,
      engine: engine,
      receiver: ChunkedFileReceiver(
        controller: controller,
        storageRoot: root,
        maxWholeTrackRetries: 0,
      ),
      store: _store,
      storageRoot: root,
      clickBuilder: _clickBuilder,
    );
  }
}

/// Holds the active room and the controller used to look for one. Search
/// and request share a controller, since it remembers the rooms it found.
class ActiveRoomNotifier extends StateNotifier<ActiveRoom?> {
  ActiveRoomNotifier({
    required RoomSessionController Function(DeviceId self) newController,
    required LocalProfileRepository profiles,
    RoomRehearsals? rehearsals,
    void Function(String notice)? onExitNotice,
    void Function(String notice)? onRoleNotice,
  })  : _newController = newController,
        _profiles = profiles,
        _rehearsals = rehearsals,
        _onExitNotice = onExitNotice,
        _onRoleNotice = onRoleNotice,
        super(null);

  final RoomSessionController Function(DeviceId self) _newController;
  final LocalProfileRepository _profiles;
  final RoomRehearsals? _rehearsals;

  /// For the Biblioteca after the room closed itself (CTL-29).
  final void Function(String notice)? _onExitNotice;

  /// For the room screen after a role swap (CTL-37).
  final void Function(String notice)? _onRoleNotice;
  RoomSessionController? _searching;

  /// What this notifier follows of the active room's rehearsal.
  final _watching = <StreamSubscription<Object?>>[];

  /// The singer's rehearsal while a join is in flight: it listens before
  /// the handshake ends, since the song data follows right after it.
  RehearsalMember? _joining;

  /// Set while this device, the new master, waits for the old master to
  /// confirm the swap (CTL-39).
  _Confirmation? _confirmation;

  @visibleForTesting
  RehearsalMember? get pendingMember => _joining;

  /// Hosts a new room as [masterName] with [song] (or only a [songName]
  /// to announce), closing any room this device is in.
  Future<Result<ActiveRoom, Failure>> host({
    required String masterName,
    String? songName,
    Song? song,
  }) async {
    songName = song?.name ?? songName;
    await close();
    final controller = await _controllerForThisDevice();
    if (controller == null) {
      return Result.failure(StorageFailure(code: 'local_profile_read_failed'));
    }
    final created =
        await controller.createRoom(masterName: masterName, songName: songName);
    return created.when(
      success: (roomId) {
        final rehearsal = _rehearsals?.host(controller);
        final room = ActiveRoom(
          role: RoomRole.host,
          controller: controller,
          roomId: roomId,
          masterName: masterName,
          code: controller.roomCode,
          songId: song?.id,
          songName: songName,
          host: rehearsal,
          listening: _newListening(),
        );
        if (song != null && rehearsal != null) {
          unawaited(rehearsal.setSong(song));
        }
        if (mounted) _enter(room);
        return Result.success(room);
      },
      failure: (f) {
        controller.dispose();
        return Result.failure(f);
      },
    );
  }

  /// Picks the hosted room's song (ROOM-09, REH-14): the rehearsal loads it and
  /// sends it to everyone, and the room is announced with its name.
  /// Refused while the room plays; a song that does not open here is kept
  /// (`room.local-load-failed`, REH-70).
  Future<Result<Unit, Failure>> chooseSong(Song? song) async {
    final room = state;
    if (room == null || room.role != RoomRole.host) {
      return Result.failure(ValidationFailure(code: 'room.not-host'));
    }
    final rehearsal = room.host;
    if (rehearsal == null) {
      await room.controller.updateAnnouncement(songName: song?.name);
    }
    final chosen = await rehearsal?.setSong(song);
    final refused = chosen?.when<Failure?>(
      success: (_) => null,
      failure: (f) => f.code == 'room.local-load-failed' ? null : f,
    );
    if (refused != null) return Result.failure(refused);
    if (mounted && identical(state, room)) {
      state = room.withSong(song?.name, id: song?.id);
    }
    return chosen ?? const Result.success(Unit());
  }

  /// Starts looking for rooms, closing any room this device is in. The
  /// stream errors with a [NetworkFailure] when discovery is refused.
  Future<Result<Stream<DiscoveredRoom>, Failure>> search() async {
    await close();
    final controller = await _controllerForThisDevice();
    if (controller == null) {
      return Result.failure(StorageFailure(code: 'local_profile_read_failed'));
    }
    _searching = controller;
    return Result.success(controller.discoverRooms());
  }

  /// Asks [room] to let this device in with [code], as [memberRole]
  /// (VIS-03). On success the room becomes the active one.
  Future<JoinOutcome> join(
    DiscoveredRoom room,
    String code, {
    required String displayName,
    MemberRole memberRole = MemberRole.singer,
  }) async {
    final controller = _searching;
    if (controller == null) return JoinOutcome.connectionLost;
    _joining?.dispose();
    final member = _joining =
        await _rehearsals?.member(controller, memberRole: memberRole);
    if (!identical(_searching, controller)) {
      member?.dispose();
      return JoinOutcome.cancelled;
    }
    final result = await controller.requestJoin(
      room.id,
      code,
      displayName: displayName,
      memberRole: memberRole,
    );
    if (identical(_joining, member)) _joining = null;
    return result.when(
      success: (_) {
        if (!mounted || !identical(_searching, controller)) {
          member?.dispose();
          return JoinOutcome.cancelled;
        }
        _searching = null;
        _enter(ActiveRoom(
          role: RoomRole.member,
          controller: controller,
          roomId: room.id,
          masterName: room.masterName,
          songName: room.songName,
          member: member,
          listening: _newListening(),
        ));
        return JoinOutcome.joined;
      },
      failure: (f) {
        member?.dispose();
        return joinOutcomeFor(f);
      },
    );
  }

  /// "Passar mestre" to [to] (CTL-34, CTL-36): once [to] took the room,
  /// this device stays in it as a singer of [to], with the same listening
  /// and without touching the engine. Fails with `room.handover-failed`
  /// when [to] did not take it (CTL-39); this device is then still the
  /// master.
  Future<Result<Unit, Failure>> handOver(ParticipantId to) async {
    final room = state;
    final host = room?.host;
    final rehearsals = _rehearsals;
    if (room == null ||
        room.role != RoomRole.host ||
        host == null ||
        rehearsals == null) {
      return Result.failure(ValidationFailure(code: 'room.not-host'));
    }
    final next = await _controllerForThisDevice();
    if (next == null) {
      return Result.failure(StorageFailure(code: 'local_profile_read_failed'));
    }
    final root = await rehearsals.storageRoot();
    final swapped = Completer<HostHandover>();
    final swaps = host.handovers.listen(swapped.complete);
    final passed = await host.handOver(
      to,
      myName: room.masterName,
      myNaipe: room.listening?.state.naipe,
    );
    final failure =
        passed.when<Failure?>(success: (_) => null, failure: (f) => f);
    if (failure != null) {
      await swaps.cancel();
      next.dispose();
      return Result.failure(failure);
    }
    final handover = await swapped.future;
    await swaps.cancel();
    // One synchronous step: the host's applier stops repeating the loop
    // just as the member's takes over (design, shared engine).
    host.dispose();
    final member = rehearsals.adoptMember(next, root, handover);
    _unwatch();
    room.controller.dispose();
    _enter(ActiveRoom(
      role: RoomRole.member,
      controller: next,
      roomId: handover.roomId,
      masterName: handover.newMasterName,
      songId: room.songId,
      songName: room.songName,
      member: member,
      listening: room.listening,
    ));
    _onRoleNotice?.call(l10nPtBr.roleNoticeNewMaster(handover.newMasterName));
    return const Result.success(Unit());
  }

  /// The master offered this device the room (CTL-34): it hosts the same
  /// room for everyone in [offer], answers, and becomes the master with
  /// the same listening and without touching the engine. A room it cannot
  /// host, or an offer called off meanwhile, leaves it a singer (CTL-39).
  /// After answering it waits for the old master to confirm the swap
  /// ([_awaitConfirmation]).
  Future<void> _takeOver(HandoverOffer offer) async {
    final room = state;
    final old = room?.member;
    final rehearsals = _rehearsals;
    if (room == null || old == null || rehearsals == null) return;
    // Read on the old connection, not on the member: the member is gone
    // once this device answered, and a cancel can still come (CTL-39).
    final cancels = _cancelsOn(room.controller);
    var cancelled = false;
    final whileCreating = cancels.listen((_) => cancelled = true);
    final root = await rehearsals.storageRoot();
    final controller = await _controllerForThisDevice();
    final created = await controller?.createRoom(
      masterName: offer.newMasterName,
      songName: old.current.manifest?.name,
      id: RoomId(offer.roomId),
      code: offer.code,
      generation: offer.generation,
      returning: [
        for (final p in [...offer.people, offer.formerMaster])
          ReturningPerson(
            id: ParticipantId(p.deviceId),
            displayName: p.name,
            key: p.key,
            memberRole: p.memberRole,
          ),
      ],
    );
    await whileCreating.cancel();
    final hosting = created?.isSuccess ?? false;
    if (controller == null ||
        !hosting ||
        cancelled ||
        !mounted ||
        !identical(state, room)) {
      if (hosting) await controller?.endRoom();
      controller?.dispose();
      if (!cancelled && identical(state, room)) {
        await old.answerHandover(accepted: false);
      }
      return;
    }
    // One synchronous step: the member's applier stops repeating the loop
    // just as the host's takes over (design, shared engine).
    final from = old.current;
    final host = rehearsals.adoptHost(controller, offer: offer, from: from);
    final answered = old.answerHandover(accepted: true);
    _unwatch();
    old.dispose();
    final manifest = host.current.song == null ? null : from.manifest;
    final hosted = ActiveRoom(
      role: RoomRole.host,
      controller: controller,
      roomId: RoomId(offer.roomId),
      masterName: offer.newMasterName,
      code: controller.roomCode,
      songId: manifest?.songId,
      songName: manifest?.name,
      host: host,
      listening: room.listening,
    );
    _enter(hosted);
    _awaitConfirmation(
      former: room,
      hosted: hosted,
      from: from,
      root: root,
      cancels: cancels,
    );
    _onRoleNotice?.call(l10nPtBr.roleNoticeYouAreMaster);
    await answered;
  }

  /// "HandoverCancelled" from the master on [controller].
  Stream<Unit> _cancelsOn(RoomSessionController controller) =>
      controller.applicationMessages
          .where((event) => RoomApplicationMessage.tryDecode(event.$2)
              is HandoverCancelledMessage)
          .map((_) => const Unit());

  /// After "accepted" (design, CTL-39): the old master closing the old
  /// connection confirms the swap. A cancel (the answer came after its
  /// timeout) or no close within [RoomRehearsals.handoverConfirmTimeout]
  /// gives the room back: this device closes its copy and returns to the
  /// old master as a singer, with the same listening.
  void _awaitConfirmation({
    required ActiveRoom former,
    required ActiveRoom hosted,
    required RehearsalMemberView from,
    required Directory root,
    required Stream<Unit> cancels,
  }) {
    final waiting = _Confirmation(former.controller);
    _confirmation = waiting;
    void giveBack() {
      if (!identical(_confirmation, waiting)) return;
      _confirmation = null;
      waiting.stop();
      _giveBack(former: former, hosted: hosted, from: from, root: root);
    }

    waiting
      ..subscriptions.add(cancels.listen((_) => giveBack()))
      ..subscriptions.add(former.controller.masterConnectionLost.listen((_) {
        if (!identical(_confirmation, waiting)) return;
        _confirmation = null;
        waiting
          ..stop()
          ..controller.dispose();
      }))
      ..timer = Timer(_rehearsals!.handoverConfirmTimeout, giveBack);
  }

  void _giveBack({
    required ActiveRoom former,
    required ActiveRoom hosted,
    required RehearsalMemberView from,
    required Directory root,
  }) {
    final rehearsals = _rehearsals;
    final host = hosted.host;
    if (!mounted ||
        !identical(state, hosted) ||
        rehearsals == null ||
        host == null) {
      former.controller.dispose();
      return;
    }
    // One synchronous step, as in the swap (design, shared engine).
    final roomState = host.current.state;
    host.dispose();
    final member = rehearsals.resumeMember(
      former.controller,
      root,
      from,
      roomState,
    );
    _enter(ActiveRoom(
      role: RoomRole.member,
      controller: former.controller,
      roomId: former.roomId,
      masterName: former.masterName,
      songId: former.songId,
      songName: former.songName,
      member: member,
      listening: hosted.listening,
    ));
    unawaited(() async {
      await hosted.controller.endRoom();
      hosted.controller.dispose();
    }());
  }

  /// Follows the room's rehearsal: an offer of the room (singer) and the
  /// room closing itself (both).
  void _enter(ActiveRoom room) {
    _unwatch();
    state = room;
    final host = room.host;
    final member = room.member;
    if (host != null) {
      _watching.add(room.controller.snapshots.listen((snapshot) {
        if (snapshot.room.state == RoomLifecycle.ended &&
            host.current.endedForInactivity) {
          _onExitNotice?.call(roomIdleClosedNotice);
          _drop();
        }
      }));
    }
    if (member != null) {
      _watching
        ..add(member.handoverOffers.listen((o) => unawaited(_takeOver(o))))
        ..add(member.view.listen((view) {
          if (view.connection == MemberConnection.ended &&
              view.endReason == RoomEndReason.inactivity) {
            _onExitNotice?.call(roomIdleClosedNotice);
          }
        }));
    }
  }

  void _unwatch() {
    for (final subscription in _watching) {
      unawaited(subscription.cancel());
    }
    _watching.clear();
  }

  /// The room already ended here (CTL-29): release it, telling nobody.
  void _drop() {
    final room = state;
    if (room == null) return;
    _unwatch();
    room.host?.dispose();
    room.member?.dispose();
    room.listening?.dispose();
    room.controller.dispose();
    if (mounted) state = null;
  }

  /// "Cancelar pedido" (ROOM-30).
  Future<void> cancelJoin() async => _searching?.cancelJoin();

  /// Leaves or ends the active room and stops any search. After dispose
  /// there is nothing left to close (dispose already released it).
  Future<void> close() async {
    if (!mounted) return;
    _dropConfirmation();
    final room = state;
    if (room != null) {
      _unwatch();
      await _leave(room);
      room.host?.dispose();
      room.member?.dispose();
      room.listening?.dispose();
      room.controller.dispose();
      if (mounted) state = null;
    }
    final searching = _searching;
    _searching = null;
    if (searching != null) {
      await searching.cancelJoin();
      searching.dispose();
    }
  }

  /// The rehearsal tells the others and stops the audio (REH-54/56).
  Future<void> _leave(ActiveRoom room) async {
    final host = room.host;
    final member = room.member;
    if (host != null) {
      await host.end();
    } else if (member != null) {
      await member.leave();
    } else if (room.role == RoomRole.host) {
      await room.controller.endRoom();
    } else {
      await room.controller.leaveRoom();
    }
  }

  /// Stops waiting for the old master and lets its connection go.
  void _dropConfirmation() {
    final waiting = _confirmation;
    _confirmation = null;
    waiting
      ?..stop()
      ..controller.dispose();
  }

  RoomListening? _newListening() {
    final rehearsals = _rehearsals;
    return rehearsals == null ? null : RoomListening(engine: rehearsals.engine);
  }

  Future<RoomSessionController?> _controllerForThisDevice() async {
    final profile = await _profiles.load();
    return profile.when(
      success: (p) => _newController(DeviceId(p.deviceId)),
      failure: (_) => null,
    );
  }

  @override
  void dispose() {
    _dropConfirmation();
    _unwatch();
    final room = state;
    room?.host?.dispose();
    room?.member?.dispose();
    room?.listening?.dispose();
    room?.controller.dispose();
    _joining?.dispose();
    _searching?.dispose();
    super.dispose();
  }
}

/// The new master's wait for the old master to confirm the swap: the old
/// connection, what is read on it, and the deadline.
class _Confirmation {
  _Confirmation(this.controller);

  final RoomSessionController controller;
  final subscriptions = <StreamSubscription<Object?>>[];
  Timer? timer;

  void stop() {
    timer?.cancel();
    for (final subscription in subscriptions) {
      unawaited(subscription.cancel());
    }
  }
}

/// Where received tracks are kept. Overridden in tests.
final libraryStorageRootProvider = Provider<Future<Directory> Function()>(
  (ref) => LibraryStoragePaths.resolveLibraryRoot,
);

/// The rehearsal builder on the app's one engine (shared with the Modo
/// solo, which stays closed while a room is active).
final roomRehearsalsProvider = Provider<RoomRehearsals>(
  (ref) => RoomRehearsals(
    engine: ref.watch(audioPlaybackEngineProvider),
    store: ReceivedSongStore(
      songs: ref.watch(songRepositoryProvider),
      customNaipes: ref.watch(customNaipeRepositoryProvider),
    ),
    storageRoot: ref.watch(libraryStorageRootProvider),
    clickBuilder: ref.watch(clickTrackBuilderProvider),
  ),
);

final activeRoomProvider =
    StateNotifierProvider<ActiveRoomNotifier, ActiveRoom?>(
  (ref) => ActiveRoomNotifier(
    newController: ref.watch(roomControllerFactoryProvider),
    profiles: ref.watch(localProfileRepositoryProvider),
    rehearsals: ref.watch(roomRehearsalsProvider),
    onExitNotice: (notice) =>
        ref.read(roomExitNoticeProvider.notifier).state = notice,
    onRoleNotice: (notice) =>
        ref.read(roomRoleNoticeProvider.notifier).state = notice,
  ),
);
