# cantae-package Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: `.specs/features/cantae-package/design.md`
**Status**: Approved (2026-12-07)

The user approved changing two existing assertions on 2026-12-07:
- `app_router_test.dart:300`, in T20;
- `song_detail_screen_test.dart:524`, in T21.

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute.
>
> Guidelines found:
> - `AGENTS.md` §5/§7: widget tests per state, both themes, semantics, ≥ 44 dp, 130 % font.
> - `CLAUDE.md`: failure-first for isolated systems, with the failure modes listed in the test file header before the code; E2E for features, with a reviewable artifact.
> - AD-005; AD-010 (`NativeDatabase.memory()` for repositories).
> - Memory: every bug gets a failing regression test in the same commit as its fix.
>
> Sampled:
> - `test/domain/rehearsal_room/*_test.dart`
> - `test/data/library/track_file_importer_test.dart`
> - `test/infrastructure/files/file_storage_usage_reader_test.dart`
> - `test/infrastructure/files/file_picker_profile_photo_files_test.dart`
> - `test/presentation/screens/privacy/*_test.dart`
> - `test/presentation/routing/app_router_test.dart`
> - `test/e2e/*_test.dart`

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain ports / failure types | none | Build gate | - | build gate |
| Domain rules (`package/`) | unit (failure modes first) | All branches; 1:1 to the PKG ACs the rule owns; every boundary (format version 0/1/2, 32/33 tracks, traversal names, every invalid file-name char) | `test/domain/package/*_test.dart` | `flutter test test/domain/package` |
| Data codec / orchestrators | integration (temp dirs, real ZIP, `NativeDatabase.memory()`) | Happy path, each failure code, staging and temp cleanup, rollback, history kept | `test/data/package/*_test.dart`, `test/data/library/*_test.dart` | `flutter test test/data` |
| Infrastructure ZIP | integration (temp dirs, crafted ZIPs) | Every PKG-12 case, the size-lie edge case, staging deleted on failure, runs off the calling isolate | `test/infrastructure/files/zip_song_package_archive_test.dart` | `flutter test test/infrastructure/files` |
| Infrastructure plugin wrappers (share, picker) | unit (plugin call injected, as `file_picker_profile_photo_files_test.dart` does) | Result mapping: cancel/null, dismissed, exception | `test/infrastructure/files/*_test.dart` | `flutter test test/infrastructure/files` |
| Presentation (notifiers) | unit (fake ports) | Every state, transition, guard (double tap, confirm without choice) and failure | `test/presentation/providers/*_test.dart` | `flutter test test/presentation/providers` |
| Presentation (sheet, screens) | widget | Every spec state with its exact text, both themes, 360 dp at 130 %, radio semantics, live regions, ≥ 44 dp | `test/presentation/screens/{package_import,song_detail,privacy}/*_test.dart` | `flutter test test/presentation/screens` |
| Feature flow | widget e2e (real `CantaeApp`, two in-memory DBs as two devices, temp dirs, fake picker/sharer) | Export → import on an empty device; tampered pack; each conflict choice; "Meus dados" JSON. Artifacts are printed `[package-e2e]`, `[conflict-e2e]` and `[mydata-e2e]` lines | `test/e2e/*_test.dart` | `flutter test test/e2e` |
| Docs | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (received-song store, routes, song detail, Seus dados) | `flutter test` |
| Build | After phase completion | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |

Setup before running any gate:
- Flutter lives at `D:\flutter\bin` (AD-007).
- Export `TEMP`/`TMP` to `D:\tmp_cantae_flutter` before `flutter test`.
- Run `flutter pub get` after T6.

---

## Execution Plan

Phases run in order; tasks within a phase run in order.

### Phase 1: Domain

```
T1 → T2 → T3 → T4
T1 → T5
```

### Phase 2: Dependencies, codec and system adapters

```
T6 → T7
T8
T6 → T9
T6 → T10
T11
```

