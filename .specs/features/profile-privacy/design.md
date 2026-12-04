# profile-privacy Design

**Spec**: `.specs/features/profile-privacy/spec.md`
**Context**: `.specs/features/profile-privacy/context.md`
**Status**: Approved (2026-12-04)

---

## Architecture Overview

One profile, one source of truth. Following AD-014, the existing one-row `local_profile` table gets the new fields; no second preferences store. A `ProfileNotifier` in presentation holds the loaded `LocalProfile`, and these all read it:

- the router, which sends anyone without a name to the onboarding;
- the `MaterialApp` theme;
- the room screens, which take from it the name they send.

The data the screens need from the system comes through domain ports implemented in `infrastructure/`, as AD-013 already does for audio files:

- choosing and storing the photo;
- measuring storage use;
- erasing everything.

```mermaid
graph TD
  main[main.dart: load profile before runApp] --> PN[ProfileNotifier]
  PN --> Router[GoRouter redirect: no name -> /onboarding]
  PN --> App[MaterialApp.themeMode]
  PN --> Rooms[room_create / room_join: name for the room]
  Onb[OnboardingScreen] --> PN
  Prof[ProfileScreen / ProfileEditScreen] --> PN
  Data[YourDataScreen] --> SU[StorageUsageReader port]
  Data --> ER[LocalDataEraser port]
  ER --> AR[activeRoomProvider.close first]
  PN --> Repo[LocalProfileRepository - drift, schema v7]
  Prof --> PP[ProfilePhotoFiles port - file_picker image + copy to sandbox]
```

**Approach chosen:** the existing table and one notifier. The alternative, a separate key-value preferences store such as `shared_preferences`, adds a dependency and a second store that the erase would also have to clear. AD-014 already says "the future Perfil screen extends this row".

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `LocalProfile`, `LocalProfileRepository`, `DriftLocalProfileRepository` | `lib/domain/entities/local_profile.dart`, `lib/domain/repositories/`, `lib/data/repositories/` | Extend with the new fields and save methods. `load()` keeps creating the row and the device id. |
| `validateDisplayName`, `displayNameMaxLength` | `lib/domain/session/room_entry_rules.dart:9-14` | The same 1–40 rule for the onboarding and the edit (PRF-05/06). |
| `DisplayNameSheet.ensure` | `lib/presentation/screens/room/display_name_sheet.dart:27` | Stays as a fallback. It takes the "Meu nome" choice through `roomDisplayName`. |
| `activeRoomProvider.notifier.close()` | `lib/presentation/providers/active_room_notifier.dart:677` | Leaves or ends the active room before erasing (PRF-37). |
| `LibraryStoragePaths.resolveLibraryRoot` | `lib/data/transfer/library_storage_paths.dart:13` | Locates the tracks folder (`<docs>/library/tracks`) for the usage figure and the erase. |
| `FilePickerTrackFilePicker` pattern | `lib/infrastructure/files/file_picker_track_file_picker.dart` | The same plugin with `FileType.image` for the photo, behind its own port (AD-013). |
| `SegmentedControl`, `ConfirmSheet`, `Toast`, `CantaeScaffold`, `PrimaryButton`/`TonalButton`, `MonoNumbersText`, `InlineBanner`, `EmptyState` | `lib/presentation/widgets/` | Theme segments, both confirmations, toasts, the error state. |
| `AppTheme.light/dark` | `lib/presentation/theme/app_theme.dart` | `MaterialApp.themeMode` comes from the profile. |
| Naipe colors and labels | `voice_part_colors.dart`, `naipe_labels.dart` | Naipe padrão grid and card (color + name, PRF-45). |

### Integration Points

| System | Integration Method |
| --- | --- |
| drift | Schema v7: four `addColumn` calls on `local_profile` (AD-009, additive only). |
| go_router | `redirect` + `refreshListenable` on `ProfileNotifier`; new named routes `onboarding`, `profile` (replaces ComingSoon), `profile-edit`, `your-data`. |
| Rooms | `room_create_screen.dart:46` and `room_join_screen.dart:50` send `roomDisplayName(...)` instead of the raw name. |
| Library | `_AvatarButton` (`library_screen.dart:131`) becomes `ProfileAvatar`, showing the initial or the photo. |

