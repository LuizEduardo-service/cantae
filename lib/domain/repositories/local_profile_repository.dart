import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/entities/local_profile.dart';
import 'package:cantae/domain/entities/naipe.dart';

abstract class LocalProfileRepository {
  /// The device profile. The first call creates it with a new device id;
  /// later calls return the same id.
  Future<Result<LocalProfile, StorageFailure>> load();

  /// Stores [name] (already validated) as the name shown in rooms.
  Future<Result<LocalProfile, StorageFailure>> saveDisplayName(String name);

  /// Stores the name (already validated), the default naipe and the photo
  /// file name; a null naipe or photo clears it (PRF-09, PRF-15).
  Future<Result<LocalProfile, StorageFailure>> saveProfile({
    required String displayName,
    Naipe? defaultNaipe,
    String? photoFile,
  });

  /// Stores the "Meu nome" choice (PRF-20).
  Future<Result<LocalProfile, StorageFailure>> saveShowNameInRooms(bool show);

  /// Stores the theme choice (PRF-17).
  Future<Result<LocalProfile, StorageFailure>> saveThemeChoice(
    ThemeChoice choice,
  );
}