### Phase 3: Data orchestration

```
T12 → T13 → T14
T15
```

### Phase 4: State

```
T16
T17
T18
```

### Phase 5: Screens

```
T19 → T20
T21
T22
```

### Phase 6: Flows and docs

```
T23 → T24
T25
T26
```

---

## Task Breakdown

### T1: Package failure and ports ✅ Done

**What**: In one file, add the following:
- `PackageFailure`, with the design's codes;
- `OpenedPackage`;
- `ShareOutcome { shared, dismissed }`;
- `PickedPackage`;
- the ports `SongPackageArchive`, `FileSharer` and `SongPackagePicker`, with the signatures from the design.

**Where**: `lib/domain/package/package_ports.dart`
**Depends on**: None
**Reuses**: `Failure`, `Result`, `Unit`, `RoomSongManifest`
**Requirement**: PKG-04, PKG-12, PKG-13

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] No Flutter, plugin or `dart:io` import; `check_layers.py` passes.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `feat(cantae-package): add package failure and ports`

---

### T2: `SongPackage` rules ✅ Done

**What**: Add the following to `SongPackage`:
- the constants `formatVersion = 1`, `manifestEntry` and `maxManifestBytes`;
- `trackEntry`;
- `expectedEntries`, one entry per distinct hash;
- `checkEntries`, which requires the exact set;
- `accept(version, manifest)`, which checks newer, then older, then `RoomSongManifest.validate`, then at least one track;
- `fileName(songName)`.

**Where**: `lib/domain/package/song_package.dart`
**Depends on**: T1
**Reuses**: `RoomSongManifest.validate`
**Requirement**: PKG-01, PKG-05, PKG-12, PKG-13

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes are listed in the test header first.
- [x] The tests cover:
  - a missing entry;
  - an extra entry;
  - `../x`, `/abs` and `tracks\\x` names;
  - a duplicate name;
  - two tracks sharing a hash, which need one entry;
  - versions 0, 1 and 2;
  - 33 tracks;
  - zero tracks;
  - every invalid file-name character (`/ \ : * ? " < > |` and control);
  - an all-invalid name becoming `musica.cantae`.
- [x] Gate: `flutter test test/domain/package`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): add package entry, version and file-name rules`

---

### T3: `PackageManifestFactory.fromSong` ✅ Done

**What**: Build a `RoomSongManifest` from a `Song` and the per-track `(sha256, size)`. It carries only the design's fields, with `songRevision: 0`, and fails `package.no-tracks` when the song has no track and no playback.
**Where**: `lib/domain/package/package_manifest_factory.dart`
**Depends on**: T2
**Reuses**: `ManifestTrack`, `ManifestTempo.fromSong`
**Requirement**: PKG-03, PKG-05, PKG-06

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover:
  - 4 tracks + playback + custom naipe + lyrics + tempo, mapped field by field;
  - no tempo;
  - extension lower-cased from the path;
  - no tracks → `no-tracks`;
  - a song with `origin: received` and `lastRehearsedAt` set gives a manifest with neither, and no path.
- [x] Gate: `flutter test test/domain/package`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): build the package manifest from a song`

---

### T4: `PackageConflictRule` ✅ Done

**What**: Add the following:
- `classify(Song? existing, RoomSongManifest incoming)` → `isNew | identical | conflict`, using the design's identity rule;
- `PackageChoice`;
- `asCopy(Song, newId)`, which gives a new song id, new track ids and `"<nome> (cópia)"`.

**Where**: `lib/domain/package/package_conflict_rule.dart`
**Depends on**: T3
**Reuses**: `customNaipeNameKey`
**Requirement**: PKG-20, PKG-25, PKG-29

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover:
  - no existing song → `isNew`;
  - identical content with tracks in a different order → `identical`;
  - a different name, author, version, tempo, lyric text, lyric onset, track delay, naipe or hash → `conflict`;
  - an existing file name that is not a hash → `conflict`;
  - a custom naipe whose name differs only in case → `identical`;
  - `asCopy` changes every id and keeps everything else.
