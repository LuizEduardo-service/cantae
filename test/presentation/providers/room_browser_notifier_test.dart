import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/room_discovery.dart';
import 'package:cantae/presentation/providers/active_room_notifier.dart';
import 'package:cantae/presentation/providers/join_room_notifier.dart';
import 'package:cantae/presentation/providers/room_browser_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fixtures/wifi_rooms.dart';

// Failure modes (NAV-08, NAV-12, NAV-13):
// - a room found does not appear, appears twice, or stays after it left;
// - "Nenhuma sala" never shows, or shows with rooms on the list;
// - a denied permission looks like "Nenhuma sala";
// - stop() leaves the search running, or start() after stop() does not
//   search again;
// - searching while a room is open closes that room (search() leaves the
//   active room first).

void main() {
  late WifiRooms rooms;
  late ProviderContainer container;

  setUp(() {
    rooms = WifiRooms();
    container = ProviderContainer(overrides: [
      activeRoomProvider.overrideWith((ref) => rooms),
      joinSearchTimeoutProvider
          .overrideWithValue(const Duration(milliseconds: 100)),
    ]);
    addTearDown(container.dispose);
    container.listen(roomBrowserProvider, (_, __) {});
  });

  RoomBrowserNotifier browser() => container.read(roomBrowserProvider.notifier);
  RoomBrowserState state() => container.read(roomBrowserProvider);

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('rooms found become tiles, once each; a room that leaves goes',
      () async {
    await browser().start();
    rooms.wifi.add(marina);
    rooms.wifi.add(bruno);
    rooms.wifi.add(marina);
    await settle();

    expect(state().rooms.map((r) => r.masterName), ['Marina', 'Bruno']);
    expect(state().rooms.first.songName, 'Ave Verum Corpus');

    rooms.wifi.add(const DiscoveredRoom(
        id: RoomId('bruno'),
        host: '10.0.0.3',
        port: 1,
        masterName: 'Bruno',
        available: false));
    await settle();
    expect(state().rooms.map((r) => r.masterName), ['Marina']);
  });

  test('searching until the timeout, then "Nenhuma sala"; a room later lists',
      () async {
    await browser().start();
    expect(state().phase, JoinPhase.searching);

    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(state().phase, JoinPhase.noneFound);

    rooms.wifi.add(marina);
    await settle();
    expect(state().phase, JoinPhase.searching);
    expect(state().rooms, hasLength(1));
  });

  test('a denied permission is its own phase', () async {
    await browser().start();
    rooms.wifi.addError(NetworkFailure(code: 'discovery.permission-denied'));
    await settle();

    expect(state().phase, JoinPhase.permissionDenied);
  });

  test('stop() ends the search; start() searches again', () async {
    await browser().start();
    browser().stop();
    rooms.wifi.add(marina);
    await settle();
    expect(state().rooms, isEmpty);
    expect(rooms.wifi.hasListener, isFalse);

    await browser().start();
    expect(rooms.searches, 2);
    rooms.wifi.add(marina);
    await settle();
    expect(state().rooms, hasLength(1));
  });

  test('stop() does not close the discovery another screen may be using',
      () async {
    await browser().start();
    browser().stop();

    expect(rooms.closes, 0);
  });

  test('with a room open it does not search, so the room stays', () async {
    rooms = WifiRooms(inRoom: true);
    container = ProviderContainer(overrides: [
      activeRoomProvider.overrideWith((ref) => rooms),
    ]);
    addTearDown(container.dispose);

    await container.read(roomBrowserProvider.notifier).start();

    expect(rooms.searches, 0);
    expect(rooms.closes, 0);
    expect(container.read(activeRoomProvider), isNotNull);
  });
}
