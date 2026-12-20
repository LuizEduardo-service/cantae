# studio Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: `.specs/features/studio/design.md`
**Status**: Approved (2026-12-13)

Changing existing assertions is limited to the `studio` route moving to `/studio/:id` (T22: `app_router_test.dart` and the callers' tests in `song_detail_screen_test.dart` and `track_align_screen_test.dart`). Design approval on 2026-12-13 covers that change. No other existing test may be weakened or deleted.

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute.
>
> Guidelines found:
> - `AGENTS.md` §5/§7: widget tests per state, both themes, semantics, ≥ 44 dp, 130 % font.
> - `CLAUDE.md`: failure-first for isolated systems (failure modes listed in the test file header before the code); E2E for features, with a reviewable artifact.
> - AD-005; AD-010 (`NativeDatabase.memory()` for repositories).
> - Memory: every bug gets a failing regression test in the same commit as its fix.
> - Lessons L-038 (one assertion per clause of a compound AC) and L-048 (after a save behind a cached provider, assert on screen).
>
> Sampled:
> - `test/domain/package/*_test.dart`
> - `test/data/library/song_tracks_saver_test.dart`, `track_file_importer_test.dart`
> - `test/infrastructure/database/*_test.dart`
> - `test/infrastructure/audio/fakes/fake_just_audio_platform.dart`
> - `test/presentation/providers/package_import_notifier_test.dart`
> - `test/presentation/screens/song_detail/song_detail_screen_test.dart`
> - `test/e2e/song_package_flow_test.dart`
> - `integration_test/background_audio_test.dart`

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain ports / failure types | none | Build gate | - | build gate |
| Domain rules (`studio/`) | unit (failure modes first) | All branches; 1:1 to the STU ACs each rule owns; every boundary (499/500 ms, 16/17 segments, end = source end, `mm:ss.s` malformed forms, negative, end ≤ start) | `test/domain/studio/*_test.dart` | `flutter test test/domain/studio` |
| Database schema / migration | integration (`NativeDatabase.memory()`, v7 → v8) | New tables exist, v7 rows survive, cascade from songs | `test/infrastructure/database/*_test.dart` | `flutter test test/infrastructure/database` |
| Data repositories / orchestrators | integration (temp dirs, `NativeDatabase.memory()`, fake `AudioToolkit`, real `SongTracksSaver`) | Happy path, each failure code, cleanup of every file created, cancel, rollback | `test/data/studio/*_test.dart` | `flutter test test/data/studio` |
| Infrastructure FFmpeg toolkit | unit (argument builder) + device integration (emulator) | Argument list shape and time formatting; on the emulator: probe, waveform, cut within ±50 ms, cancel, unreadable file | `test/infrastructure/audio/*_test.dart`, `integration_test/studio_toolkit_test.dart` | `flutter test test/infrastructure/audio` + `flutter test integration_test/studio_toolkit_test.dart -d emulator-5554` |
| Infrastructure channel / bootstrap | unit (mocked `MethodChannel`) / integration (temp dirs) | Value, null on missing plugin or error; temp folder emptied | `test/infrastructure/{files,studio}/*_test.dart` | `flutter test test/infrastructure` |
| Presentation (notifier, preview player) | unit (fake ports, `FakeJustAudioPlatform`) | Every state and transition of the design's state machine, debounce save, guards, invalidation | `test/presentation/providers/studio_*_test.dart` | `flutter test test/presentation/providers` |
| Presentation (widgets, sheets, screen) | widget | Every spec state with its exact text, both themes, 360 dp at 130 %, slider/radio semantics, live regions, ≥ 44 dp | `test/presentation/{widgets,screens/studio,screens/song_detail}/*_test.dart` | `flutter test test/presentation` |
| Feature flow | widget e2e (real `CantaeApp`, in-memory DB, temp dirs, fake picker and fake `AudioToolkit` writing real files) | Import → segments → extract → result → Alinhamento; cancel; one failed segment; draft across restart; package and erase exclude the draft. Artifacts printed as `[studio-e2e]` and `[studio-draft-e2e]` lines | `test/e2e/studio_*_test.dart` | `flutter test test/e2e` |
| Dependency / config (`pubspec.yaml`) | none | Build gate (debug APK builds) | - | build gate |
| Docs | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (schema, routes, song detail, song delete) | `flutter test` |
| Build | After phase completion | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |
| Device | T10 only | `flutter test integration_test/studio_toolkit_test.dart -d emulator-5554` |

Setup before running any gate:
- Flutter lives at `D:\flutter\bin` (AD-007).
- Export `TEMP`/`TMP` to `D:\tmp_cantae_flutter` before `flutter test`.
- Run `flutter pub get` after T6, and `dart run build_runner build` after T7.
- The device gate needs the `Medium_Phone_API_37.0` emulator booted cold (`-no-snapshot-load -no-boot-anim -gpu swiftshader_indirect`).

---

## Execution Plan

Phases run in order; tasks within a phase run in order.

### Phase 1: Domain

```
T1 → T2
T1 → T3
T1 → T4
T1 → T5
```

### Phase 2: Schema, engine and platform

```
T6 → T10
T7 → T8
T9
T6 → T11
```

### Phase 3: Data orchestration

```
T12
T13
```

### Phase 4: State

```
T14 → T16
T15 → T16
```

### Phase 5: Components

```
T17
T18
T19
T20
```

### Phase 6: Screen and integration

```
T21 → T22
T23
T24
```

### Phase 7: Flows and docs

```
T25 → T26
T27
```

### Phase 8: Validation fixes

```
T28
T29
T30
T31
T32
```

---

## Task Breakdown

### T1: Studio entities, limits and failure ✅ Done

**What**: Add `StudioFailure` (codes `studio.unreadable`, `studio.too_large`, `studio.no_space`, `studio.extract_failed`, `studio.cancelled`, `studio.source_missing`), `SegmentTarget` (naipe / custom / playback, value equality, `matchesTrack(SongTrack)`), `SegmentStatus`, `StudioSegment`, `StudioSource`, `StudioDraft` (source + segments) and `StudioLimits` with the design's values.
**Where**: `lib/domain/studio/studio_draft.dart`
**Depends on**: None
**Reuses**: `Failure`, `Naipe`, `SongTrack`
**Requirement**: STU-13, STU-14

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] No Flutter, plugin or `dart:io` import; `check_layers.py` passes.
- [x] Failure modes listed first; tests cover `matchesTrack` for a standard naipe, a custom naipe (by id, not by name), Playback, and a non-matching track; equality and hash of each target kind.
- [x] Gate: `flutter test test/domain/studio`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): add studio draft entities and limits`

---

### T2: Studio ports ✅ Done

**What**: Add the ports `AudioToolkit` (`probeDurationMs`, `waveform`, `extract` returning `ExtractionJob` with `progress`, `done`, `cancel`), `StudioDraftRepository` (`load`, `saveSource`, `saveSegments`, `discard`, `exists`) and `FreeSpaceReader` (`freeBytes`, nullable), with the design's signatures.
**Where**: `lib/domain/studio/studio_ports.dart`
**Depends on**: T1
**Reuses**: `Result`, `Unit`
**Requirement**: STU-32, STU-38, STU-47

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] `Uint8List` comes from `dart:typed_data` (allowed); no other platform import; `check_layers.py` passes.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `feat(studio): add audio toolkit, draft and free space ports`

---

### T3: `TimeCode` ✅ Done

**What**: `TimeCode.parse("mm:ss.s")` → ms or `time.format`; `TimeCode.format(ms)` → `mm:ss.s` (one decimal, rounded down to 100 ms).
**Where**: `lib/domain/studio/time_code.dart`
**Depends on**: T1
**Reuses**: `Result`, `ValidationFailure`
**Requirement**: STU-03, STU-12, STU-17, STU-21

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests: `05:23.5` ↔ 323 500; `00:00.0`; `60:00.0`; `20:00.0` from 1 200 000; empty; `5:3`; `05:60.0`; `05:23.55`; letters; negative sign; spaces; `format(1999)` = `00:01.9`.
- [x] Gate: `flutter test test/domain/studio`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): parse and format mm:ss.s time codes`