- [x] Gate: `flutter test test/domain/package`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): classify an incoming package against the library`

---

### T5: `PersonalDataExport` ✅ Done

**What**: Add `build(profile, logs, songNameById, exportedAt)` → a JSON-ready map with the design's fields, and `fileName(today)` → `cantae-meus-dados-AAAA-MM-DD.json`.
**Where**: `lib/domain/package/personal_data_export.dart`
**Depends on**: T1
**Reuses**: `LocalProfile`, `RehearsalLog`
**Requirement**: PKG-31, PKG-32, PKG-33

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover:
  - "Ana Souza", contralto, the name hidden, dark theme and 2 logs → every field present;
  - a log whose song was deleted → `song: null`;
  - the serialized map contains neither the device id nor the photo file name;
  - the file name has zero-padded month and day.
- [x] Gate: `flutter test test/domain/package`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): build the personal data export`

---

### T6: Add `archive` and `share_plus`; record AD-022 ✅ Done

**What**: Two parts:
- Add `archive` and `share_plus` to `pubspec.yaml`. First read the pub.dev docs of the version you pin for the streaming ZIP API, since the design marks it uncertain.
- Append AD-022 to `.specs/STATE.md`, with the pinned versions.

**Where**: `pubspec.yaml`
**Depends on**: None
**Reuses**: AD-013 wording
**Requirement**: PKG-01, PKG-07, PKG-18

**Tools**: MCP: `context7` · Skill: `flutter-clean-architecture`

**Done when**:
- [x] `flutter pub get` succeeds; Android and iOS builds are not required here.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `chore(cantae-package): add archive and share_plus dependencies`

---

### T7: `PackageManifestJson` ✅ Done

**What**: `encode(RoomSongManifest)` and `decode(bytes)` → `(version, manifest)`, using the design's JSON shape. The parser is strict on types; the version is read before the body.
**Where**: `lib/data/package/package_manifest_json.dart`
**Depends on**: T6
**Reuses**: `RoomSongManifest`, `Naipe.values.byName` guarded
**Requirement**: PKG-05, PKG-12, PKG-13

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes are listed in the test header first.
- [x] The tests cover:
  - a round trip of a full manifest;
  - non-UTF-8 bytes;
  - non-JSON;
  - `formatVersion` missing or a string;
  - version 2 with an unknown body shape → version 2 returned (not corrupt);
  - an unknown naipe;
  - `sizeBytes` given as a string;
  - lyrics not a list;
  - an unknown extra key, which is ignored.
- [x] Gate: `flutter test test/data/package`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): encode and decode the package manifest as JSON`

---

### T8: Shared `withDeviceNaipes` ✅ Done

**What**: Move `ReceivedSongStore._withDeviceNaipes` unchanged into the top-level `withDeviceNaipes(song, naipes)`. `ReceivedSongStore` calls it.
**Where**: `lib/data/library/device_naipes.dart`
**Depends on**: None
**Reuses**: `received_song_store.dart:81-118`
**Requirement**: PKG-36

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] A new test checks that a "Barítono" custom track maps to the device's "barítono" naipe, keeping the device's id, playback included.
- [x] The existing `received_song_store` tests pass unchanged.
- [x] Gate: `flutter test`

**Tests**: unit
**Gate**: full
**Commit**: `refactor(cantae-package): share the device custom-naipe mapping`

---

### T9: `ZipSongPackageArchive` ✅ Done

**What**: Implement `SongPackageArchive` with `archive`:
- `write` streams STORE entries with `manifest.json` first;
- `open` runs the design's 6 validation steps.

Both run in `Isolate.run`. Any failure deletes the staging directory.

**Where**: `lib/infrastructure/files/zip_song_package_archive.dart`
**Depends on**: T6
**Reuses**: `PackageManifestJson`, `SongPackage`, `detectAudioFormat`, `sha256OfFile`
**Requirement**: PKG-05, PKG-07, PKG-12, PKG-13, PKG-17, PKG-18

**Tools**: MCP: `context7` · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes are listed in the test header first.
- [x] Crafted ZIPs in temp dirs cover:
  - a valid round trip;
  - not a ZIP;
  - no manifest;
  - a manifest over 1 MiB;
  - an extra file;
  - `../evil`;
  - a missing track;
  - a flipped byte, giving a hash mismatch;
  - a declared size smaller than the real data;
  - a WAV labelled `mp3`;
  - 33 tracks;
  - version 2.
- [x] Each failure leaves no staging directory.
- [x] A test proves the work runs off the calling isolate, as T33 of profile-privacy did.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): read and write .cantae ZIPs off the UI isolate`

