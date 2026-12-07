import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/core/failures.dart';
import '../../domain/core/result.dart';
import '../../domain/entities/local_profile.dart';
import '../../domain/entities/naipe.dart';
import '../../domain/profile/local_data_eraser.dart';
import '../../domain/profile/profile_photo_files.dart';
import '../../domain/profile/storage_usage.dart';
import '../../domain/repositories/local_profile_repository.dart';
import 'active_room_notifier.dart';
import 'library_providers.dart';
import 'rehearsal_providers.dart';
import 'room_providers.dart';
import 'song_detail_providers.dart';
import 'song_repository_provider.dart';

/// The profile read in `main` before `runApp`, so the first frame has the
/// saved theme and route (PRF-18). Null: [ProfileNotifier] loads it.
final initialProfileProvider = Provider<LocalProfile?>((ref) => null);

/// The device profile for the whole app (AD-021): the router, the theme and
/// the rooms read it; the onboarding, Perfil and Seus dados change it.
final profileProvider =
    StateNotifierProvider<ProfileNotifier, AsyncValue<LocalProfile>>(
  (ref) => ProfileNotifier(
    profiles: ref.watch(localProfileRepositoryProvider),
    photos: () => ref.read(profilePhotoFilesProvider),
    eraser: () => ref.read(localDataEraserProvider),
    closeRoom: () => ref.read(activeRoomProvider.notifier).close(),
    onErased: () {
      ref.invalidate(songsProvider);
      ref.invalidate(songByIdProvider);
      ref.invalidate(rehearsalLogsProvider);
    },
    initial: ref.watch(initialProfileProvider),
  ),
);

/// Full path of a stored profile photo, null when the file is gone (PRF-50).
final profilePhotoPathProvider =
    FutureProvider.autoDispose.family<String?, String>(
  (ref, fileName) => ref.watch(profilePhotoFilesProvider).resolve(fileName),
);

/// Space the app uses (PRF-46): read again on each screen that shows it;
/// an error when it cannot be measured (PRF-48).
final storageUsageProvider = FutureProvider.autoDispose<StorageUsage>(
  (ref) async => (await ref.watch(storageUsageReaderProvider).read()).when(
    success: (usage) => usage,
    failure: (f) => throw f,
  ),
);

/// Holds the loaded [LocalProfile]. Every save returns its failure, or null
/// when it worked, so the screen can show the toast; a failed save leaves
/// the shown profile as it was saved.
class ProfileNotifier extends StateNotifier<AsyncValue<LocalProfile>> {
  ProfileNotifier({
    required LocalProfileRepository profiles,
    required ProfilePhotoFiles Function() photos,
    required LocalDataEraser Function() eraser,
    required Future<void> Function() closeRoom,
    required void Function() onErased,
    LocalProfile? initial,
  })  : _profiles = profiles,
        _photos = photos,
        _eraser = eraser,
        _closeRoom = closeRoom,
        _onErased = onErased,
        super(initial == null ? const AsyncLoading() : AsyncData(initial)) {
    if (initial == null) reload();
  }

  final LocalProfileRepository _profiles;
  final ProfilePhotoFiles Function() _photos;
  final LocalDataEraser Function() _eraser;
  final Future<void> Function() _closeRoom;
  final void Function() _onErased;
  Future<StorageFailure?>? _erasing;

  /// Reads the profile again ("Tentar de novo", PRF-22). A read error is an
  /// error state, never an empty profile that would open the onboarding.
  Future<void> reload() async {
    if (!state.hasValue) state = const AsyncLoading();
    final result = await _profiles.load();
    if (!mounted) return;
    result.when(
      success: (p) => state = AsyncData(p),
      failure: (f) => state = AsyncError(f, StackTrace.current),
    );
  }

  /// "Começar" (PRF-09). [name] is already validated. The switch is saved
  /// first: the name is what ends the onboarding, so it goes last.
  Future<StorageFailure?> completeOnboarding({
    required String name,
    required Naipe? naipe,
    required String? photoFile,
    required bool showName,
  }) async {
    final shown = _failed(await _profiles.saveShowNameInRooms(showName));
    if (shown != null) return shown;
    return _apply(await _profiles.saveProfile(
      displayName: name,
      defaultNaipe: naipe,
      photoFile: photoFile,
    ));
  }

  /// "Salvar perfil" (PRF-15). Deletes the replaced or removed photo file
  /// once the new profile is saved (PRF-42/43).
  Future<StorageFailure?> saveEdit({
    required String name,
    required Naipe? naipe,
    required String? photoFile,
  }) async {
    final old = state.valueOrNull?.photoFile;
    final failure = _apply(await _profiles.saveProfile(
      displayName: name,
      defaultNaipe: naipe,
      photoFile: photoFile,
    ));
    if (failure == null && old != null && old != photoFile) {
      await _photos().delete(old);
    }
    return failure;
  }

  /// "Meu nome" (PRF-20): shown at once, rolled back if the save fails.
  Future<StorageFailure?> setShowName(bool show) => _optimistic(
        (p) => _copy(p, showNameInRooms: show),
        () => _profiles.saveShowNameInRooms(show),
      );

  /// Claro / Escuro / Sistema (PRF-17): applied at once, rolled back if the
  /// save fails.
  Future<StorageFailure?> setTheme(ThemeChoice choice) => _optimistic(
        (p) => _copy(p, themeChoice: choice),
        () => _profiles.saveThemeChoice(choice),
      );

  /// "Apagar definitivamente" (PRF-32..38): leaves the active room, erases
  /// everything, drops cached library data and reloads, which creates a
  /// new device id with no name. A call while one runs gets the same
  /// result instead of a second erase (PRF-38). On failure the profile is
  /// not reloaded, so the person stays on Seus dados to retry (PRF-35/36).
  Future<StorageFailure?> eraseEverything() =>
      _erasing ??= _erase().whenComplete(() => _erasing = null);

  Future<StorageFailure?> _erase() async {
    try {
      await _closeRoom();
    } catch (_) {
      // A room that cannot say goodbye must not keep the data (PRF-37).
    }
    final failed = _failed(await _eraser().eraseAll());
    if (failed != null) return failed;
    _onErased();
    await reload();
    return null;
  }

  Future<StorageFailure?> _optimistic(
    LocalProfile Function(LocalProfile) change,
    Future<Result<LocalProfile, StorageFailure>> Function() save,
  ) async {
    final saved = state;
    final current = saved.valueOrNull;
    if (current != null) state = AsyncData(change(current));
    final result = await save();
    final failed = _failed(result);
    if (failed != null) {
      if (mounted) state = saved;
      return failed;
    }
    return _apply(result);
  }

  StorageFailure? _apply(Result<LocalProfile, StorageFailure> result) =>
      result.when(
        success: (p) {
          if (mounted) state = AsyncData(p);
          return null;
        },
        failure: (f) => f,
      );

  static StorageFailure? _failed<T>(Result<T, StorageFailure> result) =>
      result.when(success: (_) => null, failure: (f) => f);

  static LocalProfile _copy(
    LocalProfile p, {
    bool? showNameInRooms,
    ThemeChoice? themeChoice,
  }) =>
      LocalProfile(
        deviceId: p.deviceId,
        displayName: p.displayName,
        photoFile: p.photoFile,
        defaultNaipe: p.defaultNaipe,
        showNameInRooms: showNameInRooms ?? p.showNameInRooms,
        themeChoice: themeChoice ?? p.themeChoice,
      );
}
