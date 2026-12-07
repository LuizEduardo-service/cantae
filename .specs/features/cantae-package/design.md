# cantae-package Design

**Spec**: `.specs/features/cantae-package/spec.md`
**Context**: `.specs/features/cantae-package/context.md`
**Status**: Approved (2026-12-07)

---

## Architecture Overview

A `.cantae` file holds the song manifest the room already sends, in a ZIP. The package reuses the room's model and rules. `RoomSongManifest` already has:

- the fields;
- the 32-track and 100 MB limits;
- the sha256 and format checks.

`ManifestPlanner.toSong` already turns a manifest into a `Song`. What is new:

- a JSON form of that manifest with a format version;
- a ZIP reader and writer that run in an isolate;
- two system ports, one for the share sheet and one for the file picker;
- the import flow, with its conflict choice.

Every plugin and `archive` call sits in `infrastructure/`, behind a domain port, as AD-013 does for `file_picker`.

```mermaid
graph TD
  Detail[SongDetailScreen: Exportar] --> EN[SongExportNotifier]
  EN --> EX[SongPackageExporter - data]
  EX --> PM[PackageManifest.fromSong - domain]
  EX --> ZA[SongPackageArchive port -> ZipSongPackageArchive, Isolate.run]
  EN --> SH[FileSharer port -> SharePlusFileSharer]

  Lib[LibraryScreen: Importar / Abrir pacote] --> IS[PackageImportScreen /import]
  IS --> IN[PackageImportNotifier]
  IN --> PK[SongPackagePicker port -> file_picker]
  IN --> IM[SongPackageImporter - data]
  IM --> ZA
  IM --> CR[PackageConflictRule.classify - domain]
  IM --> TFI[TrackFileImporter - reuse, content-addressed]
  IM --> Repo[SongRepository.save]
  IS --> CS[PackageConflictSheet: ChoiceTile x3]

  YD[YourDataScreen: Exportar meus dados] --> DN[PersonalDataExportNotifier]
  DN --> PDE[PersonalDataExport.build - domain]
  DN --> SH
```

**Approach chosen:** reuse `RoomSongManifest` as the package's content, and add only a JSON codec with a `formatVersion`.

**Alternative rejected:** a separate `PackageManifest` entity with its own validation. It would duplicate the limits and track rules the room already enforces, and the two copies would drift.

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `RoomSongManifest`, `ManifestTrack`, `ManifestTempo`, `RoomSongManifest.validate` | `lib/domain/rehearsal_room/room_song_manifest.dart:11-133` | The package content. `validate` gives the limits and track rules of PKG-12: 32 tracks, ≤ 100 MB each, sha256 format, accepted extensions, unique ids, valid custom naipe. `songRevision` is written as 0 and ignored on read. |
| `ManifestPlanner.toSong` | `lib/domain/rehearsal_room/manifest_planner.dart:28` | Manifest → `Song`; the importer then sets `origin: created` (PKG-14/15). |
| `ReceivedSongStore._withDeviceNaipes` | `lib/data/rehearsal_room/received_song_store.dart:81` | Moved, unchanged, to a shared `withDeviceNaipes(song, naipes)` in `lib/data/library/device_naipes.dart`. Both stores call it (PKG-36). |
| `TrackFileImporter.import/discard` | `lib/data/library/track_file_importer.dart:36,73` | Moves each staged track into `<docs>/library/tracks/<sha256>.<ext>`. It reuses an identical file (PKG-19), re-checks the hash after the copy, and `discard` rolls back only the files this import created. |
| `sha256OfFile` | `track_file_importer.dart:20` | Hashing in an isolate, for export (PKG-07) and staging. |
| `detectAudioFormat`, `audioHeaderLength` | `lib/domain/library/audio_file_check.dart` | The content check of each staged track (PKG-12). |
| `LibraryFileReleaser.release` | `lib/data/library/library_file_releaser.dart:32` | After "Substituir", deletes the old track files no song uses any more. |
| `uuidV4` | `lib/data/ids/uuid_v4.dart:7` | New song and track ids for "Manter as duas" (PKG-25). |
| `SongRepository.save` (`insertOnConflictUpdate` on `songs`, replaces tracks and lyrics) | `lib/data/repositories/drift_song_repository.dart:23-30` | New song and "Substituir". The songs row is updated, not deleted, so `rehearsal_logs` (FK cascade) stays (PKG-27). |
| `FilePickerTrackFilePicker` | `lib/infrastructure/files/file_picker_track_file_picker.dart` | Pattern for the package picker: `FileType.any`, with the content checked afterwards. |
| `ChoiceTile`, `ConfirmSheet` layout, `Toast`, `InlineBanner`, `EmptyState`, `PrimaryButton`/`TonalButton`/`DestructiveButton`, `MonoNumbersText` | `lib/presentation/widgets/` | The conflict sheet (PKG-20..24), the progress and error states, and the toasts. |
| `ComingSoonScreen` route `package-import` (`/import`) | `lib/presentation/routing/app_router.dart` | Points to the new `PackageImportScreen`. The Biblioteca entry points (`library_screen.dart:46,61`) keep calling it. |
| `profileProvider`, `RehearsalRepository` | profile-privacy, rehearsal-history | Source of "Meus dados" (PKG-32). |