---

### T10: `SharePlusFileSharer` ✅ Done

**What**: Implement `FileSharer` over `SharePlus.instance.share`, with the share call injectable. The design's status mapping applies; an exception → `package.share-failed`.
**Where**: `lib/infrastructure/files/share_plus_file_sharer.dart`
**Depends on**: T6
**Reuses**: `FilePickerProfilePhotoFiles` injection pattern
**Requirement**: PKG-01, PKG-08

**Tools**: MCP: `context7` · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover:
  - `dismissed` → `dismissed`;
  - `success` and `unavailable` → `shared`;
  - a throw → `share-failed`;
  - the shared `XFile` path and MIME type are passed through.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): share files through the system share sheet`

---

### T11: `FilePickerSongPackagePicker` ✅ Done

**What**: Implement `SongPackagePicker` with `FilePicker.pickFile(type: FileType.any)`, with the call injectable:
- cancel → `null`;
- no path or an exception → `package.pick-failed`;
- `releaseTemporaryFiles` is quiet.

**Where**: `lib/infrastructure/files/file_picker_song_package_picker.dart`
**Depends on**: None
**Reuses**: `FilePickerTrackFilePicker`
**Requirement**: PKG-09, PKG-10, PKG-39

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover cancel, a picked file, a null path, a throw, and a throwing release.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): pick a package file with the system chooser`

---

### T12: `SongPackageExporter` ✅ Done

**What**: Export a song:
1. `no-tracks` check;
2. empty `<temp>/cantae-share/`;
3. hash and size each file with `sha256OfFile`;
4. the factory;
5. `archive.write`.

It returns the package path. A missing file or a write error → `build-failed`, and the partial file is deleted.
**Where**: `lib/data/package/song_package_exporter.dart`
**Depends on**: None (Phase 2 delivers the ZIP archive)
**Reuses**: `sha256OfFile`, `PackageManifestFactory`, `SongPackage.fileName`
**Requirement**: PKG-01, PKG-03, PKG-04, PKG-05, PKG-06, PKG-07, PKG-37

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests in temp dirs with the real ZIP check:
  - the ZIP holds exactly the manifest and the 4 hash-named entries, with the right hashes;
  - the manifest has no `origin`, `lastRehearsedAt` or path;
  - a second export deletes the first file;
  - a deleted track file → `build-failed` and no file left;
  - "Ave/Verum: 2" → `Ave-Verum- 2.cantae`.
- [x] Gate: `flutter test test/data/package`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): export a song as a .cantae package`

---

### T13: `SongPackageImporter.open` and `cancel` ✅ Done

**What**: Open a package:
1. empty the `<temp>/cantae-import/` staging;
2. `archive.open`;
3. `songs.getById`;
4. `classify`;
5. return a `StagedImport`.

`identical` cleans the staging. `cancel` cleans the staging.
**Where**: `lib/data/package/song_package_importer.dart`
**Depends on**: T12
**Reuses**: `PackageConflictRule`, `SongRepository`
**Requirement**: PKG-12, PKG-13, PKG-16, PKG-17, PKG-28, PKG-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests with the in-memory DB and real ZIPs from T12's exporter cover:
  - an empty library → `isNew`, staging present, no song row;
  - the same song → `identical`, staging gone;
  - an extra track → `conflict`;
  - a corrupt pack → `corrupt`, staging gone;
  - `cancel` → staging gone and the library unchanged.
- [x] Gate: `flutter test test/data/package`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): open and classify an incoming package`

