# Pacote .cantae (cantae-package) Validation

**Date**: 2026-12-12
**Spec**: `.specs/features/cantae-package/spec.md`
**Diff range**: `develop..HEAD` (29 commits, HEAD `28b6a2c`, branch `feature/phase-5-cantae-package`; 64 files, +8690/−79)
**Verifier**: independent sub-agent (author ≠ verifier). Read-only on the real tree. The develop baseline and the sensor ran in scratch worktrees under the session scratchpad (`cp-develop`, `cp-mut`), both removed with `git worktree remove --force`. Real-tree `git status --porcelain` was empty before the sensor; after the sensor it showed only this report and the `spec.md` status column (the two files the Verifier may write). No `lib/` or `test/` file changed. Note: generated `app_database.g.dart` is git-ignored, so it was copied into each scratch worktree; without it a first run failed to compile and was discarded.

**Verdict (current)**: PASS ✅ (iteration 2, see the "Iteration 2" section at the end). Both iteration-1 gaps are closed with evidence; 40/40 ACs covered; 17/17 mutants killed overall; gate green.

**Verdict (iteration 1, historical)**: FAIL ❌. 39/40 ACs fully covered and the gate is green, but one of 12 mutants survived (M11: the Biblioteca/Detalhe refresh after an import is never observed) and PKG-38 lacks evidence for the Detalhe "Preparando pacote…" state in dark / 130 %. Two small test-only fix tasks below.

---

## Task Completion

| Task | Status | Notes |
| --- | --- | --- |
| T1–T26 | ✅ Done | All 26 headings carry "✅ Done" and every Done-when box is `[x]` in `tasks.md`. |

## Test integrity (changes to existing tests)

`git diff --numstat develop..HEAD -- test` shows removed lines in two existing files only, both approved in `tasks.md` (2026-12-07):

- `test/presentation/routing/app_router_test.dart` (−4): the `package-import` → `ComingSoonScreen` check becomes `PackageImportScreen` (T20).
- `test/presentation/screens/song_detail/song_detail_screen_test.dart` (−11): the `"Exportar" navigates to the package-import route` test is replaced by the export behavior group (T21).

Every other touched existing test file only gains lines (`choice_tile_test`, `rehearsal_history_*`, `rehearsal_providers_test`, `solo_player_notifier_test` add a fake method for the new `RehearsalRepository` member). **No unapproved assertion change.**

---

## Spec-Anchored Acceptance Criteria

### P1: Exportar uma música

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PKG-01 | Tap "Exportar" → pack built, share sheet with `<nome>.cantae`; invalid chars → "-" | `test/presentation/screens/song_detail/song_detail_screen_test.dart:589-590` – `_exporter.exported == ['s1']`, `_sharer.shared == ['/tmp/cantae-share/Ave Maria.cantae']`; `test/e2e/song_package_flow_test.dart:88,90` – one share, `basename == 'Ave Verum.cantae'`; `test/data/package/song_package_exporter_test.dart:157` – `'Ave/Verum: 2'` → `'Ave-Verum- 2.cantae'`; `test/domain/package/song_package_test.dart:188-212` (each invalid char, control chars, all-invalid → `musica.cantae`) | ✅ |
| PKG-02 | "Preparando pacote…" while building; second tap ignored | `song_detail_screen_test.dart:606-622` – `find.text('Exportar')` nothing, `'Preparando pacote…'` found, disabled, a second tap leaves `exported == ['s1']`; `test/presentation/providers/song_export_notifier_test.dart:89-110` – exporter called once | ✅ |
| PKG-03 | No tracks → no pack, toast "Adicione uma faixa antes de exportar." | `song_detail_screen_test.dart:641-644` – exact toast text, `_sharer.shared` empty; `song_package_exporter_test.dart:145-151` – `package.no-tracks`, share dir never created | ✅ |
| PKG-04 | Build fails → toast "Não deu para criar o pacote. Tente de novo.", no share | `song_detail_screen_test.dart:657-660` – exact text, sharer empty; `song_package_exporter_test.dart:135-142` – deleted track file → `package.build-failed`, no file left; `test/infrastructure/files/zip_song_package_archive_test.dart:171-181` | ✅ |
| PKG-05 | Only `manifest.json` + `tracks/<sha256>.<ext>` per track, with the manifest fields | `song_package_exporter_test.dart:97-102` – entry set `{manifest.json, tracks/<sha>.mp3 ×4}`, length 5, each entry hash; `test/e2e/song_package_flow_test.dart:101-108`; `test/domain/package/package_manifest_factory_test.dart:93-128` – every manifest field (id, name, author, version, tempo, lyrics, naipe/custom name, delay, playback, sha256, size, extension) | ✅ |
| PKG-06 | No profile, photo, device id, history, origin, last rehearsal, keys, tokens | `song_package_exporter_test.dart:114-119` – manifest text lacks `origin`, `received`, `lastRehearsed`, the date, file paths; `song_package_flow_test.dart:111-119` – lacks `marina-phone` (device id), `origin`, `lastRehearsedAt`, library path; `package_manifest_factory_test.dart:175-209` | ✅ (structural: the manifest schema has no field for profile/photo/keys) |
| PKG-07 | Read tracks + build ZIP off the UI thread | `zip_song_package_archive_test.dart:312-332` – `write`/`open` inside `IOOverrides.runWithIOOverrides`; `counter.lookups` empty (`:332`) | ✅ |
| PKG-08 | Share sheet dismissed → back on Detalhe, no toast | `song_detail_screen_test.dart:672-675` – one share, `find.byIcon(Icons.check)` nothing (the `Toast` widget always renders `Icons.check`, `lib/presentation/widgets/toast.dart:53`), "Exportar" back | ✅ |