---

### T4: `SegmentRules` ✅ Done

**What**: `check(segments, sourceMs)` → issues per segment (`noTarget`, `tooShort`, `duplicateTarget`, `outOfBounds`, `overlap`); `canExtract`; `moveStart` / `moveEnd` (`time.out_of_range`, `time.order`); `newAt(playheadMs, sourceMs, id)`; `canAdd(segments)` (max 16).
**Where**: `lib/domain/studio/segment_rules.dart`
**Depends on**: T1
**Reuses**: `StudioLimits`
**Requirement**: STU-10, STU-13, STU-15, STU-16, STU-17, STU-18, STU-19, STU-22, STU-62

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests cover 499 vs 500 ms; two segments with the same naipe, same custom id, both Playback; no target; overlap of different targets (informative, does not block); touching segments (end = next start) do not overlap; end = source end accepted; end > source end rejected; start < 0; end ≤ start; `newAt` near the end clamps to the source end; 16 segments block `canAdd`; `canExtract` false when every segment is already extracted.
- [x] Gate: `flutter test test/domain/studio`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): add segment rules`

---

### T5: `ExtractionPlan` ✅ Done

**What**: `ExtractionPlan.build(song, segments)` → segments to extract in order (not `extracted`), `replaced` targets that already have a track in the song as it is now, `estimatedBytes` (duration × 192 kbps / 8 × 1.1).
**Where**: `lib/domain/studio/extraction_plan.dart`
**Depends on**: T1
**Reuses**: `SegmentTarget.matchesTrack`
**Requirement**: STU-29, STU-61

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests: no existing track → empty `replaced`; Soprano and a custom naipe already present → both listed once; a track added to the song after the draft was made counts (STU-61); extracted segments are skipped; estimate for a 5-minute segment.
- [x] Gate: `flutter test test/domain/studio`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): plan which tracks an extraction replaces`