---

## Components

### Domain

#### `LocalProfile` (extended)
- **Purpose**: the device's profile and preferences.
- **Location**: `lib/domain/entities/local_profile.dart`
- **Fields**:
  - `deviceId`
  - `displayName?`
  - `photoFile?`: a file name inside the profile folder, never a full path.
  - `defaultNaipe?`: only `soprano`, `contralto`, `tenor` or `bass`.
  - `showNameInRooms`: default true.
  - `themeChoice`: `ThemeChoice {system, light, dark}`, default `system`.
- **Interfaces**:
  - `bool get onboarded => displayName != null && displayName!.isNotEmpty`, used by PRF-01/02.

#### `ProfileRules`
- **Purpose**: pure rules for the photo and the name shown in rooms.
- **Location**: `lib/domain/profile/profile_rules.dart`
- **Interfaces**:
  - `Result<Unit, ValidationFailure> checkPhoto({required String fileName, required int sizeBytes})`: accepts `.jpg/.jpeg/.png/.heic` (case-insensitive) up to 10 MB; anything else fails with code `profile.photo-invalid` (PRF-40).
  - `RoomIdentity roomIdentity(LocalProfile p)`: returns `named(name)` or `hidden` (PRF-23/24/25).
- **Rule**: no `throw`, no Flutter.

#### Ports
| Port | Location | Interface |
| --- | --- | --- |
| `LocalProfileRepository` (extended) | `lib/domain/repositories/local_profile_repository.dart` | `saveProfile({required String displayName, Naipe? defaultNaipe, String? photoFile})` · `saveShowNameInRooms(bool)` · `saveThemeChoice(ThemeChoice)`. Each returns `Result<LocalProfile, StorageFailure>`. |
| `ProfilePhotoFiles` | `lib/domain/profile/profile_photo_files.dart` | `pick() → Result<PickedPhoto?, StorageFailure>` (null = cancelled, PRF-41) · `store(PickedPhoto) → Result<String fileName, StorageFailure>` · `delete(String fileName)` (never fails) · `resolve(String fileName) → String? path` (null when missing, PRF-50). |
| `StorageUsageReader` | `lib/domain/profile/storage_usage.dart` | `read() → Result<StorageUsage, StorageFailure>`. `StorageUsage{tracksBytes, databaseBytes, photoBytes, tempBytes}` plus `total`. |
| `LocalDataEraser` | `lib/domain/profile/local_data_eraser.dart` | `eraseAll() → Result<Unit, StorageFailure>`: idempotent; on failure the code says what was left. |

### Data / Infrastructure

#### `DriftLocalProfileRepository` (extended)
- **Location**: `lib/data/repositories/drift_local_profile_repository.dart`
- **Change**: maps the four new columns and implements the save methods. Each update writes only its own columns.

#### `local_profile` table, schema v7
- **Location**: `lib/infrastructure/database/tables/local_profile_table.dart`, `app_database.dart`
- **Columns added**:
  - `photo_file` TEXT NULL
  - `default_naipe` TEXT NULL
  - `show_name_in_rooms` BOOL NOT NULL DEFAULT 1
  - `theme_choice` TEXT NOT NULL DEFAULT 'system'
- **Migration**: `if (from < 7)` adds them with `m.addColumn`.

#### `FilePickerProfilePhotoFiles`
- **Location**: `lib/infrastructure/files/file_picker_profile_photo_files.dart`
- **Behavior**:
  - Picks with `FileType.image`.
  - `store` copies into `<docs>/profile/photo-<uuid>.<ext>`. The new name each time avoids a stale image cache.
  - Releases the picker's temporary files.

#### `FileStorageUsageReader`
- **Location**: `lib/infrastructure/files/file_storage_usage_reader.dart`
- **Measures**:
  - **Tracks**: the `<docs>/library/tracks` folder.
  - **Database**: `cantae.sqlite` plus its `-wal` and `-shm` files.
  - **Photo**: the `<docs>/profile` folder.
  - **Temporary files**: the temp directory.
- **Threading**: the folder sizes are summed in `Isolate.run` (PRF-49).