### P1: Importar um pacote

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PKG-09 | "Importar" / "Abrir pacote .cantae" → system chooser | `test/presentation/screens/library/library_screen_test.dart:342` (route `package-import`); `test/presentation/screens/package_import/package_import_screen_test.dart:170-176` – `picker.picks == 1` on arrival; `song_package_flow_test.dart:127-129` (taps "Abrir pacote .cantae") and `:172-174` (taps "Importar") | ✅ |
| PKG-10 | Chooser cancelled → Biblioteca, no change, no toast | `package_import_screen_test.dart:185-186` – `route:library`, `Icons.check` nothing; `test/presentation/providers/package_import_notifier_test.dart:145-146` – finished(cancelled), nothing opened | ✅ |
| PKG-11 | "Verificando pacote…" while verifying | `package_import_screen_test.dart:209-216` – exact text, progress indicator, live region | ✅ |
| PKG-12 | Every corrupt/tampered/over-limit case → "Este pacote está corrompido ou foi alterado.", library unchanged | Screen: `package_import_screen_test.dart:235-237` (exact text). Cases: not a ZIP `zip_song_package_archive_test.dart:186`; no manifest `:192`; manifest > 1 MiB `:199`; extra file `:214`; `../evil` traversal, nothing written outside staging `:224-233`; missing listed track `:235`; flipped byte (hash) `:247`; size lie (edge case) `:255-275`; WAV labelled mp3 (content format) `:277`; 33 tracks `:285` – each `openCode(pack) == 'package.corrupt'` + `expectNoStaging()`. Malformed JSON: `test/data/package/package_manifest_json_test.dart:170-238` (not UTF-8, not JSON, array root, missing/string version, unknown naipe, string size, lyrics not a list, empty lyric). Duplicate entry / exact set: `song_package_test.dart:96-127`; 32 vs 33, 0 tracks `:164-186`. Library unchanged E2E: `song_package_flow_test.dart:175-184` (tampered pack: one song, same files, no staging). 100 MB per track: inherited `RoomSongManifest.validate`, covered by `test/domain/rehearsal_room/room_song_manifest_test.dart` (`_maxBytes`) | ✅ |
| PKG-13 | Format version > 1 → "Este pacote é de uma versão mais nova do Cantaê.", no change | `package_import_screen_test.dart:253-254` – exact text, corrupt text absent; `zip_song_package_archive_test.dart:300-310` – `'package.newer-version'`; `song_package_test.dart:149-158`; `package_manifest_json_test.dart:197` (v2 with unknown body is newer-version) | ✅ |
| PKG-14 | New song → saved as created here, Detalhe opened, toast "Música importada." | `song_package_flow_test.dart:126-151` – toast awaited, "Criada por você", `origin == SongOrigin.created`, 4 tracks, lyrics with onsets; `package_import_screen_test.dart:277-279` – route `song-detail:song-ave`, exact toast; `test/data/package/song_package_importer_test.dart:276-296` | ✅ |
| PKG-15 | Imported song editable like a local one | `song_package_flow_test.dart:160-166` – "Alinhar entradas" shown, `track-upload` opens `SongEditorScreen` with "Salvar música"; origin `created` (`:139`) | ✅ |
| PKG-16 | Not in library before every hash is checked | `song_package_importer_test.dart:193-211` – after `open` (all tracks verified in staging), `songs.getAll()` empty; the song row is written only in `commit`. Code: `lib/data/package/song_package_importer.dart:71-105` never writes the library | ✅ |
| PKG-17 | Failure mid-verification → temp files deleted | `zip_song_package_archive_test.dart` `expectNoStaging()` after every refuse case (`:125` helper); `song_package_importer_test.dart:238-246` – corrupt pack: staging gone | ✅ |
| PKG-18 | Unzip + hashes off the UI thread | `zip_song_package_archive_test.dart:312-332` (same test as PKG-07, covers `open`) | ✅ |
| PKG-19 | Same-hash track reuses the library file | `song_package_importer_test.dart:298-310` – `filePath == kept`, 4 files, mtime unchanged; `song_package_flow_test.dart:146-151` | ✅ |
| PKG-39 | Chooser fails → toast "Não deu para abrir o seletor de arquivos.", back to Biblioteca | `package_import_screen_test.dart:195-197` – `route:library` + exact text; `package_import_notifier_test.dart:154`; `test/infrastructure/files/file_picker_song_package_picker_test.dart:40-52` | ✅ |
| PKG-40 | Save fails → created files deleted, library unchanged, toast "Não deu para importar a música. Tente de novo." | `song_package_importer_test.dart:403-415` – `package.save-failed`, only the reused file left, no song, no staging; `package_import_screen_test.dart:305-306` – exact toast | ✅ |