---

### T6: Add `ffmpeg_kit_flutter_new_audio` ✅ Done

**What**: Add `ffmpeg_kit_flutter_new_audio: ^2.6.2` (AD-023); confirm Android `minSdk` stays compatible (≥ 24, project 26).
**Where**: `pubspec.yaml`
**Depends on**: None
**Reuses**: AD-023
**Requirement**: STU-32

**Tools**: MCP: `context7` · Skill: `flutter-quality-gates`

**Done when**:
- [x] `flutter pub get` resolves; `flutter build apk --debug --target-platform android-x64` succeeds.
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `chore(studio): add ffmpeg kit audio dependency`

---

### T7: Studio tables and migration v8 ✅ Done

**What**: Add `StudioSourcesTable` and `StudioSegmentsTable` as in the design; register them; `schemaVersion` 8 with `createTable` for both in `onUpgrade` (`from < 8`).
**Where**: `lib/infrastructure/database/tables/studio_tables.dart`
**Depends on**: None
**Reuses**: migration pattern in `app_database.dart`
**Requirement**: STU-47, STU-54

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Tests: a v7 database with a song upgrades to v8 and keeps the song; both tables accept rows; deleting the song cascades to its source and segments.
- [x] Gate: full (`flutter test`).

**Tests**: integration
**Gate**: full
**Commit**: `feat(studio): add studio draft tables with migration v8`

---

### T8: `DriftStudioDraftRepository` ✅ Done

**What**: Implement `StudioDraftRepository`: load source + segments ordered by `position`; `saveSource`; `saveSegments` replaces the song's segments in one transaction; `discard` deletes the rows and `library/studio/<songId>/`; `exists`.
**Where**: `lib/data/studio/drift_studio_draft_repository.dart`
**Depends on**: T7
**Reuses**: `LibraryStoragePaths`, drift repository pattern (AD-010)
**Requirement**: STU-47, STU-48, STU-50, STU-54

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: round trip of each target kind and status; order kept; save twice keeps only the second list; `discard` removes rows and folder; `discard` with no draft succeeds; `exists` true/false; `load` with no draft returns null.
- [x] Gate: `flutter test test/data/studio`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(studio): persist the studio draft`

---

### T9: Free space channel ✅ Done

**What**: `MethodChannelFreeSpaceReader` on `cantae/storage` (`freeBytes`), Android handler in `MainActivity.kt` (`StatFs(filesDir.path).availableBytes`), iOS handler in `AppDelegate.swift` (`volumeAvailableCapacityForImportantUsageKey`). Missing plugin or error → null.
**Where**: `lib/infrastructure/files/method_channel_free_space_reader.dart`
**Depends on**: None
**Reuses**: `cantae/system_settings` channel pattern
**Requirement**: STU-38

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests (mocked channel): value returned; `MissingPluginException` → null; `PlatformException` → null; non-int → null.
- [x] Kotlin compiles in the T6 debug build command.
- [x] Gate: `flutter test test/infrastructure/files`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): read free storage through a platform channel`