---

### T14: `SongPackageImporter.commit` ✅ Done

**What**: Commit an opened package:
1. `TrackFileImporter.import` each staged file;
2. `toSong` with `origin: created`, then `withDeviceNaipes`;
3. apply the choice:
   - `keepBoth` → `asCopy`;
   - `replace` → keep the id and `lastRehearsedAt`, then `LibraryFileReleaser.release` of the old paths;
   - `ignore` → nothing;
4. `save`.

On failure, discard the created files → `save-failed`. Always clean the staging.
**Where**: `lib/data/package/song_package_importer.dart` (modify)
**Depends on**: T13
**Reuses**: `TrackFileImporter`, `ManifestPlanner.toSong`, `withDeviceNaipes`, `LibraryFileReleaser`, `uuidV4`
**Requirement**: PKG-14, PKG-15, PKG-16, PKG-19, PKG-25, PKG-26, PKG-27, PKG-36, PKG-40

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] The tests cover:
  - a new song is saved as `created` with 4 tracks in `library/tracks`;
  - a track already in the library is reused, with no second copy and `created: false`;
  - `keepBoth` → two songs, both with their tracks, the copy named "(cópia)";
  - `replace` → same id, new tracks, the rehearsal log count unchanged, `lastRehearsedAt` kept, the old unused file deleted;
  - `ignore` → library unchanged, staging gone;
  - a failing repository save → created files deleted, reused file kept, `save-failed`;
  - a custom naipe maps to the device naipe.
- [x] Gate: `flutter test test/data`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): commit an imported package with the chosen outcome`

---

### T15: `PersonalDataExporter` ✅ Done

**What**: Load the profile, all rehearsal logs and the song names in one `getAll`. Then `PersonalDataExport.build`, `jsonEncode` with indent 2, and write to the emptied `<temp>/cantae-share/`. A read or write failure → failure.
**Where**: `lib/data/package/personal_data_exporter.dart`
**Depends on**: None
**Reuses**: `LocalProfileRepository`, `RehearsalRepository`, `SongRepository.getAll`
**Requirement**: PKG-31, PKG-32, PKG-33, PKG-34, PKG-37

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests with the in-memory DB and temp dir check:
  - the JSON file name;
  - every field;
  - the device id string appears nowhere in the file bytes;
  - a previous share file is deleted;
  - a failing repository → failure and no file.
- [x] Gate: `flutter test test/data/package`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(cantae-package): write the personal data export file`

---

### T16: `SongExportNotifier` ✅ Done

**What**: Add the following:
- a family notifier per song id with the states `idle | preparing`;
- `export(song)`, which does nothing while preparing, runs the exporter then the sharer, and emits the one-shot events `noTracks | failed | dismissed | done`;
- in the same file, the providers for the archive, the sharer and the exporter.