### Integration Points

| System | Integration Method |
| --- | --- |
| pubspec | Adds `archive` (pure Dart) and `share_plus`, recorded as AD-022. `file_picker` is already there. |
| Detalhe da música | The NavPill "Exportar" (`song_detail_screen.dart:~204`) calls `SongExportNotifier.export(song)` instead of going to `/import`. |
| Seus dados | Secondary action "Exportar meus dados" (`your_data_screen.dart`). |
| Temp folder | `<temp>/cantae-share/` holds the last shared file and is emptied before each export (PKG-37). `<temp>/cantae-import/` is the staging folder, emptied when an import starts and ends. "Apagar tudo" already empties `<temp>` (AD-021). |
| Library providers | After a commit, invalidate `songsProvider` and the song's detail provider, as the editor does. |

---

## Components

### Domain (`lib/domain/package/`)

#### `PackageFailure`
- Codes:
  - `package.corrupt` (PKG-12)
  - `package.newer-version` (PKG-13)
  - `package.no-tracks` (PKG-03)
  - `package.build-failed` (PKG-04)
  - `package.share-failed`
  - `package.pick-failed`
  - `package.save-failed`

#### `SongPackage` (pure)
- `static const formatVersion = 1`, `manifestEntry = 'manifest.json'`, `maxManifestBytes = 1 MiB`.
- `static String trackEntry(ManifestTrack t)` → `tracks/<sha256>.<ext>`.
- `static Set<String> expectedEntries(RoomSongManifest m)` → `manifest.json` plus one entry per distinct hash.
- `static Result<Unit, PackageFailure> checkEntries(Iterable<String> names, RoomSongManifest m)`. The ZIP's names must equal `expectedEntries` exactly. This rejects:
  - a missing track;
  - an extra file;
  - `../`, absolute or backslash paths;
  - duplicate names.
- `static Result<RoomSongManifest, PackageFailure> accept(int version, RoomSongManifest m)` checks, in this order:
  1. version > 1 → `newer-version`;
  2. version < 1 → `corrupt`;
  3. `RoomSongManifest.validate`, then "at least one track" → `corrupt`.
- `static String fileName(String songName)`:
  - replaces `/ \ : * ? " < > |` and control characters with `-`;
  - trims;
  - an empty result becomes `musica`;
  - appends `.cantae` (PKG-01 edge case).

#### `PackageManifestFactory.fromSong(Song song, Map<String, ({String sha256, int size})> fileInfoByTrackId)` (pure)
- Builds a `RoomSongManifest` from these fields only: id, name, author, version, tempo, lyrics, and per-track naipe, custom naipe name, delay, playback flag, sha256, size and extension.
- No origin, `lastRehearsedAt`, file path or file name (PKG-05/06). `songRevision: 0`.
- Fails `no-tracks` when the song has neither tracks nor playback (PKG-03).