---

### T10: `FfmpegAudioToolkit` ✅ Done

**What**: Implement `AudioToolkit` with FFmpegKit: `probeDurationMs` (FFprobe), `waveform` (PCM mono 2 kHz to a temp file, peaks in `Isolate.run`, temp deleted), `extract` (`executeWithArgumentsAsync` with the design's argument list, statistics → progress ms, cancel → `studio.cancelled`). A pure `cutArguments(...)` builds the list and formats seconds with 3 decimals. Logs silenced (STU-59).
**Where**: `lib/infrastructure/audio/ffmpeg_audio_toolkit.dart`
**Depends on**: T6
**Reuses**: spike test (`studio_spike_test.dart.keep` in the scratchpad)
**Requirement**: STU-05, STU-07, STU-32, STU-33, STU-58, STU-59, STU-62

**Tools**: MCP: `context7` · Skill: NONE

**Done when**:
- [x] Unit tests for `cutArguments`: list shape, `600500` → `600.500`, a path with spaces and `;` stays one element.
- [x] `integration_test/studio_toolkit_test.dart` on the emulator, artifact `[studio-toolkit]` lines: probe of a generated 20-minute MP3; waveform at 10 peaks/s has 12 000 bytes; four cuts within ±50 ms, one ending at the source end; cancel returns `studio.cancelled`; a renamed PNG fails probe.
- [x] Gate: quick + device.

**Tests**: integration
**Gate**: full
**Commit**: `feat(studio): cut audio with ffmpeg kit behind the toolkit port`

---

### T11: `bootstrapStudio()` ✅ Done

**What**: Delete `<temp>/studio/` at startup and register the FFmpegKit LGPL notice in `LicenseRegistry`; call it from `main.dart`.
**Where**: `lib/infrastructure/studio/studio_bootstrap.dart`
**Depends on**: T6
**Reuses**: `bootstrapBackgroundAudio` call pattern in `main.dart`
**Requirement**: STU-60

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests (temp dir): leftover run folders and files deleted; missing folder is fine; files outside `studio/` untouched; `LicenseRegistry.licenses` contains the FFmpegKit entry.
- [x] Gate: `flutter test test/infrastructure/studio`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(studio): clear studio temp files at startup`

---

### T12: `StudioSourceImporter` ✅ Done

**What**: Import a picked file into `library/studio/<songId>/source.<ext>`: size check before copying (400 MB), `.part` + rename, `detectAudioFormat`, `probeDurationMs`, 60-minute limit, waveform to `waveform.bin` (failure → `hasWaveform = false`), save the source row; release the picker copies. Any failure deletes what it created.
**Where**: `lib/data/studio/studio_source_importer.dart`
**Depends on**: None
**Reuses**: `detectAudioFormat`, `sha256OfFile`, `TrackFilePicker.releaseTemporaryFiles`, `DriftStudioDraftRepository`
**Requirement**: STU-03, STU-05, STU-06, STU-07, STU-08, STU-55, STU-63

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests (fake toolkit): MP3 accepted with duration and waveform file; PNG bytes → `studio.unreadable`, nothing left; probe failure → `studio.unreadable`, nothing left; 400 MB + 1 → `studio.too_large` without copying; 60 min + 1 ms → `studio.too_large`, nothing left; waveform failure → accepted with `hasWaveform = false`; importing again replaces the old source and segments.
- [x] Gate: `flutter test test/data/studio`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(studio): import and validate the source audio`

---

### T13: `StudioExtractor` ✅ Done

**What**: Run an `ExtractionPlan`: free-space check; temp `<temp>/studio/<runId>/`; per segment extract → `TrackFileInspector` → probe within ±50 ms; cancel; publish through `SongTracksSaver` (kept tracks minus replaced, new tracks with offset 0); mark segments `extracted` / `failed`; delete the run folder in every outcome.
**Where**: `lib/data/studio/studio_extractor.dart`
**Depends on**: None
**Reuses**: `SongTracksSaver`, `TrackChoice`, `TrackFileInspector`, `ExtractionPlan`
**Requirement**: STU-31, STU-32, STU-33, STU-34, STU-35, STU-36, STU-37, STU-38, STU-39, STU-40, STU-61, STU-62

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes listed first. Tests (fake toolkit writing real files, real saver, in-memory DB): 4 segments → 4 tracks named by hash, offset 0, segments `extracted`; Soprano replaced and old file released; one segment off by 51 ms → others published, that one `failed`; toolkit error → same; free space below estimate → `studio.no_space`, nothing started; null free space → runs; cancel mid-run → song unchanged, no file added to `library/`, run folder gone, segments still `draft`; saver failure → no new file left, segments `draft`; progress events in order.
- [x] Gate: `flutter test test/data/studio`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(studio): extract segments and publish them as tracks`

---

### T14: Wire the Studio dependencies ✅ Done

**What**: Providers for `AudioToolkit` (FFmpeg), `FreeSpaceReader`, `StudioDraftRepository`, importer and extractor, overridable in tests like the other ports.
**Where**: `lib/presentation/providers/studio_providers.dart`
**Depends on**: None
**Reuses**: `track_upload_providers.dart` pattern
**Requirement**: STU-03, STU-35

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Test: overridden container resolves the importer and extractor with the fakes; default container resolves every provider without touching the plugin until used.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): wire studio providers`

---

### T15: `SegmentPreviewPlayer` ✅ Done

**What**: One `just_audio` player: `play(source, start, end)` with `setClip`; on completion pause and seek to clip start; `updateClip` during play; `stop`; `dispose`; position stream for the playhead.
**Where**: `lib/presentation/providers/segment_preview_player.dart`
**Depends on**: None
**Reuses**: `FakeJustAudioPlatform`
**Requirement**: STU-23, STU-24, STU-25, STU-26, STU-27

**Tools**: MCP: `context7` · Skill: NONE

**Done when**:
- [x] Tests: clip set to the segment; completion → paused at the start; new limits re-clip; playing another segment stops the first; dispose stops.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): preview a segment with a clipped player`

---

### T16: `StudioNotifier` ✅ Done

**What**: `studioProvider` (autoDispose.family by song id) with the design's state machine (Loading, Empty, Reading, Editing, SourceMissing, Extracting, Result); add/move/type/remove/target segment; save with 300 ms debounce; extraction start/cancel; result choices; discard; `studioDraftExistsProvider`; invalidate `songsProvider` and `songByIdProvider` after publishing.
**Where**: `lib/presentation/providers/studio_notifier.dart`
**Depends on**: T14, T15
**Reuses**: `package_import_notifier.dart` structure
**Requirement**: STU-02, STU-04, STU-09, STU-10, STU-11, STU-12, STU-17, STU-20, STU-22, STU-30, STU-36, STU-43, STU-44, STU-45, STU-46, STU-47, STU-48, STU-50, STU-53

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Tests (fake ports): every transition of the state diagram; picker cancel keeps the state with no toast; invalid typed time keeps the old value and flags the field; drags within 300 ms save once; source file missing → SourceMissing; cancel → Editing with segments intact; "Guardar" keeps the draft, "Apagar" discards it and leaves tracks; providers invalidated after publish; dispose stops the preview.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(studio): add the studio state notifier`