### P1: Conflito com uma música que já existe

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PKG-20 | Same id, different content → sheet: file name in Geist Mono, "✓ Pacote íntegro", "Você já tem esta música", "Sua versão"/"Do pacote" (version, tracks, lyric lines) | `test/presentation/screens/package_import/package_conflict_sheet_test.dart:113-127` – mono font family, each exact text, comparison lines; `package_import_screen_test.dart:322-324`; `song_package_importer_test.dart:226-236` (classified conflict); `test/domain/package/package_conflict_rule_test.dart:199-214` (each differing field → conflict) | ✅ |
| PKG-21 | Three ChoiceTiles, "Substituir a minha" red, none selected | `package_conflict_sheet_test.dart:136-141` (three labels), `:204-206` (only replace is red), `:225-241` (radios, none checked) | ✅ |
| PKG-22 | Confirm disabled until a choice | `package_conflict_sheet_test.dart:144-154` – label "Escolha uma opção", `onPressed == null`, tap → 0 confirms; `package_import_notifier_test.dart:209-210`; `package_import_screen_test.dart:392-393` | ✅ |
| PKG-23 | Confirm reads "Importar como cópia" / "Ignorar pacote" / "Substituir minha música" (destructive) | `package_conflict_sheet_test.dart:171-173`, `:185-187`, `:195-199` – `DestructiveButtonVariant.solid` only for replace | ✅ |
| PKG-24 | Replace shows the exact warning | `package_conflict_sheet_test.dart:207-210` (shown for replace) and `:147-150`, `:174-177` (absent otherwise) | ✅ |
| PKG-25 | Keep both → new id, "<nome> (cópia)", Detalhe + "Música importada." | `song_package_importer_test.dart:313-338` – new id, two songs, copy name, track ids disjoint, origin created; `package_import_screen_test.dart:339-341`; `test/e2e/song_package_conflict_test.dart:159-168` | ✅ |
| PKG-26 | Ignore → library unchanged, temp deleted, toast "Pacote ignorado." | `song_package_importer_test.dart:390-401` – 4 tracks, no library files, staging gone; `package_import_screen_test.dart:356-358`; `song_package_conflict_test.dart:131-137` | ✅ |
| PKG-27 | Replace → metadata, tracks, lyrics from pack, history kept, Detalhe + "Música substituída." | `song_package_importer_test.dart:340-388` – same id, `version == 'SATB'`, 5 new track ids, `lastRehearsedAt` kept, 1 log kept, old unused file deleted; `package_import_screen_test.dart:378-380`; `song_package_conflict_test.dart:179-184` | ✅ |
| PKG-28 | Cancel / close → library unchanged, temp deleted | `song_package_importer_test.dart:249-261`; `package_import_screen_test.dart:405-408` ("Cancelar") and `:423-424` (scrim); `package_import_notifier_test.dart:237-239`; `song_package_conflict_test.dart:143-150` | ✅ |
| PKG-29 | Identical → no sheet, nothing changes, toast "Você já tem esta música." | `package_import_screen_test.dart:291-294`; `song_package_importer_test.dart:214-224` (identical, staging gone); `package_conflict_rule_test.dart:143-160` (order and custom-naipe case do not matter); `song_package_conflict_test.dart:119-124` | ✅ |