#### `PackageConflictRule.classify(Song? existing, RoomSongManifest incoming)` → `PackageArrival { isNew, identical, conflict }` (pure)
- `existing == null` → `isNew`.
- **identical** means every one of these is equal:
  - name, author and version;
  - tempo;
  - lyrics (text, onset, naipe, dynamics);
  - the track list as a multiset of (naipe, custom-name key, delay, playback, sha256).
- The existing song's hashes come from the content-addressed file names (`<sha256>.<ext>`). A name that is not a hash counts as different, so the case falls back to the sheet, which is the safe side (PKG-29).
- Otherwise → `conflict` (PKG-20).

#### `PackageChoice { keepBoth, ignore, replace }` and `PackageConflictRule.asCopy(Song s, String Function() newId)` (pure)
- `asCopy` gives a new song id, a new id for every track and `name: '<nome> (cópia)'` (PKG-25).

#### `PersonalDataExport.build(LocalProfile p, List<RehearsalLog> logs, Map<String,String> songNameById)` → `Map<String, Object?>` (pure)
- Profile fields:
  - `displayName`;
  - `defaultNaipe`;
  - `showNameInRooms`;
  - `theme`.
- `rehearsals: [...]`, one entry per log, with:
  - `song` (name, or `null` when deleted);
  - `startedAt` (ISO-8601);
  - `durationMs`;
  - `mode`;
  - `role`;
  - `participants`;
  - `loops`.
- No `deviceId`, `photoFile`, ids or paths (PKG-32/33).
- `static String fileName(DateTime today)` → `cantae-meus-dados-AAAA-MM-DD.json`.

#### Ports
- `SongPackageArchive` has two methods:
  - `write(String outPath, Uint8List manifestJson, Map<String,String> sourceByEntry)` → `Result<Unit, PackageFailure>`;
  - `open(String packagePath, String stagingDir)` → `Result<OpenedPackage, PackageFailure>`.
- `OpenedPackage { RoomSongManifest manifest; Map<String,String> stagedPathByEntry }`.
- `FileSharer.share(String path, {required String mimeType})` → `Result<ShareOutcome {shared, dismissed}, PackageFailure>`.
- `SongPackagePicker.pick()` → `Result<PickedPackage?{path, name}, PackageFailure>` and `releaseTemporaryFiles()`.

### Data

#### `PackageManifestJson` (`lib/data/package/package_manifest_json.dart`)
- `encode(RoomSongManifest)` → UTF-8 JSON with `formatVersion: 1`.
- `decode(Uint8List)` → `Result<(int version, RoomSongManifest), PackageFailure>`.
- The parser is strict:
  - every field must have its type;
  - a `naipe` must be one of the enum names;
  - an unknown key is ignored;
  - any type error → `corrupt`.
- The version is read first, so a v2 file with a new shape still reports `newer-version` (PKG-13).

#### `SongPackageExporter` (`lib/data/package/song_package_exporter.dart`)
1. Return `no-tracks` when the song has no tracks.
2. Empty `<temp>/cantae-share/` (PKG-37).
3. Hash and size each track file with `sha256OfFile` and `File.length`. A missing file → `build-failed`.
4. `PackageManifestFactory.fromSong`.
5. `archive.write(<temp>/cantae-share/<fileName>, json, {trackEntry: filePath})`. A failure → `build-failed`, and the partial file is deleted.
6. Return the path.

#### `SongPackageImporter` (`lib/data/package/song_package_importer.dart`)
- `open(path)`:
  1. Empty and create `<temp>/cantae-import/`.
  2. `archive.open`.
  3. `songs.getById(manifest.songId)`; a `NotFoundFailure` means a new song.
  4. `PackageConflictRule.classify`.
  5. Return a `StagedImport { manifest, staged, existing, arrival }`.
  6. If `identical`, clean the staging and return it.