---

### T17: `WaveformView` ✅ Done

**What**: Peaks, time ruler (Geist Mono), playhead, segment regions in the naipe color with letter, hatched overlap, 44 dp start/end handles with slider semantics (±100 ms), ruler-only mode without peaks.
**Where**: `lib/presentation/widgets/waveform_view.dart`
**Depends on**: None
**Reuses**: `voicePartForNaipe`, theme tokens
**Requirement**: STU-07, STU-11, STU-19, STU-63, STU-64

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests: both themes; handle drag reports new ms; semantics increase/decrease by 100 ms; handles ≥ 44 dp; overlap region painted; no peaks → ruler only; repaint isolated from the parent (`RepaintBoundary`).
- [x] Gate: `flutter test test/presentation/widgets`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(studio): add the waveform view component`

---

### T18: `SegmentRow` ✅ Done

**What**: Badge + target name, start/end `mm:ss.s` fields, duration, issue messages (STU-15..19 texts, "Tempo inválido."), "Ouvir"/"Parar", "Remover".
**Where**: `lib/presentation/widgets/segment_row.dart`
**Depends on**: None
**Reuses**: `VoicePartBadge`, `MonoNumbersText`, `naipeDisplayName`
**Requirement**: STU-15, STU-16, STU-17, STU-18, STU-19, STU-21, STU-26

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: each message text exact; target named by color and text; fields in Geist Mono; 360 dp at 130 % with no overflow in both themes; ≥ 44 dp targets.
- [x] Gate: `flutter test test/presentation/widgets`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(studio): add the segment row component`