#### `DriftFileLocalDataEraser`
- **Location**: `lib/infrastructure/files/local_data_eraser_impl.dart`
- **Order**:
  1. In one transaction, delete every row of every table in `AppDatabase.allTables`, with `PRAGMA foreign_keys` off for the duration.
  2. Delete `<docs>/library`.
  3. Delete `<docs>/profile`.
  4. Delete the contents of the temp directory.
- **Idempotency**: a missing folder counts as done, so a second run finishes what the first left (PRF-36). The database file stays open and only its rows go, so the open connection keeps working.
- **Failures**:
  - `erase.database-failed`
  - `erase.files-failed`

### Presentation

#### `ProfileNotifier`
- **Purpose**: the loaded profile for the whole app. It replaces `localProfileProvider`; existing readers move to it.
- **Location**: `lib/presentation/providers/profile_notifier.dart`
- **Interfaces**:
  - `AsyncValue<LocalProfile> state`
  - `completeOnboarding({name, naipe, photoFile, showName})` (PRF-09)
  - `saveEdit({name, naipe, photoFile})` (PRF-15, PRF-43): deletes the old photo file.
  - `setShowName(bool)` (PRF-20)
  - `setTheme(ThemeChoice)` (PRF-17)
  - `reload()`
  - `eraseEverything()` (PRF-32..38): runs `activeRoomProvider.close()`, then `LocalDataEraser.eraseAll()`, then invalidates `songsProvider` and the other library providers, then reloads, which creates a new device id.
- **Exposes**: `Listenable` for the router.
- **Startup**: `main.dart` loads the profile before `runApp` and overrides the initial value, so the first frame has the right theme and route (PRF-18, no flash).

#### `roomDisplayName(LocalProfile, {required bool asMaster})`
- **Location**: `lib/presentation/screens/room/room_display_name.dart`
- **Returns**:
  - the name;
  - "Cantor sem nome" when the name is hidden and the person is joining;
  - "Mestre sem nome" when the name is hidden and the person is the master.
- **Where it is used**: by create, join and `DisplayNameSheet.ensure`.

#### Screens

| Screen | Route | Location | States |
| --- | --- | --- | --- |
| `OnboardingScreen`, 3 steps in one screen with local step state | `onboarding` `/onboarding` | `lib/presentation/screens/onboarding/` | step 1/2/3; saving; save error toast (PRF-10) |
| `ProfileScreen` | `profile` `/profile` | `lib/presentation/screens/profile/` | loading; error + "Tentar de novo" (PRF-22); default |
| `ProfileEditScreen` | `profile-edit` `/profile/edit` | `lib/presentation/screens/profile/` | default; saving; error toast |
| `YourDataScreen` | `your-data` `/profile/data` | `lib/presentation/screens/privacy/` | usage loading / error / loaded (PRF-46..48); erasing (PRF-38); erase error toast (PRF-35) |

**Shared form**: `ProfileForm` (`lib/presentation/screens/profile/profile_form.dart`) holds the avatar, "Escolher foto"/"Remover foto", the name field with its hint, and the naipe grid. Onboarding step 2 and the edit screen both use it.

**Router**:
- With no name, every route redirects to `/onboarding`. With a name, `/onboarding` redirects to `/`.
- After the erase, the profile has no name and the redirect sends the person to step 1 (PRF-33).
- `go` replaces the stack, so there is no back navigation into the old screens.

#### New shared widgets (each with a test; COMPONENTS.md updated)

| Widget | File | Spec |
| --- | --- | --- |
| `ChoiceTile` | `lib/presentation/widgets/choice_tile.dart` | COMPONENTS: radio in a card, ≥ 56 high, 2 px `accent` border when selected; semantics radio + selected. A second tap clears it (PRF-44). |
| `CantaeSwitch` | `lib/presentation/widgets/cantae_switch.dart` | 52×32 inside a ≥ 44 hit area, `accent`/`switchOff`, semantics toggled. |
| `StorageBar` | `lib/presentation/widgets/storage_bar.dart` | Segments by category in tints of `accent`, legend in MB with one decimal, Geist Mono numbers. |
| `ProfileAvatar` | `lib/presentation/widgets/profile_avatar.dart` | Photo or initial in a circle; used by the Biblioteca button, the form and the card. |

---

## Data Models