- `commit(StagedImport s, PackageChoice? choice)`:
  1. Run `TrackFileImporter.import` for each staged entry (PKG-19).
  2. `ManifestPlanner.toSong` with the library paths, `origin: created`, then `withDeviceNaipes` (PKG-36).
  3. Apply the choice:
     - `keepBoth` → `asCopy`;
     - `replace` → keep the existing song's id and `lastRehearsedAt`, then release the old files;
     - `ignore` → no change.
  4. `songs.save`.
  5. On failure: `discard` the created files and return `save-failed`.
  6. Always clean the staging.
- `cancel(StagedImport)` → cleans the staging (PKG-28).
- The song row is written only after every hash has been checked twice: once at staging and once by `TrackFileImporter`. Nothing shows in the Biblioteca before that (PKG-16).

#### `PersonalDataExporter`
- Loads the profile, all logs and the song names in one `getAll`.
- `PersonalDataExport.build` → `jsonEncode` (indent 2).
- Writes to `<temp>/cantae-share/` after emptying it.
- Returns the path.

### Infrastructure

#### `ZipSongPackageArchive` (`lib/infrastructure/files/zip_song_package_archive.dart`)
- `write` runs in `Isolate.run`. It streams each track from disk into the ZIP with the STORE method (audio is already compressed) and writes `manifest.json` first (PKG-05/07).
- `open` runs in `Isolate.run` (PKG-18):
  1. Read the central directory; an unreadable file → `corrupt`.
  2. Read `manifest.json` (declared size ≤ 1 MiB), then `PackageManifestJson.decode`, then `SongPackage.accept`.
  3. `SongPackage.checkEntries` on the entry names.
  4. For each track entry, the declared uncompressed size must equal the manifest's `sizeBytes`. Extract to `staging/<sha256>.<ext>` through a sink that stops at `sizeBytes + 1` bytes; going over → `corrupt` (edge case "tamanho menor").
  5. Check the hash of the extracted file against the manifest.
  6. Run `detectAudioFormat` on the first 12 bytes; it must equal the extension.
- Any failure deletes the staging directory before returning (PKG-17).

#### `SharePlusFileSharer`
- Calls `SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: …)]))`.
- The status maps as follows:
  - `dismissed` → `dismissed`, and the screen shows no toast (PKG-08);
  - `success` or `unavailable` → `shared`. Android often cannot tell, so both count as done.
- An exception → `share-failed`.

#### `FilePickerSongPackagePicker`
- `FilePicker.pickFile(type: FileType.any)`. Android does not know the `.cantae` MIME type, so the content check decides.
- Cancel → `null`. Exception → `pick-failed`.

### Presentation

#### `SongExportNotifier` (family by song id)
- State: `idle | preparing`.
- `export(song)` does nothing while `preparing` (PKG-02). Otherwise it runs export → share and emits a one-shot event:
  - `noTracks` → toast "Adicione uma faixa antes de exportar.";
  - `failed` → toast "Não deu para criar o pacote. Tente de novo.";
  - `done` or `dismissed` → no toast.
- The NavPill shows "Preparando pacote…", disabled, inside a live region.

#### `PackageImportScreen` (route `package-import`, `/import`)
- On first frame it calls the picker. A cancel pops back to the Biblioteca (PKG-09/10).
- States:
  - **verifying**: "Verificando pacote…", live region, spinner (PKG-11);
  - **error**: `EmptyState`-style error with "Este pacote está corrompido ou foi alterado." or "Este pacote é de uma versão mais nova do Cantaê.", plus "Escolher outro pacote" and back (PKG-12/13);
  - **conflict**: the sheet opens over the screen.
- Endings:
  - `isNew`, or a confirmed copy or replace → `goNamed('song-detail')`, replacing `/import`, with the toast;
  - `identical` → pop with "Você já tem esta música." (PKG-29);
  - ignore → pop with "Pacote ignorado." (PKG-26);
  - cancel or sheet dismissed → pop, no toast (PKG-28).

#### `PackageImportNotifier`
- `Notifier` holding `PackageImportState`, one of:
  - `picking`
  - `verifying`
  - `error(code)`
  - `conflict(StagedImport, choice?)`
  - `saving`
  - `finished(outcome, songId?)`
