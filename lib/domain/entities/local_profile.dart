import 'package:cantae/domain/entities/naipe.dart';

/// The app theme the person chose in Perfil (AD-021).
enum ThemeChoice { system, light, dark }

/// This device as rooms see it (AD-014): a stable [deviceId] for the
/// transport and the [displayName] shown to other people, once chosen, plus
/// the profile preferences (AD-021).
class LocalProfile {
  final String deviceId;
  final String? displayName;

  /// A file name inside the profile folder, never a full path.
  final String? photoFile;

  /// Only soprano, contralto, tenor or bass; never [Naipe.custom].
  final Naipe? defaultNaipe;
  final bool showNameInRooms;
  final ThemeChoice themeChoice;

  const LocalProfile({
    required this.deviceId,
    this.displayName,
    this.photoFile,
    this.defaultNaipe,
    this.showNameInRooms = true,
    this.themeChoice = ThemeChoice.system,
  });

  /// The app skips the onboarding exactly when a name is saved (AD-021).
  bool get onboarded => displayName != null && displayName!.isNotEmpty;
}