---

### T19: `SegmentTargetSheet` ✅ Done

**What**: Radio list of standard naipes, the song's custom naipes and "Playback"; returns the chosen `SegmentTarget`.
**Where**: `lib/presentation/screens/studio/segment_target_sheet.dart`
**Depends on**: None
**Reuses**: `ChoiceTile`
**Requirement**: STU-14

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: options listed in order with radio semantics; current target selected; custom naipe returned by id.
- [x] Gate: `flutter test test/presentation/screens/studio`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(studio): add the segment target sheet`

---

### T20: `StudioResultView` ✅ Done

**What**: Created tracks (target + duration), failed segments, "Alinhar entradas" primary, "Apagar arquivo-fonte" / "Guardar para recortar depois" when at least one track was created, "Nenhuma faixa foi criada." + "Tentar de novo" otherwise.
**Where**: `lib/presentation/screens/studio/studio_result_view.dart`
**Depends on**: None
**Reuses**: `PrimaryButton`, `SecondaryButton`, `DestructiveButton`, `EmptyState`
**Requirement**: STU-41, STU-42, STU-43, STU-46

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: lists with exact texts; one primary; source choices only with ≥ 1 track; zero-track state; both themes at 130 %.
- [x] Gate: `flutter test test/presentation/screens/studio`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(studio): add the extraction result view`

---

### T21: `StudioScreen` ✅ Done

**What**: The screen for every state: empty, reading (live region), editing (waveform, list, "Adicionar trecho", "Extrair faixas"), extracting (progress live region, "Cancelar extração"), result, source missing, waveform warning; sheets for overlap, replace, leave, discard; toasts for STU-05/06/38.
**Where**: `lib/presentation/screens/studio/studio_screen.dart`
**Depends on**: None
**Reuses**: T17–T20, `ConfirmSheet`, `CantaeScaffold`, `InlineBanner`, `Toast`
**Requirement**: STU-02, STU-04, STU-05, STU-06, STU-15, STU-16, STU-18, STU-22, STU-28, STU-29, STU-30, STU-31, STU-36, STU-38, STU-49, STU-50, STU-53, STU-63, STU-64

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests (fake notifier state): every state's exact texts; one primary per state; "Extrair faixas" disabled with issues; overlap sheet then replace sheet listing naipes; "Cancelar" in the replace sheet extracts nothing; back with a source opens the leave sheet; live regions; both themes, 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/screens/studio`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(studio): add the studio screen`

---

### T22: Route `/studio/:id` ✅ Done

**What**: Route `studio` takes the song id and renders `StudioScreen`; the Detalhe and the Alinhamento empty state pass `pathParameters: {'id': song.id}`; "Alinhar entradas" goes to `track-align`.
**Where**: `lib/presentation/routing/app_router.dart`
**Depends on**: T21
**Reuses**: named routes (AD-012)
**Requirement**: STU-01, STU-42