### P2: Exportar meus dados

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PKG-30 | Secondary action "Exportar meus dados" on Seus dados | `test/presentation/screens/privacy/your_data_screen_test.dart:390-392` – `positive == false`, enabled, no `PrimaryButton`; `test/e2e/personal_data_export_test.dart:132-140` | ✅ |
| PKG-31 | Share sheet with `cantae-meus-dados-AAAA-MM-DD.json` (today) | `personal_data_export_test.dart:157-162` – basename built from `now`; `test/data/package/personal_data_exporter_test.dart:113`; `your_data_screen_test.dart:403` | ✅ |
| PKG-32 | Name, default naipe, "Meu nome nas salas", theme; per rehearsal song, start, duration, mode, role, participants, loops | `personal_data_export_test.dart:168-193` – exact maps for profile and both rehearsals; `personal_data_exporter_test.dart:122-150` | ✅ |
| PKG-33 | No device id, photo, file path, audio, keys, tokens | `personal_data_exporter_test.dart:159-162` – bytes lack device id, photo, song id, log id; `personal_data_export_test.dart:200-209` | ✅ |
| PKG-34 | Failure → toast "Não deu para exportar seus dados. Tente de novo." | `your_data_screen_test.dart:449-451` – exact text, nothing shared; `test/presentation/providers/personal_data_export_notifier_test.dart:94-114` | ✅ |
| PKG-35 | "Exportando…" on the action, repeated taps ignored | `your_data_screen_test.dart:421-431` – label, live region, second tap → `calls == 1`; `personal_data_export_notifier_test.dart:79-92` | ✅ |

### Edge cases

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| PKG-01 (name chars) | "/", "\\", ":" etc. → "-" | `song_package_test.dart:194-212`; `song_package_exporter_test.dart:157` | ✅ |
| PKG-12 (size lie) | Stop reading at the declared size and refuse | `zip_song_package_archive_test.dart:255-275` – 4000 B stored, 3000 B declared → `package.corrupt`, no staging | ✅ |
| PKG-36 | Custom naipe with a device naipe's name → reuse it, none created | `test/data/library/device_naipes_test.dart:17`; `song_package_importer_test.dart:417-455` – `customNaipe.id == 'dev-bari'`, naipe table still `['dev-bari']` | ✅ |
| PKG-37 | Exporting again deletes the previous temp file | `song_package_exporter_test.dart:124-132`; `personal_data_exporter_test.dart:165-172` | ✅ |
| PKG-38 | Sheet, export/import states and Seus dados action: both themes, 130 % at 360 dp, ≥ 44 dp, radios, live regions | Sheet: `package_conflict_sheet_test.dart:253-286` (light + dark, 360 dp at 1.3, tiles/buttons ≥ 44 dp), `:225-249` (radio semantics). Import screen: `package_import_screen_test.dart:429-450` (light + dark, 360 dp at 1.3), `:209-216` (live region). Seus dados: `your_data_screen_test.dart:350-380` (light + dark, 360 dp at 1.3), `:428` (live region). Detalhe export: live region `song_detail_screen_test.dart:608-613`; **no test renders the "Preparando pacote…" state in the dark theme or at 130 % at 360 dp** (the only dark test, `:835-845`, shows the idle Detalhe) | ⚠️ Partial |

**Status**: 39/40 ACs fully covered; PKG-38 partial for the Detalhe export state (see Gap 1). No spec-precision gap: every text the ACs name is quoted exactly in the spec and asserted exactly.

---

## Discrimination Sensor

Scratch worktree from HEAD; each mutant applied, the listed test files run with `flutter test --no-pub`, the file restored with `git checkout`. A no-op baseline run (M0) over the union of the files passed 141/141 first, so every kill below is a named test failure, not a compile error.