- `choose(PackageChoice)`, `confirm()` and `cancel()`. `confirm` does nothing while no choice is made (PKG-22).

#### `PackageConflictSheet` (`lib/presentation/screens/package_import/package_conflict_sheet.dart`)
- Contents, top to bottom:
  - the file name in `MonoNumbersText` style;
  - the "✓ Pacote íntegro" badge (`InlineBanner` success tone, text not color only);
  - the title;
  - two columns, "Sua versão" and "Do pacote", each with version, "N faixas" and "N linhas" (numbers in Geist Mono).
- The three `ChoiceTile`s are a radio group with none selected. "Substituir a minha" uses the destructive tone.
- The warning text appears only when replace is chosen (PKG-24).
- Footer: Cancelar (S) and a confirm button whose text follows the choice. It is disabled with no choice, and `DestructiveButton` for replace (PKG-21..24).
- Built from the same layout as `ConfirmSheet`; no new shared component.

#### `PersonalDataExportNotifier` + the action in `YourDataScreen`
- A secondary `TonalButton` "Exportar meus dados". While running it shows "Exportando…", disabled, in a live region (PKG-30/35).
- A failure shows the toast "Não deu para exportar seus dados. Tente de novo." (PKG-34).

Strings follow the project's current pattern, which is constants in the screen file. The project has no l10n yet; that is recorded debt in STATE. Every screen uses tokens only (PKG-38).

---

## Data Models

```jsonc
// manifest.json (format version 1)
{
  "formatVersion": 1,
  "song": {
    "id": "3f0c…", "name": "Ave Verum", "author": "W. A. Mozart", "version": "1",
    "tempo": { "bpm": 72, "beatsPerMeasure": 4, "downbeatAccent": true },   // or null
    "lyrics": [ { "text": "Ave, ave verum", "onsetMs": 1200, "naipe": "soprano", "dynamics": "p" } ],
    "tracks": [ { "id": "a1…", "naipe": "soprano", "customNaipeName": null,
                  "startDelayMs": 0, "isPlayback": false,
                  "sha256": "9b…64hex", "sizeBytes": 3145728, "extension": "mp3" } ]
  }
}
```

```jsonc
// cantae-meus-dados-2026-12-07.json
{
  "exportedAt": "2026-12-07T19:40:00-03:00",
  "profile": { "displayName": "Ana Souza", "defaultNaipe": "contralto",
               "showNameInRooms": true, "theme": "system" },
  "rehearsals": [ { "song": "Ave Verum", "startedAt": "…", "durationMs": 750000,
                    "mode": "solo", "role": null, "participants": 1, "loops": 8 } ]
}
```

ZIP layout: `manifest.json` and `tracks/<sha256>.<ext>`, one per distinct hash. Nothing else.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| Song without tracks | `package.no-tracks` before any I/O | Toast "Adicione uma faixa antes de exportar." (PKG-03) |
| Track file missing, disk full, ZIP write error | `package.build-failed`; partial file deleted | Toast "Não deu para criar o pacote. Tente de novo."; no share sheet (PKG-04) |
| Share sheet closed | `ShareOutcome.dismissed` | Back to Detalhe, no toast (PKG-08) |
| Not a ZIP, bad manifest, missing or extra entry, path traversal, size, hash or format mismatch, over limits | `package.corrupt`; staging deleted | Error state "Este pacote está corrompido ou foi alterado."; Biblioteca unchanged (PKG-12/17) |
| `formatVersion` > 1 | `package.newer-version` | "Este pacote é de uma versão mais nova do Cantaê." (PKG-13) |
| Picker fails to open | `package.pick-failed` | Toast "Não deu para abrir o seletor de arquivos." and pop (PKG-39) |
| Save or copy fails during commit | `package.save-failed`; created files discarded | Toast "Não deu para importar a música. Tente de novo."; Biblioteca unchanged (PKG-40) |
| "Meus dados" write or share fails | failure | Toast "Não deu para exportar seus dados. Tente de novo." (PKG-34) |