**Where**: `lib/presentation/providers/song_export_notifier.dart`
**Depends on**: None
**Reuses**: provider pattern of `song_repository_provider.dart`
**Requirement**: PKG-01, PKG-02, PKG-03, PKG-04, PKG-08

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Tests with fake ports cover:
  - a second `export` while preparing does not call the exporter again;
  - no tracks → `noTracks`, and the sharer is not called;
  - exporter failure → `failed`, and the sharer is not called;
  - a sharer failure → `failed`;
  - dismissed → `dismissed`;
  - the state returns to `idle` in every case.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): add the song export state`

---

### T17: `PackageImportNotifier` ✅ Done

**What**: Add the following:
- the `picking → verifying → error | conflict | saving → finished` state machine from the design;
- `start()`, `choose()`, `confirm()`, `cancel()` and `retry()`;
- the importer and picker providers.

`confirm()` without a choice does nothing.
**Where**: `lib/presentation/providers/package_import_notifier.dart`
**Depends on**: None
**Reuses**: `SongExportNotifier` provider pattern
**Requirement**: PKG-09, PKG-10, PKG-11, PKG-12, PKG-13, PKG-14, PKG-22, PKG-25, PKG-26, PKG-27, PKG-28, PKG-29, PKG-39, PKG-40

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Tests with fake ports cover each path:
  - cancel → finished(cancelled);
  - pick failure → finished(pickFailed);
  - corrupt → error(corrupt);
  - newer → error(newer);
  - isNew → saving → finished(imported, id);
  - identical → finished(alreadyHave);
  - conflict, with `confirm` ignored before `choose`;
  - each choice → its outcome;
  - `cancel` in conflict → importer.cancel;
  - a save failure → finished(saveFailed).
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): add the package import state machine`

---

### T18: `PersonalDataExportNotifier` ✅ Done

**What**: Add the states `idle | exporting`, a double-tap guard, exporter then sharer, the one-shot `failed` event, and the exporter provider.
**Where**: `lib/presentation/providers/personal_data_export_notifier.dart`
**Depends on**: None
**Reuses**: `SongExportNotifier` shape
**Requirement**: PKG-31, PKG-34, PKG-35

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] The tests cover the double-tap guard, exporter failure, sharer failure, dismissed with no event, and success.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(cantae-package): add the personal data export state`

---

### T19: `PackageConflictSheet` ✅ Done

**What**: The conflict sheet as specified in the design:
- file name (mono);
- "✓ Pacote íntegro";
- title;
- the "Sua versão" / "Do pacote" comparison;
- 3 `ChoiceTile`s, none selected;
- the replace warning;
- Cancelar and a confirm button whose text and style follow the choice.

**Where**: `lib/presentation/screens/package_import/package_conflict_sheet.dart`
**Depends on**: None
**Reuses**: `ChoiceTile`, `ConfirmSheet` layout, `DestructiveButton`, `PrimaryButton`, `InlineBanner`, `MonoNumbersText`
**Requirement**: PKG-20, PKG-21, PKG-22, PKG-23, PKG-24, PKG-38

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests cover:
  - every exact text;
  - the confirm button disabled with no choice;
  - each choice's button text, with replace using `DestructiveButton` and showing the warning;
  - radio semantics, with none checked at start;
  - light and dark themes;
  - 360 dp at 130 % with no overflow;
  - every target ≥ 44 dp.
- [x] Gate: `flutter test test/presentation/screens/package_import`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(cantae-package): add the package conflict sheet`

---

### T20: `PackageImportScreen` and the `package-import` route ✅ Done

**What**: Add the screen and point the route at it:
- The screen starts the notifier and shows:
  - verifying, in a live region;
  - the error state with "Escolher outro pacote";
  - the conflict sheet.
- On finish it navigates with the toasts from the design.
- The `package-import` route builds this screen instead of `ComingSoonScreen`.
- The `app_router_test.dart:300` assertion changes to `PackageImportScreen`, with the user's OK.

**Where**: `lib/presentation/screens/package_import/package_import_screen.dart`
**Depends on**: T19
**Reuses**: `EmptyState`, `Toast`, `CantaeScaffold`, `goNamed('song-detail')`
**Requirement**: PKG-09, PKG-10, PKG-11, PKG-12, PKG-13, PKG-14, PKG-25, PKG-26, PKG-27, PKG-28, PKG-29, PKG-38, PKG-39, PKG-40

**Tools**: MCP: NONE · Skill: `flutter-routing`, `flutter-ui-ux`

