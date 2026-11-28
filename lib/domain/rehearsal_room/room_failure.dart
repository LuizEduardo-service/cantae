import 'package:cantae/domain/core/failures.dart';

/// A refused or invalid rehearsal-room operation. [code] is one of the
/// `room.*` codes ("room.song-change-while-playing", "room.manifest-invalid").
class RoomFailure extends Failure {
  RoomFailure({required super.code});
}
