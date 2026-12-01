import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rehearsal_room/received_song_store.dart';
import '../../data/rehearsal_room/rehearsal_host.dart';
import '../../data/rehearsal_room/rehearsal_member.dart';
import '../../data/session/room_session_controller.dart';
import '../../data/transfer/chunked_file_receiver.dart';
import '../../data/transfer/chunked_file_sender.dart';
import '../../data/transfer/library_storage_paths.dart';
import '../../domain/audio/audio_playback_engine.dart';
import '../../domain/core/failures.dart';
import '../../domain/core/result.dart';
import '../../domain/core/unit.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/local_profile_repository.dart';
import '../../domain/session/ids.dart';
import '../../domain/session/room_discovery.dart';
import '../../domain/session/room_entry_rules.dart';
import 'audio_playback_engine_provider.dart';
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
    Duration? probeInterval,
    Duration? probeTimeout,
  })  : _store = store,
        _probeInterval = probeInterval,
        _probeTimeout = probeTimeout;

  final AudioPlaybackEngine engine;
  final ReceivedSongStore _store;

  /// Null keeps the host's own values (REH-42); tests pass short ones.
  final Duration? _probeInterval;
  final Duration? _probeTimeout;

  /// Where received tracks are kept (`library/tracks/`).
  final Future<Directory> Function() storageRoot;

  RehearsalHost host(RoomSessionController controller) => RehearsalHost(
        controller: controller,
        engine: engine,
        sender: ChunkedFileSender(controller: controller),
        probeInterval: _probeInterval ?? RehearsalHost.defaultProbeInterval,
        probeTimeout: _probeTimeout ?? RehearsalHost.defaultProbeTimeout,
      );

  /// The receiver never retries a whole track itself: the member asks the
  /// master again.
  Future<RehearsalMember> member(RoomSessionController controller) async {
    final root = await storageRoot();
    return RehearsalMember(
      controller: controller,
      engine: engine,
      receiver: ChunkedFileReceiver(
        controller: controller,
        storageRoot: root,
        maxWholeTrackRetries: 0,
      ),
      store: _store,
      storageRoot: root,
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
  })  : _newController = newController,
        _profiles = profiles,
        _rehearsals = rehearsals,
        super(null);

  final RoomSessionController Function(DeviceId self) _newController;
  final LocalProfileRepository _profiles;
  final RoomRehearsals? _rehearsals;
  RoomSessionController? _searching;

  /// The singer's rehearsal while a join is in flight: it listens before
  /// the handshake ends, since the song data follows right after it.
  RehearsalMember? _joining;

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
        if (mounted) state = room;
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

  /// Asks [room] to let this device in with [code]. On success the room
  /// becomes the active one.
  Future<JoinOutcome> join(
    DiscoveredRoom room,
    String code, {
    required String displayName,
  }) async {
    final controller = _searching;
    if (controller == null) return JoinOutcome.connectionLost;
    _joining?.dispose();
    final member = _joining = await _rehearsals?.member(controller);
    if (!identical(_searching, controller)) {
      member?.dispose();
      return JoinOutcome.cancelled;
    }
    final result =
        await controller.requestJoin(room.id, code, displayName: displayName);
    if (identical(_joining, member)) _joining = null;
    return result.when(
      success: (_) {
        if (!mounted || !identical(_searching, controller)) {
          member?.dispose();
          return JoinOutcome.cancelled;
        }
        _searching = null;
        state = ActiveRoom(
          role: RoomRole.member,
          controller: controller,
          roomId: room.id,
          masterName: room.masterName,
          songName: room.songName,
          member: member,
          listening: _newListening(),
        );
        return JoinOutcome.joined;
      },
      failure: (f) {
        member?.dispose();
        return joinOutcomeFor(f);
      },
    );
  }

  /// "Cancelar pedido" (ROOM-30).
  Future<void> cancelJoin() async => _searching?.cancelJoin();

  /// Leaves or ends the active room and stops any search. After dispose
  /// there is nothing left to close (dispose already released it).
  Future<void> close() async {
    if (!mounted) return;
    final room = state;
    if (room != null) {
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
  ),
);

final activeRoomProvider =
    StateNotifierProvider<ActiveRoomNotifier, ActiveRoom?>(
  (ref) => ActiveRoomNotifier(
    newController: ref.watch(roomControllerFactoryProvider),
    profiles: ref.watch(localProfileRepositoryProvider),
    rehearsals: ref.watch(roomRehearsalsProvider),
  ),
);
