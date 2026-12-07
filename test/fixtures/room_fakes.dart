import 'dart:async';

import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';
import 'package:cantae/domain/repositories/local_profile_repository.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';

/// The Wi‑Fi of a test: rooms announced by one device are seen by every
/// [InMemoryRoomDiscovery] on the same [RoomBus], like a real scan
/// (rooms already announced show up first).
///
/// After "Passar mestre" the old and the new master announce the same room
/// id at once (AD-018), so a record is kept per id and generation: the old
/// master stopping removes only its own record. The "lost" event carries
/// the generation of the record that left, like the nsd plugin (it reports
/// a lost service with the TXT it found).
class RoomBus {
  final _events = StreamController<DiscoveredRoom>.broadcast();
  final _current = <(RoomId, int), DiscoveredRoom>{};

  void announce(DiscoveredRoom room) {
    if (room.available) {
      _current[(room.id, room.generation)] = room;
    } else {
      _current.removeWhere((key, _) => key.$1 == room.id);
    }
    _events.add(room);
  }

  /// The record of [id] at [generation] left the network.
  void withdraw(RoomId id, int generation) {
    _current.remove((id, generation));
    _events.add(DiscoveredRoom(
      id: id,
      host: '',
      port: 0,
      generation: generation,
      available: false,
    ));
  }

  Stream<DiscoveredRoom> scan() async* {
    yield* Stream.fromIterable(_current.values.toList());
    yield* _events.stream;
  }

  Future<void> close() => _events.close();
}

/// One device's mDNS on a [RoomBus].
class InMemoryRoomDiscovery implements RoomDiscovery {
  InMemoryRoomDiscovery(this.bus);

  final RoomBus bus;
  Result<Unit, NetworkFailure> advertiseResult = const Result.success(Unit());

  /// When set, discovery fails with this failure on the stream.
  NetworkFailure? discoverError;
  final announcements = <RoomAnnouncement>[];
  var stops = 0;
  (RoomId, int)? _advertised;

  @override
  Future<Result<Unit, NetworkFailure>> advertise(
    RoomId id,
    int port,
    RoomAnnouncement announcement,
  ) async {
    announcements.add(announcement);
    if (advertiseResult.isSuccess) {
      _advertised = (id, announcement.generation);
      bus.announce(DiscoveredRoom(
        id: id,
        host: '127.0.0.1',
        port: port,
        masterName: announcement.masterName,
        songName: announcement.songName,
        protocolVersion: announcement.protocolVersion,
        generation: announcement.generation,
      ));
    }
    return advertiseResult;
  }

  @override
  Stream<DiscoveredRoom> discover() {
    final error = discoverError;
    if (error != null) return Stream.error(error);
    return bus.scan();
  }

  @override
  Future<void> stopAdvertising() async {
    stops++;
    final advertised = _advertised;
    _advertised = null;
    if (advertised != null) bus.withdraw(advertised.$1, advertised.$2);
  }
}

/// A device profile kept in memory.
class InMemoryLocalProfiles implements LocalProfileRepository {
  InMemoryLocalProfiles(this.deviceId, {this.displayName});

  final String deviceId;
  String? displayName;
  String? photoFile;
  Naipe? defaultNaipe;
  bool showNameInRooms = true;
  ThemeChoice themeChoice = ThemeChoice.system;
  StorageFailure? failure;

  @override
  Future<Result<LocalProfile, StorageFailure>> load() async => _result();

  @override
  Future<Result<LocalProfile, StorageFailure>> saveDisplayName(
    String name,
  ) async {
    if (failure == null) displayName = name;
    return _result();
  }

  @override
  Future<Result<LocalProfile, StorageFailure>> saveProfile({
    required String displayName,
    Naipe? defaultNaipe,
    String? photoFile,
  }) async {
    if (failure == null) {
      this.displayName = displayName;
      this.defaultNaipe = defaultNaipe;
      this.photoFile = photoFile;
    }
    return _result();
  }

  @override
  Future<Result<LocalProfile, StorageFailure>> saveShowNameInRooms(
    bool show,
  ) async {
    if (failure == null) showNameInRooms = show;
    return _result();
  }

  @override
  Future<Result<LocalProfile, StorageFailure>> saveThemeChoice(
    ThemeChoice choice,
  ) async {
    if (failure == null) themeChoice = choice;
    return _result();
  }

  Result<LocalProfile, StorageFailure> _result() {
    final f = failure;
    if (f != null) return Result.failure(f);
    return Result.success(
      LocalProfile(
        deviceId: deviceId,
        displayName: displayName,
        photoFile: photoFile,
        defaultNaipe: defaultNaipe,
        showNameInRooms: showNameInRooms,
        themeChoice: themeChoice,
      ),
    );
  }
}

/// The active room, already set: in Marina's room ([inRoom]) as a singer
/// or, with [role] host, as Marina herself; or in none. Nothing touches the
/// network.
class FakeActiveRoomNotifier extends ActiveRoomNotifier {
  FakeActiveRoomNotifier({bool inRoom = true, RoomRole role = RoomRole.member})
      : super(
          newController: (_) => throw UnimplementedError(),
          profiles: InMemoryLocalProfiles('ana'),
        ) {
    if (inRoom) {
      state = ActiveRoom(
        role: role,
        controller: RoomSessionController(
          transport: TcpSessionTransport(),
          discovery: InMemoryRoomDiscovery(RoomBus()),
          handshakeService: HandshakeService(),
          selfDeviceId: DeviceId(role == RoomRole.host ? 'marina' : 'ana'),
        ),
        roomId: const RoomId('room-marina'),
        masterName: 'Marina',
      );
    }
  }

  /// The roles swapped after "Passar mestre": the same room, this phone
  /// now in [role] under [masterName].
  void swapTo(RoomRole role, {required String masterName}) {
    state = ActiveRoom(
      role: role,
      controller: RoomSessionController(
        transport: TcpSessionTransport(),
        discovery: InMemoryRoomDiscovery(RoomBus()),
        handshakeService: HandshakeService(),
        selfDeviceId: DeviceId(role == RoomRole.host ? 'marina' : 'ana'),
      ),
      roomId: const RoomId('room-marina'),
      masterName: masterName,
    );
  }
}
