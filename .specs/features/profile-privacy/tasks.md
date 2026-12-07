# profile-privacy Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: `.specs/features/profile-privacy/design.md`
**Status**: Approved (2026-12-04)

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute. Guidelines found:
> - `AGENTS.md` §5/§7: a widget test per component (states, dark theme, semantics); every screen state; 130 % font; ≥ 44 dp.
> - `CLAUDE.md`: failure-first for isolated systems (failure modes listed in the test file header before the code); E2E for features with a reviewable artifact.
> - AD-005, AD-010 (`NativeDatabase.memory()` for repositories); memory: every bug gets a failing regression test in the same commit as its fix.
>
> Sampled: `test/domain/session/room_entry_rules_test.dart`, `test/data/repositories/local_profile_repository_test.dart`, `test/infrastructure/database/app_database_migration_test.dart`, `test/presentation/widgets/segmented_control_test.dart`, `test/presentation/screens/room_join/room_join_screen_test.dart`, `test/presentation/routing/app_router_test.dart`, `test/main_test.dart`, `test/e2e/room_entry_flow_test.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain entity (`LocalProfile`, `ThemeChoice`) | none | Build gate | - | build gate |
| Domain rules (`profile/`) | unit (failure modes first) | All branches; 1:1 to the PRF ACs the rule owns; every boundary (10 MB, extensions, case) | `test/domain/profile/*_test.dart` | `flutter test test/domain/profile` |
| Data (schema, repository) | integration (`NativeDatabase.memory()`, v6 → v7 migration) | Every column round-trip, defaults, migration keeps v6 rows, failure codes | `test/data/repositories/*_test.dart`, `test/infrastructure/database/*_test.dart` | `flutter test test/data test/infrastructure/database` |
| Infrastructure (files: photo, usage, eraser) | integration (temp directories + in-memory DB) | Happy path, missing folders, partial failure, idempotent retry, off-UI-thread sum | `test/infrastructure/files/*_test.dart` | `flutter test test/infrastructure/files` |
| Presentation (notifier, router redirect) | unit (in-memory repo + fake ports) | Every state, transition, failure and redirect case | `test/presentation/providers/*_test.dart`, `test/presentation/routing/*_test.dart` | `flutter test test/presentation/providers test/presentation/routing` |
| Presentation (widgets) | widget | Every variant, dark theme, semantics, ≥ 44 dp, 130 % font | `test/presentation/widgets/*_test.dart` | `flutter test test/presentation/widgets` |
| Presentation (screens) | widget (e2e-equivalent) | Every spec state with its exact text and action, confirmations, both themes, 360 dp at 130 % | `test/presentation/screens/{onboarding,profile,privacy}/*_test.dart` | `flutter test test/presentation/screens` |
| Feature flow | widget e2e (real `CantaeApp`, in-memory DB, temp dirs, loopback rooms for PRF-24) | Onboarding → Perfil → restart; erase → onboarding → empty Biblioteca; hidden name in a room; artifact = printed `[profile-e2e]` / `[erase-e2e]` / `[hidden-name-e2e]` lines | `test/e2e/*_test.dart` | `flutter test test/e2e` |
| Docs | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (profile repository, notifier, router, main, room screens) | `flutter test` |
| Build | After phase completion (before the ponytail review) | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |

Flutter lives at `D:\flutter\bin` (AD-007). Export `TEMP`/`TMP` to `D:\tmp_cantae_flutter` before `flutter test`. Run `dart run build_runner build --delete-conflicting-outputs` after changing a drift table.

---

## Execution Plan

Phases run in order; tasks within a phase run in order.

### Phase 1: Domain

T1, T2

### Phase 2: Data and infrastructure

T3, T4, T5, T6, T7

### Phase 3: Shared widgets

T8, T9, T10, T11

### Phase 4: State and routing

T12, T13, T14

### Phase 5: Screens

T15, T16, T17, T18, T19, T20, T21

### Phase 6: Flows and docs

T22, T23, T24, T25, T26

---

## Task Breakdown

### T1: `LocalProfile` with preferences ✅ Done

**What**: Add `photoFile`, `defaultNaipe`, `showNameInRooms` (default true), `themeChoice` (default `ThemeChoice.system`) and `onboarded` to `LocalProfile`; add `enum ThemeChoice { system, light, dark }` in the same file.
**Where**: `lib/domain/entities/local_profile.dart`
**Depends on**: None
**Reuses**: existing `LocalProfile`
**Requirement**: PRF-01, PRF-02

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Const constructor with defaults; existing callers compile unchanged.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `feat(profile-privacy): add preferences to the local profile`

---

### T2: `ProfileRules` ✅ Done

**What**: `checkPhoto(fileName, sizeBytes)` (JPG/JPEG/PNG/HEIC any case, ≤ 10 MB, else `profile.photo-invalid`) and `roomIdentity(profile)` (`Named(name)` / `Hidden`), plus `RoomIdentity`.
**Where**: `lib/domain/profile/profile_rules.dart`
**Depends on**: T1
**Reuses**: `Result`, `ValidationFailure`
**Requirement**: PRF-23, PRF-24, PRF-25, PRF-40

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes listed in the test header first; tests cover every extension, 10 MB exactly / +1 byte, no extension, and both identities.
- [x] Gate: `flutter test test/domain/profile`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(profile-privacy): add the photo and room-name rules`

---

### T3: `local_profile` schema v7 ✅ Done

**What**: Add `photo_file`, `default_naipe`, `show_name_in_rooms` (default true) and `theme_choice` (default 'system') to the table, `schemaVersion` 7 and the `from < 7` `addColumn` step in `app_database.dart`; regenerate drift code.
**Where**: `lib/infrastructure/database/tables/local_profile_table.dart`
**Depends on**: None
**Reuses**: AD-009 migration pattern
**Requirement**: PRF-11, PRF-18

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Migration test: a v6 database with a profile row opens as v7 with the same device id and name, `show_name_in_rooms` = true and `theme_choice` = 'system'.
- [x] Gate: `flutter test test/infrastructure/database`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(profile-privacy): add the profile preference columns`

---

### T4: Profile repository saves ✅ Done

**What**: Extend the `LocalProfileRepository` port and `DriftLocalProfileRepository` with `saveProfile`, `saveShowNameInRooms`, `saveThemeChoice` and the new fields in `load()`; unknown or `custom` naipe text reads as null.
**Where**: `lib/data/repositories/drift_local_profile_repository.dart`
**Depends on**: T3
**Reuses**: existing `_row()` creation and failure codes
**Requirement**: PRF-09, PRF-11, PRF-15, PRF-18, PRF-20

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Integration tests (memory DB): each save writes only its fields and returns the new profile; values survive a new repository on the same DB; read/save failure codes.
- [x] Gate: full (the port is shared with rooms).

**Tests**: integration
**Gate**: full
**Commit**: `feat(profile-privacy): save the profile and its preferences`

---

### T5: `ProfilePhotoFiles` ✅ Done

**What**: Domain port plus `FilePickerProfilePhotoFiles`: `pick` (image filter, null on cancel, `picker_failed`), `store` (checks `ProfileRules.checkPhoto`, copies to `<docs>/profile/photo-<uuid>.<ext>`), `delete` (never fails), `resolve` (null when the file is missing).
**Where**: `lib/infrastructure/files/file_picker_profile_photo_files.dart`
**Depends on**: T2
**Reuses**: `FilePickerTrackFilePicker`, `uuidV4`
**Requirement**: PRF-39, PRF-40, PRF-41, PRF-42, PRF-43, PRF-50

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Tests with a temp profile folder: store copies with a fresh name; invalid type or 11 MB → `profile.photo-invalid` and nothing copied; delete of a missing file is fine; resolve of a missing file → null. The plugin call sits behind an injectable function.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(profile-privacy): pick and keep the profile photo`

---

### T6: `StorageUsageReader` ✅ Done

**What**: Domain port and `StorageUsage`, plus `FileStorageUsageReader` summing tracks, database (+ `-wal`/`-shm`), profile and temp folders in `Isolate.run`.
**Where**: `lib/infrastructure/files/file_storage_usage_reader.dart`
**Depends on**: T2
**Reuses**: `LibraryStoragePaths`
**Requirement**: PRF-46, PRF-48, PRF-49

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests with temp folders of known sizes: each category and the total; missing folders count 0; an unreadable root → `storage.usage-failed`.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(profile-privacy): measure the space the app uses`

---

### T7: `LocalDataEraser` ✅ Done

**What**: Domain port and `DriftFileLocalDataEraser`: delete every row of every table in one transaction (foreign keys off for it), then `<docs>/library`, `<docs>/profile` and the temp folder's contents; idempotent.
**Where**: `lib/infrastructure/files/local_data_eraser_impl.dart`
**Depends on**: T4
**Reuses**: `AppDatabase.allTables`
**Requirement**: PRF-32, PRF-34, PRF-35, PRF-36

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests (memory DB with songs, tracks, lyrics, history, custom naipes, profile + temp folders): every table empty and folders gone; the next `load()` creates a different device id; a folder delete that fails → `erase.files-failed` and a second run finishes; already-empty state succeeds.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(profile-privacy): erase everything the app stored`

---

### T8: `ChoiceTile` ✅ Done

**What**: Radio in a card per COMPONENTS (≥ 56 high, 2 px `accent` border when selected, naipe color dot + name), tap toggles off when already selected.
**Where**: `lib/presentation/widgets/choice_tile.dart`
**Depends on**: None
**Reuses**: `CantaeColors`, `CantaeSpacing`, `VoicePartColors`
**Requirement**: PRF-04, PRF-44, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: selected/unselected, both themes, semantics radio + checked, ≥ 44 dp, 130 % font.
- [x] Gate: `flutter test test/presentation/widgets/choice_tile_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add ChoiceTile`

---

### T9: `CantaeSwitch` ✅ Done

**What**: 52×32 switch in a ≥ 44 dp hit area, `accent` on / `switchOff` off, white thumb, label row.
**Where**: `lib/presentation/widgets/cantae_switch.dart`
**Depends on**: None
**Reuses**: `CantaeColors`
**Requirement**: PRF-08, PRF-19, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: on/off, tap calls back with the new value, semantics toggled, both themes, 130 % font.
- [x] Gate: `flutter test test/presentation/widgets/cantae_switch_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add CantaeSwitch`

---

### T10: `StorageBar` ✅ Done

**What**: Segmented bar by category in tints of `accent`, legend with each category in MB (one decimal, Geist Mono); zero categories still listed.
**Where**: `lib/presentation/widgets/storage_bar.dart`
**Depends on**: None
**Reuses**: `MonoNumbersText`
**Requirement**: PRF-46, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: legend values ("12,4 MB"), Geist Mono numbers, all-zero bar, both themes, 360 dp at 130 %, semantics summary.
- [x] Gate: `flutter test test/presentation/widgets/storage_bar_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add StorageBar`

---

### T11: `ProfileAvatar` ✅ Done

**What**: Circle with the photo (from a resolved path) or the name's initial (or a person glyph without a name); falls back to the initial when the image fails to load.
**Where**: `lib/presentation/widgets/profile_avatar.dart`
**Depends on**: None
**Reuses**: `CantaeColors`
**Requirement**: PRF-04, PRF-13, PRF-42, PRF-50

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: initial, photo, missing file → initial, both themes, semantics label.
- [x] Gate: `flutter test test/presentation/widgets/profile_avatar_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add ProfileAvatar`

---

### T12: `ProfileNotifier` ✅ Done

**What**: App-wide notifier replacing `localProfileProvider`: load, `completeOnboarding`, `saveEdit` (deletes the replaced photo), `setShowName`, `setTheme` (rolls back on failure), `eraseEverything` (closes the active room, erases, invalidates library providers, reloads), and a `Listenable` for the router; move existing readers to it.
**Where**: `lib/presentation/providers/profile_notifier.dart`
**Depends on**: T4, T5, T7
**Reuses**: `activeRoomProvider.close()`, `songsProvider`
**Requirement**: PRF-09, PRF-10, PRF-15, PRF-17, PRF-20, PRF-22, PRF-32, PRF-33, PRF-35, PRF-37, PRF-38, PRF-43

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Unit tests with the in-memory repo and fake ports: every action success/failure; rollback of theme and switch; erase calls close before erase; a second erase while one runs is ignored; after erase the profile has no name and a new device id.
- [x] Gate: full.

**Tests**: unit
**Gate**: full
**Commit**: `feat(profile-privacy): hold the profile in one notifier`

---

### T13: Routes and onboarding redirect ✅ Done

**What**: Pure `redirectFor(profileState, location)`; routes `onboarding`, `profile`, `profile-edit`, `your-data` (screens as placeholders until Phase 5); `redirect` + `refreshListenable`; app-level test fixtures seed a named profile by default.
**Where**: `lib/presentation/routing/app_router.dart`
**Depends on**: T12
**Reuses**: AD-012 named routes
**Requirement**: PRF-01, PRF-02, PRF-33

**Tools**: MCP: NONE · Skill: `flutter-routing`

**Done when**:
- [x] Router tests: no name → `/onboarding` from any route; named → `/onboarding` sends to `/`; read error → no redirect loop; existing app/E2E tests stay green with fixture-only changes (list them; any assertion change needs the user's OK).
- [x] Gate: full.

**Superseded test (approved by the user 2026-12-07):** `test/e2e/room_entry_flow_test.dart` seeds "Ana" as the saved name in Ana's profile database and no longer expects the "Como você quer aparecer na sala?" sheet (old lines 104–105: the sheet, typing "Ana" and "Salvar nome"). Every other assertion is unchanged. Fixture-only changes: `test/fixtures/room_phones.dart` and `test/e2e/track_upload_flow_test.dart` seed a named profile; `test/presentation/routing/app_router_test.dart` takes an optional profile in its harness.

**Tests**: unit
**Gate**: full
**Commit**: `feat(profile-privacy): send a new device to the onboarding`

---

### T14: Theme from the profile at startup ✅ Done

**What**: `main.dart` loads the profile before `runApp` and seeds `ProfileNotifier`; `CantaeApp` sets `themeMode` from `themeChoice`.
**Where**: `lib/main.dart`
**Depends on**: T13
**Reuses**: `AppTheme`
**Requirement**: PRF-17, PRF-18

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] `test/main_test.dart`: a saved dark choice paints the first frame dark; changing the choice repaints without restart.
- [x] Gate: full.

**Tests**: widget
**Gate**: full
**Commit**: `feat(profile-privacy): apply the saved theme from the first frame`

---

### T15: `ProfileForm` ✅ Done

**What**: Shared form: `ProfileAvatar`, "Escolher foto (opcional)" / "Remover foto", "Nome de exibição" (40 max, trimmed, hint "Digite seu nome para continuar."), 2×2 `ChoiceTile` naipe grid; photo toasts.
**Where**: `lib/presentation/screens/profile/profile_form.dart`
**Depends on**: T8, T11, T12
**Reuses**: `validateDisplayName`, `Toast`
**Requirement**: PRF-04, PRF-05, PRF-06, PRF-39, PRF-40, PRF-41, PRF-42, PRF-44

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: empty/space-only name invalid with the hint; 41st character ignored; photo chosen / invalid toast / cancelled; remove photo; naipe select and deselect; both themes; 130 %.
- [x] Gate: `flutter test test/presentation/screens/profile`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add the shared profile form`

---

### T16: Onboarding screen ✅ Done

**What**: Steps 1–3 with progress bars and "Passo N de 3", Voltar keeps input, step 3 switch, "Começar" saves and opens the Biblioteca, save error toast.
**Where**: `lib/presentation/screens/onboarding/onboarding_screen.dart`
**Depends on**: T9, T15
**Reuses**: `ProfileForm`, `CantaeSwitch`, `PrimaryButton`, `TonalButton`
**Requirement**: PRF-03, PRF-04, PRF-05, PRF-07, PRF-08, PRF-09, PRF-10, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: each step's exact texts; Continuar disabled while the name is empty; Voltar keeps the name; Começar saves all three choices; failure toast keeps step 3; one primary per step; both themes; 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/screens/onboarding`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add the onboarding`

---

### T17: Perfil screen ✅ Done

**What**: "‹ Biblioteca", profile card (avatar, name, naipe or "Sem naipe padrão", Editar), Aparência segments with help text and toasts, "Nas salas, mostrar" with "Meu nome" and toasts, "Seus dados" row with MB; loading and error states.
**Where**: `lib/presentation/screens/profile/profile_screen.dart`
**Depends on**: T9, T11, T12
**Reuses**: `SegmentedControl`, `CantaeSwitch`, `MonoNumbersText`, `InlineBanner`
**Requirement**: PRF-12, PRF-13, PRF-16, PRF-17, PRF-19, PRF-20, PRF-21, PRF-22, PRF-45, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: every text; each theme option applies and toasts; switch toasts both ways; error + Tentar de novo; no primary action besides none required; both themes; 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/screens/profile`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add the Perfil screen`

---

### T18: Editar perfil screen ✅ Done

**What**: `ProfileForm` prefilled, "Salvar perfil" primary, saves and returns with "Perfil salvo.", error toast.
**Where**: `lib/presentation/screens/profile/profile_edit_screen.dart`
**Depends on**: T15
**Reuses**: `ProfileForm`
**Requirement**: PRF-14, PRF-15, PRF-43

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: prefilled values; save updates the card and toasts; replaced photo file deleted; failure toast stays on the screen; both themes.
- [x] Gate: `flutter test test/presentation/screens/profile`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add the profile edit screen`

---

### T19: Seus dados screen ✅ Done

**What**: "‹ Perfil", "Seus dados", usage card (Calculando… / error / total + `StorageBar`), tonal destructive action, two-step `ConfirmSheet` with the APAGAR field, "Apagando…", error toast.
**Where**: `lib/presentation/screens/privacy/your_data_screen.dart`
**Depends on**: T10, T12
**Reuses**: `ConfirmSheet`, `StorageBar`, `TonalButton`, `Toast`
**Requirement**: PRF-27, PRF-28, PRF-29, PRF-30, PRF-31, PRF-35, PRF-38, PRF-46, PRF-47, PRF-48, PRF-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: every text; button enabled only with exactly "APAGAR" ("apagar", " APAGAR" stay disabled); cancel at either step erases nothing; erasing state ignores taps; failure toast keeps the action; no green primary; both themes; 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/screens/privacy`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): add the Seus dados screen`

---

### T20: Rooms send the chosen name ✅ Done

**What**: `roomDisplayName(profile, asMaster:)` ("Cantor sem nome" / "Mestre sem nome") used by `room_create_screen`, `room_join_screen` and `DisplayNameSheet.ensure`.
**Where**: `lib/presentation/screens/room/room_display_name.dart`
**Depends on**: T12
**Reuses**: `ProfileRules.roomIdentity`
**Requirement**: PRF-23, PRF-24, PRF-25, PRF-26

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Screen tests on create and join: name on → the saved name is used and the sheet does not open; name off → the hidden labels.
- [x] Gate: full.

**Tests**: widget
**Gate**: full
**Commit**: `feat(profile-privacy): send the chosen name to rooms`

---

### T21: Biblioteca avatar ✅ Done

**What**: The Biblioteca's profile button shows `ProfileAvatar` with the photo or initial.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T11, T12
**Reuses**: `ProfileAvatar`
**Requirement**: PRF-12

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Library screen test: initial shown; tap opens Perfil.
- [x] Gate: `flutter test test/presentation/screens/library`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(profile-privacy): show the profile avatar in the Biblioteca`

---

### T22: E2E — onboarding, profile and restart ✅ Done

**What**: Real `CantaeApp` on an empty in-memory DB: onboarding with "Ana Souza" + Contralto + name off → Biblioteca → Perfil → Escuro → rebuild the app on the same DB → Biblioteca, dark, switch off.
**Where**: `test/e2e/profile_flow_test.dart`
**Depends on**: T16, T17, T18, T21
**Reuses**: app test fixtures
**Requirement**: PRF-01, PRF-02, PRF-09, PRF-11, PRF-18

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] `[profile-e2e]` lines printed; assertions on route, theme and saved values.
- [x] Gate: full.

**Tests**: e2e
**Gate**: full
**Commit**: `test(profile-privacy): add the profile flow E2E`

---

### T23: E2E — erase everything ✅ Done

**What**: With a song, tracks, lyrics, history and a photo: Perfil → Seus dados → both confirmations → onboarding step 1 → finish → empty Biblioteca, new device id, folders gone; also a run with an active room that is closed first.
**Where**: `test/e2e/erase_flow_test.dart`
**Depends on**: T19, T22
**Reuses**: `room_loopback.dart`
**Requirement**: PRF-32, PRF-33, PRF-34, PRF-37

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] `[erase-e2e]` lines printed; no back navigation to old screens. The active-room run uses the real loopback phones (`room_phones.dart`): Ana is a member and leaves before the eraser runs.
- [x] Gate: full.

**Tests**: e2e
**Gate**: full
**Commit**: `test(profile-privacy): add the erase flow E2E`

---

### T24: E2E — hidden name in a room ✅ Done

**What**: Two phones on loopback: the singer with "Meu nome" off asks to join; the master sees "Cantor sem nome"; a master with the name off is listed as "Sala de Mestre sem nome"; no photo bytes on the wire.
**Where**: `test/e2e/hidden_name_flow_test.dart`
**Depends on**: T20
**Reuses**: `room_phones.dart`
**Requirement**: PRF-24, PRF-25, PRF-26

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] `[hidden-name-e2e]` lines printed. Every byte each phone sends is recorded: Ana's request carries "Cantor sem nome", never "Ana Souza", "photo", a PNG header or the photo's bytes; Bruno's never carry "Bruno".
- [x] Gate: full (2216 tests).

**Tests**: e2e
**Gate**: full
**Commit**: `test(profile-privacy): add the hidden name E2E`

---

### T25: UI_SPEC ✅ Done

**What**: Update §6.1 (steps 1–3), §6.13 (no Backup/Import rows yet, no "Minha foto"), §6.17 (no NAS note yet, Calculando/erro states) and the navigation map.
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: T22
**Reuses**: spec texts
**Requirement**: PRF-03, PRF-08, PRF-21, PRF-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Texts match the screens; build gate (analyze, format, layers; no code changed since the 2216-test run).

**Tests**: none
**Gate**: build
**Commit**: `docs(profile-privacy): describe the profile screens in the UI spec`

---

### T26: COMPONENTS ✅ Done

**What**: Document `ChoiceTile` (deselect), `CantaeSwitch`, `StorageBar` (legend, zero values) and the new `ProfileAvatar` with props and uses.
**Where**: `docs/design/COMPONENTS.md`
**Depends on**: T25
**Reuses**: existing entries
**Requirement**: PRF-51

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Entries match the widgets; build gate (2216 tests).

**Tests**: none
**Gate**: build
**Commit**: `docs(profile-privacy): document the profile components`

---

### T27: Wire the real profile screens into the routes ✅ Done

**What**: The `onboarding`, `profile`, `profile-edit` and `your-data` routes open `OnboardingScreen`, `ProfileScreen`, `ProfileEditScreen` and `YourDataScreen` instead of the "em breve" placeholders (left over from T16–T19).
**Where**: `lib/presentation/routing/app_router.dart`
**Depends on**: T16, T17, T18, T19
**Reuses**: AD-012 named routes
**Requirement**: PRF-01, PRF-12, PRF-14, PRF-21, PRF-33

**Done when**:
- [x] `test/presentation/routing/app_router_test.dart` asserts the real screens. Approved by the user on 2026-12-07: `find.text('Primeiro uso')` (4 places) → `find.byType(OnboardingScreen)`; "profile renders ComingSoonScreen" → `ProfileScreen`; the profile-edit / your-data placeholder test → `ProfileEditScreen` / `YourDataScreen`. The harness overrides the photo and storage ports with the profile fakes.
- [x] Gate: build (2212 tests).

**Tests**: unit
**Gate**: build
**Commit**: `fix(profile-privacy): open the real profile screens from the routes`

---

### T28: Startup seeds the profile through a tested function ✅ Done

**What**: Fix loop 1, gap 1 (sensor M4a survived). `main()` builds its container through `bootstrapContainer(overrides)`, which reads the profile before the first frame and seeds `initialProfileProvider`. A test runs that same function over an in-memory database.
**Where**: `lib/main.dart`, `test/main_test.dart`
**Requirement**: PRF-18, PRF-02

**Done when**:
- [x] `test/main_test.dart` "bootstrapContainer seeds the saved profile…": a named, dark profile gives a dark Biblioteca on the first frame on a light phone, with no onboarding.
- [x] M4a killed: removing the seed line turns that test red (`Expected: Brightness.dark, Actual: Brightness.light`).
- [x] Gate: quick (`flutter test test/main_test.dart`, 5 tests).

**Tests**: widget
**Gate**: quick
**Commit**: `fix(profile-privacy): seed the startup profile through a tested function`

---

### T29: Space measured through an off-isolate runner ✅ Done

**What**: Fix loop 1, gap 2 (PRF-49 had no evidence). `FileStorageUsageReader` takes a `run` function, default `Isolate.run`, and walks the folders only through it.
**Where**: `lib/infrastructure/files/file_storage_usage_reader.dart`, `test/infrastructure/files/file_storage_usage_reader_test.dart`
**Requirement**: PRF-49

**Done when**:
- [x] "the walk goes through the off-isolate runner, once per read": a runner that answers without walking is called once per `read()` and its figures are the result. A reader that walks on the calling isolate fails it.
- [x] Gate: quick (4 tests in the file).

**Tests**: integration
**Gate**: quick
**Commit**: `test(profile-privacy): prove the space is measured off the UI isolate`

---

### T30: E2E — a failed erase, then a retry that reaches step 1 ✅ Done

**What**: Fix loop 1, gap 3 (PRF-36 partial). In the erase E2E the library folder refuses to go once: the toast shows and the person stays on Seus dados; the retry through both confirmations reaches step 1.
**Where**: `test/e2e/erase_flow_test.dart`
**Requirement**: PRF-35, PRF-36

**Done when**:
- [x] First erase: toast "Não deu para apagar tudo. Tente de novo.", still `YourDataScreen` with the action, `library/` still there.
- [x] Retry: "Passo 1 de 3", `canPop()` false, `library/` gone, no songs left. Prints `[erase-e2e]` lines.
- [x] Gate: the erase E2E file (3 tests); the full suite runs after T32.

**Tests**: e2e
**Gate**: full
**Commit**: `test(profile-privacy): retry a failed erase in the erase E2E`

---

### T31: E2E — erase while hosting a room ✅ Done

**What**: Fix loop 1, gap 4 (PRF-37 Mestre branch only through a fake). Ana hosts a loopback room, Marina joins, Ana erases from Seus dados.
**Where**: `test/e2e/erase_flow_test.dart`
**Requirement**: PRF-37

**Done when**:
- [x] The eraser runs with no room open, Ana's room is gone, and Marina's `singerRoomProvider` ends with "O Mestre encerrou a sala.". Prints `[erase-e2e]` lines.
- [x] Gate: the erase E2E file (4 tests); the full suite runs after T32.

**Tests**: e2e
**Gate**: full
**Commit**: `test(profile-privacy): erase while hosting a room in the erase E2E`

---

### T32: Spec pins the step 1 and first-confirmation texts ✅ Done

**What**: Fix loop 1, gap 5 (spec-precision gaps PRF-03, PRF-28). spec.md now states the exact step 1 body and the first-confirmation consequence, which the screens already show, and the traceability rows point at the tests that assert them.
**Where**: `.specs/features/profile-privacy/spec.md`
**Requirement**: PRF-03, PRF-28

**Done when**:
- [x] PRF-03 and PRF-28 quote the texts; traceability cites `onboarding_screen_test.dart:134-139` and `your_data_screen_test.dart:171-176`.
- [x] Gate: build (after T28–T32).

**Tests**: none
**Gate**: build
**Commit**: `docs(profile-privacy): pin the step 1 and confirmation texts in the spec`

---

### T33: The default runner walks off the calling isolate ✅ Done

**What**: Fix loop 2 (sensor N4 survived: a default runner of `(w) async => w()` passed every test). A test builds `FileStorageUsageReader` with no `run` and calls `read()` under `IOOverrides.runWithIOOverrides` with an override that records every `File`/`Directory` made under the docs folder. A spawned isolate does not inherit the zone; the calling isolate does.
**Where**: `test/infrastructure/files/file_storage_usage_reader_test.dart`
**Requirement**: PRF-49

**Done when**:
- [x] Figures are correct (1000 / 300 / 700 / 60) and the override recorded no lookup.
- [x] N4 killed: with the default set to `(w) async => w()` the test fails (`Expected: empty`, lookups recorded); restored, `git diff -- lib` empty.
- [x] Gate: build.

**Tests**: integration
**Gate**: build
**Commit**: `test(profile-privacy): prove the default runner walks off the isolate`

---

## Phase Execution Map

```
Phase 1 -> Phase 2 -> Phase 3 -> Phase 4 -> Phase 5 -> Phase 6

Phase 1: T1, T2
Phase 2: T3, T4, T5, T6, T7
Phase 3: T8, T9, T10, T11
Phase 4: T12, T13, T14
Phase 5: T15, T16, T17, T18, T19, T20, T21
Phase 6: T22, T23, T24, T25, T26
```

Batches for sub-agents: A = Phases 1–2 (7 tasks), B = Phases 3–4 (7), C = Phase 5 (7), D = Phase 6 (5).

---

## Task Granularity Check

| Task | Scope | Status |
| --- | --- | --- |
| T1 | 1 entity file | ✅ Granular |
| T2 | 1 rule file | ✅ Granular |
| T3 | 1 table + its migration step | ✅ Cohesive |
| T4 | 1 port + its drift impl | ✅ Cohesive |
| T5–T7 | 1 port + its impl each | ✅ Cohesive |
| T8–T11 | 1 widget each | ✅ Granular |
| T12 | 1 notifier (+ moving its readers) | ✅ Cohesive |
| T13 | 1 router file (+ fixture seeds) | ✅ Cohesive |
| T14 | main.dart | ✅ Granular |
| T15–T19 | 1 screen each | ✅ Granular |
| T20 | 1 function + its 3 callers | ✅ Cohesive |
| T21 | 1 widget swap | ✅ Granular |
| T22–T24 | 1 E2E file each | ✅ Granular |
| T25–T26 | 1 doc each | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| --- | --- | --- | --- |
| T1 | None | Phase 1 start | ✅ |
| T2 | T1 | Phase 1 | ✅ |
| T3 | None | Phase 2 start | ✅ |
| T4 | T3 | Phase 2 | ✅ |
| T5 | T2 | Phase 1 → 2 | ✅ |
| T6 | T2 | Phase 1 → 2 | ✅ |
| T7 | T4 | Phase 2 | ✅ |
| T8–T11 | None | Phase 3 | ✅ |
| T12 | T4, T5, T7 | Phase 2 → 4 | ✅ |
| T13 | T12 | Phase 4 | ✅ |
| T14 | T13 | Phase 4 | ✅ |
| T15 | T8, T11, T12 | Phases 3–4 → 5 | ✅ |
| T16 | T9, T15 | Phase 5 | ✅ |
| T17 | T9, T11, T12 | Phases 3–4 → 5 | ✅ |
| T18 | T15 | Phase 5 | ✅ |
| T19 | T10, T12 | Phases 3–4 → 5 | ✅ |
| T20 | T12 | Phase 4 → 5 | ✅ |
| T21 | T11, T12 | Phases 3–4 → 5 | ✅ |
| T22 | T16, T17, T18, T21 | Phase 5 → 6 | ✅ |
| T23 | T19, T22 | Phase 6 | ✅ |
| T24 | T20 | Phase 5 → 6 | ✅ |
| T25 | T22 | Phase 6 | ✅ |
| T26 | T25 | Phase 6 | ✅ |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| --- | --- | --- | --- | --- |
| T1 | Domain entity | none | none | ✅ OK |
| T2 | Domain rules | unit | unit | ✅ OK |
| T3 | Data (schema) | integration | integration | ✅ OK |
| T4 | Data (repository) | integration | integration | ✅ OK |
| T5–T7 | Infrastructure (files) | integration | integration | ✅ OK |
| T8–T11 | Presentation (widgets) | widget | widget | ✅ OK |
| T12 | Presentation (notifier) | unit | unit | ✅ OK |
| T13 | Presentation (router) | unit | unit | ✅ OK |
| T14 | App entry | widget | widget | ✅ OK |
| T15–T21 | Presentation (screens) | widget | widget | ✅ OK |
| T22–T24 | Feature flow | e2e | e2e | ✅ OK |
| T25–T26 | Docs | none | none | ✅ OK |

## Requirement → Task map

| Requirement | Tasks |
| --- | --- |
| PRF-01, PRF-02 | T1, T13, T22 |
| PRF-03, PRF-04, PRF-05, PRF-06, PRF-07, PRF-08 | T15, T16 |
| PRF-09, PRF-10, PRF-11 | T4, T12, T16, T22 |
| PRF-12, PRF-13 | T17, T21 |
| PRF-14, PRF-15 | T18 |
| PRF-16, PRF-17, PRF-18 | T12, T14, T17, T22 |
| PRF-19, PRF-20, PRF-21, PRF-22 | T12, T17 |
| PRF-23, PRF-24, PRF-25, PRF-26 | T2, T20, T24 |
| PRF-27..PRF-31 | T19 |
| PRF-32..PRF-38 | T7, T12, T19, T23 |
| PRF-39..PRF-43 | T5, T15, T18 |
| PRF-44, PRF-45 | T8, T15, T17 |
| PRF-46..PRF-49 | T6, T10, T19 |
| PRF-50 | T5, T11 |
| PRF-51 | T8, T9, T10, T11, T15–T19, T26 |
