import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cantae/data/session/room_application_message.dart';
import 'package:cantae/data/session/room_session_controller.dart';
import 'package:cantae/domain/session/handshake_service.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/participant_session.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/infrastructure/network/tcp_session_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import 'room_fakes.dart';

/// Polls [test] every 10 ms; fails the test after [timeout].
Future<void> until(
  bool Function() test, {
  Duration timeout = const Duration(seconds: 5),
  String reason = 'condition not reached',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!test()) {
    if (DateTime.now().isAfter(deadline)) fail(reason);
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Forwards one listening port to a room's port, so a test can drop the
/// connections both sides see ([cut]) or make them go silent without a
/// close ([stall]), like a Wi‑Fi drop.
class CuttingProxy {
  CuttingProxy._(this._server);

  final ServerSocket _server;
  final _pairs = <_ProxiedPair>[];

  /// While true, every new connection is closed at once (no network).
  bool blocked = false;

  int get port => _server.port;

  static Future<CuttingProxy> to(int targetPort) async {
    final proxy = CuttingProxy._(await ServerSocket.bind('127.0.0.1', 0));
    proxy._server.listen((client) async {
      if (proxy.blocked) {
        client.destroy();
        return;
      }
      final upstream = await Socket.connect('127.0.0.1', targetPort);
      final pair = _ProxiedPair(client, upstream);
      proxy._pairs.add(pair);
      client.listen(
        (data) {
          if (!pair.stalled) upstream.add(data);
        },
        onDone: upstream.destroy,
        onError: (_) {},
      );
      upstream.listen(
        (data) {
          if (!pair.stalled) client.add(data);
        },
        onDone: client.destroy,
        onError: (_) {},
      );
    });
    return proxy;
  }

  /// Drops every connection through the proxy; the port still answers.
  void cut() {
    for (final pair in _pairs) {
      pair.client.destroy();
      pair.upstream.destroy();
    }
    _pairs.clear();
  }

  /// Writes [bytes] to every client as if the room sent them (a forged
  /// frame on the Wi‑Fi).
  void inject(List<int> bytes) {
    for (final pair in _pairs) {
      pair.client.add(bytes);
    }
  }

  /// Stops forwarding on the current connections without closing them;
  /// new connections work normally.
  void stall() {
    for (final pair in _pairs) {
      pair.stalled = true;
    }
  }

  Future<void> close() async {
    await _server.close();
    cut();
  }
}

class _ProxiedPair {
  _ProxiedPair(this.client, this.upstream);

  final Socket client;
  final Socket upstream;
  bool stalled = false;
}

/// A master controller on loopback TCP plus singers that join it, each
/// through its own [CuttingProxy].
class RoomLoopback {
  RoomLoopback._(this.master, this.room);

  final RoomSessionController master;
  final DiscoveredRoom room;
  final _singers = <RoomSessionController>[];
  final _buses = <RoomBus>[];
  final proxies = <String, CuttingProxy>{};

  static Future<RoomLoopback> start({
    DateTime Function()? masterNow,
    Duration masterTick = const Duration(seconds: 5),
  }) async {
    final bus = RoomBus();
    final master = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: const DeviceId('marina'),
      now: masterNow,
      tickInterval: masterTick,
    );
    await master.createRoom(masterName: 'Marina');
    final room = await master.discoverRooms().firstWhere((r) => r.available);
    final loopback = RoomLoopback._(master, room).._buses.add(bus);
    return loopback;
  }

  ParticipantSession? atMaster(String deviceId) =>
      master.currentSnapshot?.participants
          .where((p) => p.id == ParticipantId(deviceId))
          .firstOrNull;

  /// A singer controller that has not asked to join yet.
  RoomSessionController singer(String deviceId) {
    final bus = RoomBus();
    _buses.add(bus);
    final singer = RoomSessionController(
      transport: TcpSessionTransport(),
      discovery: InMemoryRoomDiscovery(bus),
      handshakeService: HandshakeService(),
      selfDeviceId: DeviceId(deviceId),
    );
    _singers.add(singer);
    return singer;
  }

  /// The Wi‑Fi [singer] scans: a room announced here is one it can find.
  RoomBus busOf(RoomSessionController singer) =>
      _buses[_singers.indexOf(singer) + 1];

  /// [singer] (as [deviceId]) finds the room through a new proxy, asks to
  /// join as [name] in [memberRole] and is approved ([asVisitor]: as
  /// Visitante).
  Future<void> join(
    RoomSessionController singer,
    String deviceId,
    String name, {
    MemberRole memberRole = MemberRole.singer,
    bool asVisitor = false,
  }) async {
    final proxy = proxies[deviceId] = await CuttingProxy.to(room.port);
    final bus = _buses[_singers.indexOf(singer) + 1];
    bus.announce(DiscoveredRoom(
      id: room.id,
      host: '127.0.0.1',
      port: proxy.port,
      masterName: 'Marina',
    ));
    final found = await singer.discoverRooms().firstWhere((r) => r.available);
    final joining = singer.requestJoin(found.id, master.roomCode!,
        displayName: name, memberRole: memberRole);
    await until(
      () => atMaster(deviceId)?.state == ParticipantState.pendingApproval,
    );
    await master.approve(ParticipantId(deviceId), asVisitor: asVisitor);
    final result = await joining.timeout(const Duration(seconds: 5));
    expect(result.isSuccess, isTrue, reason: 'join of $name');
    await until(() => atMaster(deviceId)?.state == ParticipantState.connected);
  }

  Future<void> close() async {
    master.dispose();
    for (final singer in _singers) {
      singer.dispose();
    }
    for (final proxy in proxies.values) {
      await proxy.close();
    }
    for (final bus in _buses) {
      await bus.close();
    }
  }
}

/// Every application message [controller] receives, decoded.
class ReceivedMessages {
  ReceivedMessages(RoomSessionController controller) {
    _subscription = controller.applicationMessages.listen((event) {
      final message = RoomApplicationMessage.tryDecode(event.$2);
      if (message != null) all.add((event.$1, message));
    });
  }

  late final StreamSubscription<(ParticipantId, Uint8List)> _subscription;
  final all = <(ParticipantId, RoomApplicationMessage)>[];

  List<T> of<T extends RoomApplicationMessage>() =>
      all.map((e) => e.$2).whereType<T>().toList();

  /// Waits for the [count]-th message of type [T] and returns it.
  Future<T> next<T extends RoomApplicationMessage>({int count = 1}) async {
    await until(
      () => of<T>().length >= count,
      reason: 'no $T #$count',
    );
    return of<T>()[count - 1];
  }

  Future<void> cancel() => _subscription.cancel();
}