| # | File:line | Mutation | Tests run | Killed? |
| --- | --- | --- | --- | --- |
| M1 | `lib/infrastructure/files/zip_song_package_archive.dart:157` | Remove the sha256 check in `_extract` | zip archive, importer, both package E2Es | ✅ Killed (`open refuses a flipped byte`, importer, E2E) |
| M2 | `zip_song_package_archive.dart:49` | Remove staging deletion on a refused pack (PKG-17) | same | ✅ Killed (`expectNoStaging` in 10+ zip tests, importer, E2E) |
| M3 | `zip_song_package_archive.dart:161` | Content-format check → `return true` | zip archive, importer | ✅ Killed (`a WAV labelled mp3`) |
| M4 | `lib/domain/package/song_package.dart:28` | Drop the duplicate-name guard in `checkEntries` | `song_package_test`, zip archive | ✅ Killed (`a duplicate entry name`, `two tracks sharing a hash…`) |
| M5 | `lib/data/package/song_package_importer.dart:121` | "Ignorar" no longer short-circuits `commit` | importer, both package E2Es | ✅ Killed (importer `ignore`, conflict E2E) |
| M6 | `song_package_importer.dart:204` | Replace drops `lastRehearsedAt` (PKG-27) | same | ✅ Killed (importer `replace`, conflict E2E) |
| M7 | `song_package_importer.dart:98` | Identical pack keeps its staging | same | ✅ Killed (importer `identical, staging gone`, conflict E2E) |
| M8 | `lib/domain/package/package_conflict_rule.dart:24` | Lyrics ignored in `classify` (PKG-29) | conflict rule, importer, E2Es | ✅ Killed (`a different lyric text is conflict`) |
| M9 | `lib/data/package/package_manifest_json.dart:106` | Empty lyric text no longer refused | manifest JSON, zip archive | ✅ Killed (`an empty lyric text is corrupt, not a crash`) |
| M10 | `lib/presentation/providers/package_import_notifier.dart:179` | `confirm()` without a choice commits (PKG-22) | import notifier, import screen, E2Es | ✅ Killed (`confirm before a choice does nothing`) |
| M11 | `package_import_notifier.dart:200` | Remove `_onSaved(id)` (no `songsProvider` / `songByIdProvider` invalidation after a save) | import notifier, import screen, both package E2Es, `test/presentation/screens/library` | ❌ **Survived** → Fix 1 |
| M12 | `lib/data/package/song_package_exporter.dart:18` | `freshShareDir` keeps the previous file (PKG-37) | exporter, personal-data exporter, Meus dados E2E | ✅ Killed (`a second export deletes the first file`) |

**Sensor depth**: P0 (data integrity), 12 manual behavior-level mutants across the ZIP reader, manifest parser, conflict rule, importer commit/open, import notifier and exporter (no Dart mutation tool in the project).
**Sensor outcome (iteration 1)**: 11/12 killed, not discriminating for M11. M11 matters: `songsProvider` and `songByIdProvider` are plain (not `autoDispose`) `FutureProvider`s (`lib/presentation/providers/library_providers.dart:14`, `song_detail_providers.dart:13`), so without the invalidation the Biblioteca keeps the pre-import list and "Substituir a minha" opens a cached Detalhe of the old version. The E2Es read library state from the database (`ana.songs(tester)`), never from the Biblioteca list after an import.

---

## Interactive UAT Results

Not performed, device run pending. `docs/device-test-cantae-package.md` (T26) holds the numbered device script; it has not been run on a phone (share sheet, file chooser, and two real devices are only exercised with fakes in tests).

---

## Code Quality

| Principle | Status |
| --- | --- |
| Minimum code | ✅ No speculative abstractions; ports exist only where a plugin or `dart:io` sits behind them (AD-022). |
| Surgical changes | ✅ Shared edits are narrow: `withDeviceNaipes` extracted from `received_song_store.dart` and reused (T8); `ChoiceTile` gains a `destructive` flag (doc updated in `COMPONENTS.md`); `RehearsalRepository.getAll` added for the data export. |
| No scope creep | ✅ Nothing from the spec's Out of Scope table (no multi-song pack, no file association, no re-import of Meus dados). |
| Matches patterns | ✅ `Result`/`Failure` codes, Riverpod providers overridden in tests, temp/share folder pattern, `Isolate.run` like profile-privacy T33. |
| Domain purity | ✅ `python scripts/check_layers.py --root .` OK; `lib/domain/package/*` imports only domain. |
| No literal visual values | ✅ Grep over the new/changed screens and sheet finds only `CantaeSpacing`/`CantaeTypography`/`VoicePartColors` tokens; no `Color(0x…)`, `Colors.*`, `fontSize:`, or numeric `EdgeInsets`/`SizedBox`/radius. |
| Strings | ⚠️ pt-BR, verb + object, no jargon; hard-coded in widgets like the rest of the app. The project has no localization file yet (STATE.md known debt "no l10n"), so this is pre-existing debt, not a regression of this feature. |
| Accessibility | ✅ Radio semantics on the tiles, live regions on all three progress states, ≥ 44 dp targets asserted. |
| Cyclomatic complexity ≤ 15 | ✅ No tool enforces it (`analysis_options.yaml` has no metric); a token-count over-approximation of every new/changed function in `lib/` peaks at 13 (`SongPackageImporter.commit`, `song_package_importer.dart:113`). |
| Spec-anchored outcome check | ✅ Every asserted text equals the spec string; library state asserted by row/file counts and ids. |
| Per-layer Coverage Expectation | ✅ Domain rules 1:1 with boundaries (version 0/1/2, 32/33 tracks, each invalid char, traversal names); infra ZIP covers every PKG-12 case + size lie + off-isolate; E2E covers export→import, tampered pack, each conflict choice, Meus dados, with `[package-e2e]`/`[conflict-e2e]`/`[mydata-e2e]` artifact lines. Exception: PKG-38 Detalhe export state (Gap 1). |
| Every test maps to a spec requirement | ✅ Test names carry PKG ids or Done-when items; failure-mode headers precede the isolated tests (`CLAUDE.md` rule 3). |
| Documented guidelines followed | ✅ `CLAUDE.md` (Result, no throw in domain, off-UI-thread work, failure-first headers, E2E artifacts), `AGENTS.md` §3/§7 (tokens, both themes, states, a11y), memory rule "regression test per bug". |

