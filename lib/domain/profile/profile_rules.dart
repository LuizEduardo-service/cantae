import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/core/unit.dart';
import 'package:cantae/domain/entities/local_profile.dart';

/// Largest profile photo the app keeps (PRF-40).
const int photoMaxSizeBytes = 10 * 1024 * 1024;

const _photoExtensions = {'jpg', 'jpeg', 'png', 'heic'};

/// Accepts a JPG, JPEG, PNG or HEIC photo (any letter case) of up to
/// [photoMaxSizeBytes]; anything else fails with `profile.photo-invalid`.
Result<Unit, ValidationFailure> checkPhoto({
  required String fileName,
  required int sizeBytes,
}) {
  final dot = fileName.lastIndexOf('.');
  final extension = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  if (!_photoExtensions.contains(extension) || sizeBytes > photoMaxSizeBytes) {
    return Result.failure(ValidationFailure(code: 'profile.photo-invalid'));
  }
  return const Result.success(Unit());
}

/// How this device appears in a room (PRF-23..25). The user-facing label
/// for [HiddenRoomIdentity] is built in presentation.
sealed class RoomIdentity {
  const RoomIdentity();
}

final class NamedRoomIdentity extends RoomIdentity {
  final String name;
  const NamedRoomIdentity(this.name);
}

final class HiddenRoomIdentity extends RoomIdentity {
  const HiddenRoomIdentity();
}

/// The saved name when "Meu nome" is on; hidden otherwise, or when no name
/// was ever saved.
RoomIdentity roomIdentity(LocalProfile profile) =>
    profile.showNameInRooms && profile.onboarded
        ? NamedRoomIdentity(profile.displayName!)
        : const HiddenRoomIdentity();