**Done when**:
- [x] Widget tests with a fake notifier or ports cover each state's exact text and these endings:
  - cancel pops, no toast;
  - imported → song-detail route + "Música importada.";
  - identical → pop + "Você já tem esta música.";
  - ignore → "Pacote ignorado.";
  - replace → "Música substituída.";
  - pick failure → "Não deu para abrir o seletor de arquivos.";
  - save failure → "Não deu para importar a música. Tente de novo.".
- [x] Both themes; 130 %.
- [x] Gate: `flutter test`

**Tests**: widget
**Gate**: full
**Commit**: `feat(cantae-package): add the package import screen`

---

### T21: Detalhe "Exportar" exports ✅ Done

**What**: The NavPill "Exportar" calls `SongExportNotifier.export`. It shows "Preparando pacote…", disabled, in a live region, and the failure and no-tracks toasts.
The `song_detail_screen_test.dart:524` test ("navigates to package-import") is replaced by export behavior tests, with the user's OK.
**Where**: `lib/presentation/screens/song_detail/song_detail_screen.dart`
**Depends on**: None
**Reuses**: `NavPill`, `Toast`
**Requirement**: PKG-01, PKG-02, PKG-03, PKG-04, PKG-08, PKG-38

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests with fake ports cover:
  - a tap → the sharer is called with `<nome>.cantae`;
  - while preparing → the label is shown and a second tap is ignored;
  - no tracks → toast;
  - a failure → toast;
  - dismissed → no toast;
  - the live-region semantics.
- [x] Gate: `flutter test`

**Tests**: widget
**Gate**: full
**Commit**: `feat(cantae-package): export from the song detail`

---

### T22: Seus dados "Exportar meus dados" ✅ Done

**What**: Add the secondary `TonalButton` "Exportar meus dados". It shows "Exportando…", disabled, in a live region, and the failure toast. UI_SPEC §6.17 does not move the erase action.
**Where**: `lib/presentation/screens/privacy/your_data_screen.dart`
**Depends on**: None
**Reuses**: `TonalButton`, `Toast`
**Requirement**: PKG-30, PKG-31, PKG-34, PKG-35, PKG-38

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests cover:
  - the action is present and not green;
  - a tap → the sharer gets `cantae-meus-dados-<today>.json`;
  - exporting → the label and a guard against a second tap;
  - a failure → toast;
  - both themes;
  - 130 %.
- [x] The existing Seus dados tests pass unchanged.
- [x] Gate: `flutter test`

**Tests**: widget
**Gate**: full
**Commit**: `feat(cantae-package): export personal data from Seus dados`

---

### T23: E2E — export on one device, import on another ✅ Done

**What**: Run two `CantaeApp`s, each with its own in-memory DB and docs dir, with a fake sharer that captures the file and a fake picker that returns it:
1. Export "Ave Verum" (4 tracks + lyrics) on A.
2. Import on an empty B and check the song is there with its tracks.
3. Import a copy with one byte flipped and check the error, with B unchanged.

Print `[package-e2e]` lines with the hashes, entry list and outcomes.
**Where**: `test/e2e/song_package_flow_test.dart`
**Depends on**: None
**Reuses**: e2e fixtures from profile-privacy
**Requirement**: PKG-01, PKG-05, PKG-06, PKG-12, PKG-14, PKG-15, PKG-16, PKG-19

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] The artifact lines are printed.
- [x] The imported song opens in the editor (PKG-15).
- [x] Gate: `flutter test test/e2e`

**Tests**: e2e
**Gate**: full
**Commit**: `test(cantae-package): prove export and import across two devices`

---

### T24: E2E — conflict choices ✅ Done

**What**: With "Ave Verum" on B and a rehearsal log, import A's pack with an extra track 4 times:
- keep both;
- ignore;
- cancel;
- replace, checking the history count kept.

Also import an identical pack → "Você já tem esta música.". Print `[conflict-e2e]` lines.
**Where**: `test/e2e/song_package_conflict_test.dart`
**Depends on**: T23
**Reuses**: T23 helpers
**Requirement**: PKG-20, PKG-25, PKG-26, PKG-27, PKG-28, PKG-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Each choice's library state is asserted and printed.
- [x] Gate: `flutter test test/e2e`

