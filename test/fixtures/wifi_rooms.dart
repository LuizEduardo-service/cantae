import 'dart:async';

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/session/ids.dart';
import 'package:cantae/domain/session/room_discovery.dart';

import 'room_fakes.dart';

/// The Wi‑Fi the test controls; [inRoom] puts this phone in a room.
class WifiRooms extends FakeActiveRoomNotifier {
  WifiRooms({super.inRoom = false});

  var wifi = StreamController<DiscoveredRoom>.broadcast();
  var searches = 0;
  var closes = 0;
  Failure? refuse;

  @override
  Future<Result<Stream<DiscoveredRoom>, Failure>> search() async {
    searches++;
    final failure = refuse;
    if (failure != null) return Result.failure(failure);
    wifi = StreamController<DiscoveredRoom>.broadcast();
    return Result.success(wifi.stream);
  }

  @override
  Future<void> close() async => closes++;
}

const marina = DiscoveredRoom(
  id: RoomId('marina'),
  host: '10.0.0.2',
  port: 1,
  masterName: 'Marina',
  songName: 'Ave Verum Corpus',
);
const bruno = DiscoveredRoom(
    id: RoomId('bruno'), host: '10.0.0.3', port: 1, masterName: 'Bruno');