**Tools**: MCP: NONE · Skill: `flutter-routing`

**Done when**:
- [x] Router and caller tests updated (approved change): Detalhe opens the Studio of that song; Alinhamento empty state does too; unknown id shows the existing not-found handling.
- [x] Gate: full (`flutter test`).

**Tests**: widget
**Gate**: full
**Commit**: `feat(studio): open the studio for a song`

---

### T23: Draft banner on the Detalhe ✅ Done

**What**: When `studioDraftExistsProvider` is true, show the banner "Você tem um corte em andamento." with "Retomar corte" (opens the Studio) and "Descartar" (ConfirmSheet, then discard, banner gone).
**Where**: `lib/presentation/screens/song_detail/song_detail_screen.dart`
**Depends on**: None
**Reuses**: `InlineBanner`, `ConfirmSheet`
**Requirement**: STU-51, STU-52

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: banner with a draft, none without; "Retomar corte" navigates; "Descartar" asks first, cancel keeps it, confirm removes it on screen (L-048); both themes at 130 %.
- [x] Gate: full (`flutter test`).

**Tests**: widget
**Gate**: full
**Commit**: `feat(studio): show the pending cut banner on the song detail`

---

### T24: Discard the draft when a song is deleted ✅ Done

**What**: After `repository.delete(song.id)` succeeds on the Detalhe, call `StudioDraftRepository.discard(song.id)` so the folder goes too (rows already cascade).
**Where**: `lib/presentation/screens/song_detail/song_detail_screen.dart`
**Depends on**: None
**Reuses**: existing delete flow at `song_detail_screen.dart:64`
**Requirement**: STU-54

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Widget test: a song with a draft folder is deleted from the Detalhe; the folder and rows are gone; a song without a draft deletes as before.
- [x] Gate: full (`flutter test`).

**Tests**: widget
**Gate**: full
**Commit**: `feat(studio): discard the studio draft with its song`

---

### T25: E2E — cut a song into tracks ✅ Done

**What**: Real `CantaeApp`, in-memory DB, temp dirs, fake picker and fake toolkit writing real files. Flow: Detalhe → Studio → import → 4 segments (drag and typed) → duplicate target blocks → fix → replace Soprano → extract → result with one failed segment → "Guardar para recortar depois" → "Alinhar entradas" shows the new tracks. Second run: cancel mid-extraction leaves the song and `library/` unchanged.
**Where**: `test/e2e/studio_flow_test.dart`
**Depends on**: None
**Reuses**: `song_package_flow_test.dart` helpers
**Requirement**: STU-01, STU-10, STU-15, STU-29, STU-31, STU-35, STU-36, STU-37, STU-39, STU-41, STU-42, STU-45

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Prints `[studio-e2e]` lines: track count, hashes, offsets, failed segment, files in `library/` before/after cancel.
- [x] Gate: full (`flutter test`).

**Tests**: e2e
**Gate**: full
**Commit**: `test(studio): cut a song into tracks end to end`

---

### T26: E2E — draft survives and stays private ✅ Done

**What**: Create 3 segments, dispose the container, boot a new one on the same DB and folders: banner on the Detalhe, Studio shows the 3 segments without recomputing the waveform. Export the song as `.cantae`: only published tracks inside. Delete the source file: SourceMissing. "Apagar tudo": `library/studio/` gone.
**Where**: `test/e2e/studio_draft_test.dart`
**Depends on**: T25
**Reuses**: `song_package_flow_test.dart`, `erase_flow_test.dart` helpers
**Requirement**: STU-08, STU-48, STU-51, STU-53, STU-56, STU-57, STU-60

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Prints `[studio-draft-e2e]` lines: segments after restart, waveform probe count, package entries, folder listing after erase, temp folder emptied at boot.
- [x] Gate: full (`flutter test`).

**Tests**: e2e
**Gate**: full
**Commit**: `test(studio): keep the draft across restarts and out of shares`

---

### T27: Docs ✅ Done