The picker and save-failure toasts were approved by the user in Design and added to the spec as PKG-39 and PKG-40.

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| ZIP bomb or oversized entries; the `archive` decoder could inflate an entry fully into memory | `zip_song_package_archive.dart` (new) | A crafted pack could exhaust memory | Check each declared size against the manifest before extracting. Extract through a capped sink. The 1 MiB cap on `manifest.json` is checked before it is read. A test uses a pack whose declared size is smaller than the real one. |
| `archive` streaming API; Context7 has no entry for this package | infrastructure | Wrong API, or in-memory reads of up to 3.2 GB | **Uncertain:** archive 4.x is said to offer `InputFileStream`/`OutputFileStream`, `ZipDecoder().decodeStream` and `ZipFileEncoder`. The first infra task checks the pub.dev docs of the pinned version before writing code, and records the version in AD-022. |
| "Manter as duas" with the original track ids would collide on `song_tracks` keys | `drift_song_repository.dart:27` | Save fails, or it overwrites the original's tracks | `asCopy` gives new ids to the song and every track. The test imports a copy and checks that both songs keep their tracks. |
| "Substituir" through `save` would write `lastRehearsedAt = null` | `drift_song_repository.dart:23` (`insertOnConflictUpdate`) | The "last rehearsed" date is lost | The importer copies `lastRehearsedAt` from the existing song. The test checks it and that the history count stays (PKG-27). |
| Each track hashed twice on import (staging plus `TrackFileImporter`) | `track_file_importer.dart:56` | A large pack takes longer | Accepted: it reuses the proven content-addressed path. `shortcut:` noted for a move-instead-of-copy if import time is a problem on devices. |
| Share sheet results differ per platform (Android often returns `unavailable`) | `share_plus` | A false "dismissed" or false "done" | Only `dismissed` suppresses nothing, and no success toast exists, so a wrong status changes no visible behavior. |
| Real system picker and share sheet are not exercised in `flutter test` | infrastructure | Plugin wiring could break unseen | Fakes behind the ports in widget and E2E tests. A device-script section is added to the existing device test doc. |
| UI_SPEC has no "verificando" or export progress states | `docs/design/UI_SPEC.md` §6.15/§6.17 | Docs and code drift | Update UI_SPEC §6.15, §6.17 and §6.3 in the same branch (AGENTS.md §6). |

---

## Tech Decisions

| Decision | Choice | Rationale |
| --- | --- | --- |
| Package content model | `RoomSongManifest` plus a JSON codec with `formatVersion` | One set of limits and track rules for room and package. |
| ZIP library | `archive` (pure Dart), in `Isolate.run` | Battle-tested ZIP reading, including Zip64 and data descriptors. Hand-writing a ZIP reader is riskier than the dependency. |
| Track compression | STORE (no deflate) | Audio is already compressed. Deflate costs CPU for ~0 gain and makes declared sizes harder to bound. |
| Share sheet | `share_plus` behind `FileSharer` | User decision D1. Well-maintained Flutter Community plugin. |
| Picker type | `FileType.any` + content check | `.cantae` has no registered MIME type, and a custom extension filter is unreliable on Android. |
| Import UI | `/import` screen with progress and error states, and a sheet for the conflict | Reuses the existing route, and gives the error state a place to live. |
| Conflict identity | Same song id; "identical" compares metadata, lyrics and track hashes from file names | No extra hashing of the user's library just to compare. |

**AD-022 (to append to STATE.md):**
- **Decision:** the project adds two runtime dependencies:
  - `archive`, the version pinned at implementation, pure Dart, used only in `lib/infrastructure/files/` inside `Isolate.run`;
  - `share_plus`, used only in `lib/infrastructure/` behind the domain port `FileSharer`.

  A `.cantae` file is a ZIP holding `manifest.json` (format version 1, the `RoomSongManifest` fields) and `tracks/<sha256>.<ext>` stored uncompressed. On import, the whole pack is validated in a staging folder before any library write.
- **Rationale:** amends AD-004 as AD-011 and AD-013 did. RF41, RF42 and RF60 need a ZIP format and the system share sheet, which the Phase 0 list did not foresee. The user chose the share sheet (cantae-package D1).