**Note (SPEC_DEVIATION)**: `lib/data/package/package_manifest_json.dart:58-60` – `decode` returns `newer-version` instead of `(2, manifest)` as `design.md` sketched. The spec outcome (PKG-13) is unchanged and asserted (`package_manifest_json_test.dart:197`); the deviation is from the design note, not from an AC.

---

## Edge Cases

- [x] Invalid file-name characters → "-" (PKG-01).
- [x] Declared size smaller than the stored data → reading stops at the cap and the pack is refused (PKG-12).
- [x] Custom naipe with a device naipe's name → device naipe reused (PKG-36).
- [x] Second export deletes the previous temp file (PKG-37).
- [ ] Both themes / 130 % for every state (PKG-38): conflict sheet, import screen and Seus dados yes; Detalhe "Preparando pacote…" state not exercised (Gap 1).

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py`
- **Result**: `flutter analyze` – No issues found; `dart format` – 459 files, 0 changed; `flutter test` – **2401 passed, 0 failed, 0 skipped** (exit 0, `--reporter json`, ~218 s); `check_layers.py` – OK.
- **Test count before feature** (`develop`): 2213 (scratch worktree of `develop` `f76507b`, `flutter test --reporter json`, all passed)
- **Test count after feature**: 2401
- **Delta**: +188 tests (no test removed except the two approved replacements)
- **Skipped tests**: none
- **Failures**: none

---

## Fix Plans

### Fix 1 (T27): prove the Biblioteca and Detalhe refresh after an import (surviving mutant M11)

- **Root cause**: no test observes the UI after a successful import, so dropping `_onSaved` (`package_import_notifier.dart:200`) goes unnoticed.
- **Fix task**: test only. In `test/e2e/song_package_conflict_test.dart`, after "Substituir a minha", assert the Detalhe shows the pack's version (5 tracks / "Versão" text of the pack) and, after going back to the Biblioteca, that "Ave Verum (cópia)" is listed (keep both) with the list read from the screen, not the DB. Alternatively, in `package_import_notifier_test.dart`, assert `onSaved` is called with the saved id for new / keep both / replace and not for ignore.
- **Verify**: re-inject M11; the new assertion must fail.
- **Done when**: M11 killed; gate green.
- **Priority**: Major (stale library after import would ship unnoticed).

### Fix 2 (T28): PKG-38 for the Detalhe export state

- **Root cause**: `song_detail_screen_test.dart` renders "Preparando pacote…" only in the light theme at default scale; the dark test (`:835`) shows the idle screen.
- **Fix task**: test only. Add a widget test that holds the exporter on a `Completer`, pumps the Detalhe at 360 dp with 130 % text in light and dark, and asserts no overflow (`tester.takeException()` null), "Preparando pacote…" visible and its NavPill ≥ 44 dp.
- **Verify**: the test fails if the label overflows (e.g. remove the pill's flexible wrapping in a scratch copy).
- **Done when**: PKG-38 evidence covers every state it names; gate green.
- **Priority**: Minor.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| --- | --- | --- |
| PKG-01 … PKG-37, PKG-39, PKG-40 | Pending | ✅ Verified |
| PKG-38 | Pending | ⚠️ Partial (Detalhe export state: dark / 130 % not covered) |

---

## Summary

**Overall**: ❌ Not Ready (iteration 1 of 3) – two test-only fixes.

**Spec-anchored check**: 39/40 ACs matched the spec outcome; PKG-38 partial; 0 spec-precision gaps.
**Sensor**: 11/12 mutations killed (M11 survived).
**Gate**: 2401 passed, 0 failed, 0 skipped; analyze clean; format clean; layers OK.

**What works**: export builds an exact `manifest.json` + `tracks/<sha256>.<ext>` ZIP off the UI isolate and leaves nothing personal; import refuses every corrupt, tampered, traversal, size-lie, wrong-format, over-limit and newer-version pack without touching the library and cleans its staging; new, identical and conflict arrivals behave as specified, with each choice proven end to end; "Exportar meus dados" writes exactly the listed fields and nothing identifying.

**Issues found**: 1. M11 survived – Fix 1 (T27). 2. PKG-38 Detalhe export state in dark / 130 % – Fix 2 (T28).

**Next steps**: run T27 and T28, then re-verify (re-inject M11). Device script `docs/device-test-cantae-package.md` still to be run on a phone.

---

## Iteration 2

**Date**: 2026-12-12
**Diff range**: `eea3490..HEAD` (HEAD `998cf8b`): `d82518d` (T27) and `998cf8b` (T28). `git diff --stat eea3490..HEAD` touches only `.specs/features/cantae-package/tasks.md`, `test/e2e/song_package_conflict_test.dart` (+33/−12) and `test/presentation/screens/song_detail/song_detail_screen_test.dart` (+40/−2). **No production code changed.**
**Verifier**: independent sub-agent (did not write T27/T28). Real-tree `git status --porcelain` was empty before the sensor and empty after the worktree was removed (before writing this report).

### Previously open gaps

| Gap | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| 1. M11 survived (refresh after import, PKG-14/25/27) | Keep both → the copy is in the library and the Detalhe opens; replace → the Detalhe shows the pack's version | `test/e2e/song_package_conflict_test.dart:180-183` – after keep both, `router.goNamed('library')`, settle on "Importar", then `find.text('Ave Verum (cópia)')` **findsOneWidget** and `find.text('Ave Verum')` findsOneWidget, read from the Biblioteca on screen (not the DB). `:187-188` – Ana's own Detalhe is opened first so `songByIdProvider(mine.id)` is cached as "Incompleta" (3 tracks). `:202-203` – after "Substituir a minha", `find.text('Ave Verum')` findsOneWidget and `find.textContaining('Incompleta')` **findsNothing** (the 5-track pack version is shown) | ✅ Closed (M11, M11a, M11b, M14 killed below) |
| 2. PKG-38 Detalhe "Preparando pacote…" in dark / 130 % / 360 dp | Both themes, 130 % at 360 dp, ≥ 44 dp, live region | `test/presentation/screens/song_detail/song_detail_screen_test.dart:587-619` – loop over `AppTheme.light` / `AppTheme.dark`, `physicalSize 360×720` at DPR 1, `textScaleFactorTestValue = 1.3`, exporter held on a `Completer`; `:606` `tester.takeException()` isNull, `:607` "Preparando pacote…" findsOneWidget, `:612-613` NavPill height and width ≥ 44. Live region of the same state: `:635-650` (existing PKG-02/PKG-38 test) | ✅ Closed (layout mutant M13 killed in both themes) |

**False-positive review.**
- Route transition: the Biblioteca check settles on "Importar" (only on the Biblioteca) and `settlePackageE2e` then pumps 400 ms (`test/fixtures/package_phones.dart:214-226`, final `tester.pump(400 ms)` at `:225`), past the page transition, so the leaving Detalhe of the copy is gone; the test comments this (`:177-179`). Empirically: with M11/M11a the same finder finds **0** "Ave Verum (cópia)" widgets, so the leaving page does not mask the assertion.
- 44 dp check: it could pass only because `NavPill` has a 44 dp minimum regardless of state; that is the spec requirement itself, so it is a valid (if not state-specific) check. The discriminating part of T28 is the overflow assertion (`:606`), proven by M13.
- Weakened assertions (Ana now has 3 tracks, not 4): every changed count is the same assertion with the new fixture value (`hasLength(4)` → `hasLength(3)` at `:127`, `:139-140`, `:152-153`, `:166`); no assertion was removed or loosened. PKG-29 still asserts "identical → nothing changes" with the pack exported from the same 3-track song (`exportAs(3, 'igual.cantae')`), PKG-20 still gets a conflict (pack has 5 tracks), PKG-25 now checks 5 files = 3 reused + 2 new (stronger than before: two new files instead of one). The change was needed so the Detalhe shows a visible "Incompleta" state before replace (no Baixo), which is what makes M11b observable.

### Discrimination sensor (iteration 2)

Scratch worktree `git worktree add <scratchpad>/cp-mut2 HEAD`, git-ignored `app_database.g.dart` copied in, `flutter pub get --offline`. No-op baseline (conflict E2E, Detalhe screen, import notifier, import screen): **76/76 passed**. Each mutant applied with `sed`, `git diff --stat` confirmed a one-line change, tests run, `git checkout -- lib` restored it. Tests for M11–M14: `song_package_conflict_test`, `song_package_flow_test`, `package_import_notifier_test`, `test/presentation/screens/package_import`, `test/presentation/screens/library`. M13: `song_detail_screen_test.dart --plain-name PKG-38`.

| # | File:line | Mutation | Killed? (failing assertion) |
| --- | --- | --- | --- |
| M11 | `lib/presentation/providers/package_import_notifier.dart:200` | Delete `if (choice != PackageChoice.ignore) _onSaved(id);` | ✅ Killed – conflict E2E `:182`: Found 0 widgets with text "Ave Verum (cópia)" |
| M11a | `package_import_notifier.dart:95` | Delete only `ref.invalidate(songsProvider);` | ✅ Killed – conflict E2E `:182`: Found 0 "Ave Verum (cópia)" |
| M11b | `package_import_notifier.dart:96` | Delete only `ref.invalidate(songByIdProvider(songId));` | ✅ Killed – conflict E2E `:203`: Found 1 widget containing "Incompleta" |
| M13 | `lib/presentation/widgets/cantae_scaffold.dart:49` | `Flexible(child: topRight!)` → `topRight!` | ✅ Killed – both PKG-38 tests `:606`: "A RenderFlex overflowed by 40 pixels on the right" (light and dark) |
| M14 (own) | `package_import_notifier.dart:200` | Refresh only on new / keep both: `if (choice == null \|\| choice == PackageChoice.keepBoth) _onSaved(id);` (the replace path forgets to refresh) | ✅ Killed – conflict E2E `:203`: Found 1 "Incompleta" |

**Sensor depth**: targeted at the two fixed gaps plus the likeliest real regression (replace path not refreshed). **Sensor outcome (iteration 2)**: 5/5 killed. Combined with iteration 1 (M1–M10, M12 still valid: no production code changed): 16 of 17 distinct mutants killed in their run, and the iteration-1 survivor M11 is now killed.

Isolation: `git worktree remove --force` done, `git worktree list` shows only the main tree, real-tree `git status --porcelain` empty (matches the baseline).

### Gate (iteration 2, real tree, HEAD `998cf8b`)

- `flutter test --reporter json` (whole suite): exit 0, **2411 passed, 0 failed, 0 skipped** (~189 s).
- `flutter analyze`: No issues found.
- `dart format --output=none --set-exit-if-changed lib test integration_test`: 459 files, 0 changed.
- `python scripts/check_layers.py --root .`: OK.
- Count vs iteration 1 (2401): the diff adds exactly 2 tests (the light/dark PKG-38 loop) and removes none (T27 only edits an existing test). The other +8 is not explained by `eea3490..HEAD`; it is a counting difference between runs/methods (iteration 1's exact counting filter is not recorded), not a test addition in this range. No test count decreased.

### Code quality (fix range)

Test-only, surgical: T27 adds a failure-mode line to the E2E header (`CLAUDE.md` rule 3) and `[conflict-e2e]` artifact lines for the new checks; T28 reuses the existing `open` helper with an optional `theme`. No unclaimed tests; both map to PKG-14/25/27 and PKG-38.

### Requirement traceability (iteration 2)

| Requirement | Previous Status | New Status |
| --- | --- | --- |
| PKG-38 | ⚠️ Partial | ✅ Verified |
| PKG-14, PKG-25, PKG-27 | ✅ Verified | ✅ Verified (now also observed on screen) |

### Iteration 2 summary

**Result**: PASS ✅ – both iteration-1 gaps closed, no new gap.
**Spec-anchored check**: 40/40 ACs matched the spec outcome; 0 spec-precision gaps.
**Sensor**: 5/5 killed this iteration (M11, M11a, M11b, M13, M14).
**Gate**: 2411 passed, 0 failed, 0 skipped; analyze clean; format clean; layers OK.
**Still open (not a gap of this validation)**: device script `docs/device-test-cantae-package.md` not yet run on a phone (interactive UAT).