**What**: `UI_SPEC.md` §6.18 Studio (states and texts, pointing to the PRD), `COMPONENTS.md` entries for `WaveformView` and `SegmentRow`, `docs/device-test-studio.md` (real picker, real FFmpeg on a phone, iOS build, App Bundle size).
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: None
**Reuses**: existing device scripts
**Requirement**: STU-64

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Gate: build.

**Tests**: none
**Gate**: build
**Commit**: `docs(studio): document the studio screen and components`

---

### T28: Pin the 400 MB and 60 min source limits ✅ Done

**What**: Assert the spec values of `StudioLimits` as literals (400 MB, 60 min) and that a source of exactly 400 MB is accepted (validation Fix 1: mutants M11, M17, M18).
**Where**: `test/data/studio/studio_source_importer_test.dart`
**Depends on**: None
**Reuses**: the sparse-file pattern of the "400 MB + 1" test
**Requirement**: STU-06

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] M11, M17 and M18 each fail `flutter test test/data/studio test/domain/studio`.
- [x] Gate: quick (`flutter test test/data/studio/studio_source_importer_test.dart`).

**Tests**: unit
**Gate**: quick
**Commit**: `test(studio): pin the 400 MB and 60 min source limits`

---

### T29: Cancel the extraction when leaving the Studio ✅ Done

**What**: Notifier test: extraction held on the fake toolkit, container disposed mid-run → the job is cancelled, the run folder is gone, nothing lands in `library/` and the song keeps its tracks (validation Fix 2: mutant M20). The fake toolkit records cancelled jobs.
**Where**: `test/presentation/providers/studio_notifier_test.dart`
**Depends on**: None
**Reuses**: `FakeAudioToolkit.holdId`
**Requirement**: STU-65

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] M20 (no cancel in `StudioNotifier.dispose()`) fails the test.
- [x] Gate: quick (`flutter test test/presentation/providers/studio_notifier_test.dart test/data/studio`).

**Tests**: unit
**Gate**: quick
**Commit**: `test(studio): cancel the extraction when leaving the studio`

---

### T30: Ask before leaving on system back ✅ Done

**What**: `PopScope` on the Studio: the system back runs the same "Voltar" as the screen button (leave sheet with a source, leave at once without one); ignored while reading (STU-04) and extracting (STU-31), where "Cancelar extração" is the way out (validation Fix 3).
**Where**: `lib/presentation/screens/studio/studio_screen.dart`
**Depends on**: None
**Reuses**: the room screens' `PopScope` and `handlePopRoute()` test pattern
**Requirement**: STU-49

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Widget tests: system back → sheet; "Guardar rascunho" flushes and leaves; "Descartar rascunho" discards and leaves; empty Studio leaves without the sheet; reading and extracting stay.
- [x] Gate: build.

**Tests**: widget
**Gate**: build
**Commit**: `feat(studio): ask before leaving on system back`

---

### T31: Keep the 400 MB acceptance test inside its timeout ✅ Done

**What**: The "exactly 400 MB is accepted" test uses a stub `hashFile` so it no longer hashes 400 MB under suite load, and gets a 2 min timeout (validation Fix 4).
**Where**: `test/data/studio/studio_source_importer_test.dart`
**Depends on**: None
**Reuses**: the importer's `hashFile` constructor parameter
**Requirement**: STU-06

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] M11 (`>` → `>=`) still fails the test.
- [x] Gate: quick (`flutter test test/data/studio/studio_source_importer_test.dart`); full suite stability is checked in validation iteration 3.

**Tests**: unit
**Gate**: quick
**Commit**: `test(studio): skip the 400 MB hash in the size boundary test`

---

### T32: Read the preview playhead with a clock tolerance ✅ Done

**What**: The playhead test accepts a value in `[7000, 7100)` because just_audio extrapolates a playing position from the wall clock (validation Fix 5).
**Where**: `test/presentation/providers/segment_preview_player_test.dart`
**Depends on**: None
**Reuses**: —
**Requirement**: STU-23

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] 25 runs alone, 0 failures.
- [x] The mutant `_startMs + d.inMilliseconds` → `d.inMilliseconds` still fails the test.

**Tests**: unit
**Gate**: quick
**Commit**: `test(studio): read the preview playhead with a clock tolerance`