```dart
enum ThemeChoice { system, light, dark }

class LocalProfile {
  final String deviceId;
  final String? displayName;
  final String? photoFile;      // name inside <docs>/profile
  final Naipe? defaultNaipe;    // soprano | contralto | tenor | bass
  final bool showNameInRooms;   // default true
  final ThemeChoice themeChoice; // default system
}

sealed class RoomIdentity {}  // Named(String name) | Hidden()

class StorageUsage {
  final int tracksBytes, databaseBytes, photoBytes, tempBytes;
  int get total;
}
```

`Naipe.custom` is never stored as the default naipe; the repository maps any unknown text to null.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| Profile read fails | `ProfileNotifier` state is an error. | Perfil shows "Não deu para abrir seu perfil." + "Tentar de novo" (PRF-22). At startup the app opens the onboarding only when the read *succeeds* with no name; on a read error it shows the same error screen. |
| Save fails (onboarding, edit, theme, switch) | `StorageFailure` from the repo; the state is unchanged. | Toast "Não deu para salvar. Tente de novo." (PRF-10). The theme and the switch go back to the saved value. |
| Photo invalid | `ProfileRules.checkPhoto` fails. | Toast "Escolha uma foto JPG, PNG ou HEIC de até 10 MB."; the photo is unchanged (PRF-40). |
| Picker cancelled / cannot open | `null` / `picker_failed`. | Nothing / toast "Não deu para abrir as fotos." |
| Usage read fails | `StorageFailure`. | "Não deu para calcular o espaço." in the card; erase still available (PRF-48). |
| Erase fails partway | `erase.*` failure. | Toast "Não deu para apagar tudo. Tente de novo."; the action stays; a retry finishes the job (PRF-35/36). |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| Providers cache library data (`songsProvider`, song detail) after the rows are gone | `lib/presentation/providers/library_providers.dart:14` | After the erase, the Biblioteca could show deleted songs. | `eraseEverything` invalidates the library and detail providers. The E2E (PRF-34) asserts an empty Biblioteca after the onboarding. |
| Deleting rows with foreign keys on | `app_database.dart` `beforeOpen` sets `PRAGMA foreign_keys = ON` | Delete order matters; a cascade could fail. | Turn `foreign_keys` off inside the erase transaction, then turn it back on. The test erases a library with tracks, lyrics and history. |
| Theme flash on startup | `lib/main.dart:24` | The first frame uses the system theme before the profile loads. | Load the profile in `main` before `runApp` (one small query). |
| Router redirect has never been used | `lib/presentation/routing/app_router.dart:21` | Redirect loops, or tests that start at `/` without a profile. | Use a pure `redirectFor(profile, location)` function with its own test. Existing screen tests seed a named profile through the existing fixtures; add a helper where they don't. |
| Existing widget and E2E tests open the app at `/` with an empty in-memory DB, so they would now land on the onboarding | `test/e2e/*`, tests that pump `CantaeApp` | Many tests turn red. | Give the app-level test fixture a profile with a name by default. These are compile/fixture-only changes, and they will be listed for your OK if any assertion has to change. |
| `DisplayNameSheet` and the onboarding both write the name | `display_name_sheet.dart` | Two paths to the same field. | The sheet stays only as a fallback and writes through `ProfileNotifier`. |

---

## Tech Decisions

| Decision | Choice | Rationale |
| --- | --- | --- |
| Where preferences live | Columns on `local_profile` (schema v7), recorded as AD-021 | AD-014 already plans this; one store is also one thing to erase. |
| Photo file name | `photo-<uuid>.<ext>` and the old file deleted | Avoids Flutter's `FileImage` cache showing the old photo. |
| Erase strategy | Delete rows and folders, keep the database file | Closing and deleting an open drift database from a running app is fragile; empty tables are equivalent for the user. |
| Hidden-name label | Built in presentation from `RoomIdentity.hidden` | The domain does not hold user-facing text. |
| Onboarding trigger | `displayName` empty, no extra flag | Existing users skip it; after the erase it comes back on its own. |

**AD-021 (to append to STATE.md):**
- The profile's preferences live as columns on the `local_profile` row: photo file, default naipe, "Meu nome" in rooms and theme. There is no second preferences store.
- "Apagar tudo" deletes every table's rows and the `library/`, `profile/` and temp folders.
- The app is onboarded exactly when `displayName` is set.