**Tests**: e2e
**Gate**: full
**Commit**: `test(cantae-package): prove each conflict choice end to end`

---

### T25: E2E — Meus dados ✅ Done

**What**: Set up profile "Ana Souza" and 2 rehearsals, tap "Exportar meus dados", and read the captured JSON. Check the fields and that the device id and photo are absent. Print `[mydata-e2e]` lines.
**Where**: `test/e2e/personal_data_export_test.dart`
**Depends on**: None
**Reuses**: profile-privacy e2e fixtures
**Requirement**: PKG-30, PKG-31, PKG-32, PKG-33

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] The artifact lines are printed.
- [x] Gate: `flutter test test/e2e`

**Tests**: e2e
**Gate**: full
**Commit**: `test(cantae-package): prove the personal data export end to end`

---

### T26: Docs — UI_SPEC and the device script ✅ Done

**What**: Update UI_SPEC as follows:
- §6.15: verifying, error and "newer version" states, the toasts, and the import screen;
- §6.3: the Exportar progress;
- §6.17: "Exportar meus dados" is live.

Add `docs/device-test-cantae-package.md`, covering the real share sheet, the real picker and a WhatsApp/Drive round trip.
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: None
**Reuses**: `docs/device-test-room-visitor.md` format
**Requirement**: PKG-38

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] The UI_SPEC states match the screens' texts.
- [x] The device script has numbered steps with expected results.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `docs(cantae-package): document package screens and the device script`

---

### T27: Fix — the Biblioteca and Detalhe refresh after an import ✅ Done

**What**: Validation iteration 1 found that mutant M11 survived: dropping `_onSaved` (the `songsProvider` / `songByIdProvider` invalidation) failed no test, because the E2E read the library from the database and only looked at screens that were not cached yet. In the conflict E2E, Ana now has 3 tracks (no Baixo, "Incompleta"). After "Manter as duas", the test goes back to the Biblioteca and checks the copy on screen. Before "Substituir", it opens Ana's Detalhe so the song is cached as "Incompleta"; after the replace, the Detalhe on screen no longer says "Incompleta".
**Where**: `test/e2e/song_package_conflict_test.dart`
**Depends on**: T24
**Reuses**: T23 helpers
**Requirement**: PKG-14, PKG-25, PKG-27

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Removing only `ref.invalidate(songsProvider)` fails the Biblioteca check; removing only `ref.invalidate(songByIdProvider(songId))` fails the Detalhe check.
- [x] Gate: `flutter test test/e2e`

**Tests**: e2e
**Gate**: full
**Commit**: `test(cantae-package): prove the screens refresh after an import`

---

### T28: Fix — PKG-38 for the Detalhe export state ✅ Done

**What**: Validation iteration 1 found that "Preparando pacote…" was rendered only in the light theme at the default scale. A widget test now holds the exporter on a `Completer` and pumps the Detalhe at 360 dp with 130 % text, in the light and dark themes. It checks that nothing overflows, that "Preparando pacote…" shows, and that its `NavPill` is at least 44 × 44 dp.
**Where**: `test/presentation/screens/song_detail/song_detail_screen_test.dart`
**Depends on**: T21
**Reuses**: the PKG-38 pattern of `your_data_screen_test.dart`
**Requirement**: PKG-38

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Dropping the `Flexible` around `topRight` in `CantaeScaffold` makes both tests fail with an overflow. The 44 dp minimum itself is guarded by `nav_pill_test.dart:157`: at 130 % the label wraps, so the pill is taller than 44 dp here anyway.
- [x] Gate: `flutter test test/presentation/screens/song_detail`

**Tests**: widget
**Gate**: quick
**Commit**: `test(cantae-package): cover the export state in both themes at 130 %`
