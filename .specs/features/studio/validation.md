# Studio — corte de áudio Validation

**Date**: 2026-12-13
**Spec**: `.specs/features/studio/spec.md`
**Diff range**: `9afb077..HEAD` (29 commits, HEAD `99a3698`, branch `feature/phase-5-studio`)
**Verifier**: independent sub-agent (author ≠ verifier)
**Iteration**: 1

**Verdict**: FAIL ❌ — every AC has test evidence and the build gate is green, but the discrimination sensor left 3 behavior-level mutants alive on STU-06 (the spec's 400 MB / 60 min limits are never asserted as values, and the exact 400 MB boundary is untested), plus one unspecified disposal behavior. See Fix Plans.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T27 | ✅ Done | All 27 marked done in `tasks.md`; every "Done when" box checked. T10 device gate was run by the authors on `emulator-5554`; not re-run by the Verifier (optional). |

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/` unless they start with `integration_test/`.

### P1: Importar o áudio-fonte

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-01 | "Cortar áudio no Studio" on the Detalhe of a created song opens that song's Studio | `e2e/studio_flow_test.dart:113-119` – tap "Cortar áudio no Studio" → `expect(find.byType(StudioScreen), findsOneWidget)`; `presentation/routing/app_router_test.dart:459` – `/studio/:id` renders `StudioScreen` with the id; `presentation/screens/song_detail/song_detail_screen_test.dart:603` – received song hides "Preparar" | ✅ PASS |
| STU-02 | Empty state "Importe o áudio com os naipes em sequência." + "Importar áudio" | `presentation/screens/studio/studio_screen_test.dart:189` – `find.text('Importe o áudio com os naipes em sequência.')` findsOneWidget; tap "Importar áudio" → `calls == ['import']`; `presentation/providers/studio_notifier_test.dart:224` – no draft → `StudioEmpty` | ✅ PASS |
| STU-03 | Copy to private Studio folder, validate content/size/duration/decode, show name + `mm:ss.s` | `data/studio/studio_source_importer_test.dart:122` – MP3 copied with duration, hash, waveform; `studio_notifier_test.dart:232` – `fileName == 'ensaio.mp3'`, `durationMs == 1200000`; `studio_screen_test.dart:254` – `find.text('ensaio-geral.mp3')`, `'Duração 20:00.0'` | ✅ PASS |
| STU-04 | "Lendo o áudio…" as live region, no other action | `studio_screen_test.dart:209` – `_live('Lendo o áudio…')` findsOneWidget; NavPill/Primary/Secondary findsNothing; `studio_notifier_test.dart:232` – Reading → Editing sequence | ✅ PASS |
| STU-05 | "Não deu para ler este áudio. Use MP3, M4A ou WAV.", nothing kept | `studio_source_importer_test.dart:155,164` – `studio.unreadable`, `studioFiles()` empty, `draft()` null; `studio_screen_test.dart:221` – exact toast text; `integration_test/studio_toolkit_test.dart:103` – real PNG → `studio.unreadable` | ✅ PASS |
| STU-06 | > 400 MB or > 60 min → "Este áudio é grande demais para o Studio.", nothing kept | `studio_source_importer_test.dart:174` (`maxSourceBytes + 1`), `:189` (`maxSourceMs + 1`), `:198` (exactly 60 min accepted); `studio_screen_test.dart:231` exact toast | ❌ GAP — sensor M11/M17/M18 survived: the limits are only expressed through `StudioLimits` itself (400 MB / 60 min never asserted as values), and exactly 400 MB is never tested |
| STU-07 | Waveform computed off the UI thread, shown with ruler and playhead | `studio_source_importer_test.dart:122` – waveform file written; `presentation/widgets/waveform_view_test.dart:168` – peaks drawn over the ruler; `integration_test/studio_toolkit_test.dart:59` – `peaks.length == 12000` on the real toolkit | ✅ PASS |
| STU-08 | Waveform stored with the source; reopening does not recompute | `studio_notifier_test.dart:294` – `toolkit.peaks = null` before reopen, `peaks == [0,128,255]`; `e2e/studio_draft_test.dart:190-193` – `waveformed` / `probed` counts unchanged after restart | ✅ PASS |
| STU-09 | Picker cancel → previous state, no toast | `studio_notifier_test.dart:281` – `identical(state(), before)`, states `[Loading, Empty]` only | ✅ PASS |

### P1: Criar e ajustar trechos

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-10 | New segment: no target, from playhead, 10 s or to source end | `domain/studio/segment_rules_test.dart:223` – 42000→52000, target null; `:232` – clamps to source end; `studio_notifier_test.dart:356`; `e2e/studio_flow_test.dart:130-134` | ✅ PASS |
| STU-11 | Handle drag updates ms; field shows it | `waveform_view_test.dart:88` – reports new ms; `presentation/widgets/segment_row_test.dart:148`; `studio_notifier_test.dart:380`; `e2e/studio_flow_test.dart:139-150` | ✅ PASS |
| STU-12 | Typed valid `mm:ss.s` moves the handle | `studio_notifier_test.dart:406` – `'00:05.5'` → `endMs == 5500`; `domain/studio/time_code_test.dart:26` – `05:23.5` = 323500; `e2e/studio_flow_test.dart:156-158` | ✅ PASS |
| STU-13 | Integer ms, start inclusive, end exclusive | `segment_rules_test.dart:106` – touching segments (end = next start) do not overlap; `data/studio/drift_studio_draft_repository_test.dart:92` – int ms round-trip | ✅ PASS |
| STU-14 | Standard naipes, song's custom naipes, "Playback" as radios | `presentation/screens/studio/segment_target_sheet_test.dart:47` (order), `:67` (radio semantics), `:90` (custom by id), `:99` (Playback); `studio_screen_test.dart:328` | ✅ PASS |
| STU-15 | "Dois trechos para <destino>. Mude o destino de um deles." on both, extract disabled | `segment_rules_test.dart:79` – both `duplicateTarget`, `canExtract` false; `studio_screen_test.dart:276` – exact text `findsNWidgets(2)`, `onPressed == null` | ✅ PASS |
| STU-16 | "Escolha o naipe deste trecho.", extract disabled | `segment_rules_test.dart:90`; `studio_screen_test.dart:267` – exact text, `onPressed == null` | ✅ PASS |
| STU-17 | Bad format / negative / past end / end ≤ start → keep value, "Tempo inválido." under the field | `studio_notifier_test.dart:416` – 3 invalid inputs keep `(0, 10000)` and flag the field; `segment_rules_test.dart:185-215` – `time.out_of_range` / `time.order`; `segment_row_test.dart:85` – `errorText == 'Tempo inválido.'` | ✅ PASS |
| STU-18 | < 500 ms → "Trecho curto demais (mínimo 0,5 s).", extract disabled | `segment_rules_test.dart:62` (499 blocks), `:68` (500 accepted); `studio_screen_test.dart:289` – exact text, `onPressed == null` | ✅ PASS |
| STU-19 | Overlap of different targets painted + "Trechos sobrepostos" on both | `segment_rules_test.dart:96` – `overlap` on a and b, not blocking; `waveform_view_test.dart:136`; `segment_row_test.dart:68-80` – exact "Trechos sobrepostos" | ✅ PASS |
| STU-20 | Remove takes it out of list and waveform | `studio_notifier_test.dart:443` – segments `['seg-1']`, saved `['seg-1']` (waveform regions derive from the same list, `studio_screen.dart:341-344`) | ✅ PASS |
| STU-21 | Each row: target (color + name), start, end, duration `mm:ss.s` | `segment_row_test.dart:95` (color + name), `:125` (start/end/duration, Geist Mono) | ✅ PASS |
| STU-22 | 16 segments → "Adicionar trecho" disabled + "Máximo de 16 trechos." | `segment_rules_test.dart:243,247`; `studio_screen_test.dart:297` – `onPressed == null`, exact text | ✅ PASS |

### P1: Ouvir a prévia

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-23 | Plays from segment start, playhead within segment | `presentation/providers/segment_preview_player_test.dart:54` (clip = segment), `:66` (playhead in source ms) | ✅ PASS |
| STU-24 | At segment end: stop, playhead back to start | `segment_preview_player_test.dart:79` – pause called, seek to clip start, `playing == ['s1', null]` | ✅ PASS |
| STU-25 | Limit change during preview is respected | `segment_preview_player_test.dart:98` – clip 5500–9000 | ✅ PASS |
| STU-26 | "Parar" or another "Ouvir" stops the current | `segment_preview_player_test.dart:118,133`; `segment_row_test.dart:172` | ✅ PASS |
| STU-27 | Leaving the Studio stops the preview | `studio_notifier_test.dart:623` – after `container.dispose()`, `audio.created.single.disposed` true; `segment_preview_player_test.dart:142` | ✅ PASS |

### P1: Extrair as faixas

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-28 | Overlap → ConfirmSheet "Há trechos sobrepostos", "Extrair assim mesmo" / "Voltar" | `studio_screen_test.dart:345` – exact title and labels; "Voltar" → `calls` empty | ✅ PASS |
| STU-29 | Existing tracks → "Substituir faixas?" listing naipes, "Substituir faixas" / "Cancelar" | `studio_screen_test.dart:359` – title + `'Estes naipes já têm faixa: Soprano. …'`; `:382` – "Substituir faixas" extracts; `domain/studio/extraction_plan_test.dart:71,83`; `e2e/studio_flow_test.dart:207-215` | ✅ PASS |
| STU-30 | "Cancelar" extracts nothing | `studio_screen_test.dart:359` – `calls == ['plan']`; `studio_notifier_test.dart:540` – `toolkit.extracted` empty | ✅ PASS |
| STU-31 | "Soprano: 40 %" live region + "Cancelar extração" | `studio_screen_test.dart:410` – `_live('Soprano: 40 %')`; `e2e/studio_flow_test.dart:336-344` – "Tenor: 50 %" inside a `liveRegion` Semantics; `data/studio/studio_extractor_test.dart:468` – progress order | ✅ PASS |
| STU-32 | Each segment cut to private temp, re-encoded M4A (AAC) off the UI thread | `infrastructure/audio/ffmpeg_audio_toolkit_test.dart:10` – `-c:a aac -b:a 192k -ar 44100`; `studio_extractor_test.dart:177` – cuts in order from the Studio source; `integration_test/studio_toolkit_test.dart:74-80` | ✅ PASS |
| STU-33 | SHA-256, decodes, duration within 50 ms | `studio_extractor_test.dart:278` – +51 ms fails, −50 ms passes; `e2e/studio_flow_test.dart:253` – `sha256Hex(file) == hash`; `integration_test/studio_toolkit_test.dart:80` | ✅ PASS |
| STU-34 | App-made file name (content hash), never the source's | `studio_extractor_test.dart:177` – `filePath == '<hash>.m4a'`; `e2e/studio_flow_test.dart:251` | ✅ PASS |
| STU-35 | One transaction: valid tracks added (replaced in place, delay 0), segments marked extracted | `studio_extractor_test.dart:177` – 4 tracks, `startDelayMs [0,0,0]`, statuses extracted; `:226` – in-place replacement with delay 0, kept naipe keeps 800; `e2e/studio_flow_test.dart:238-253` | ✅ PASS |
| STU-36 | Cancel: stop, delete temp, song unchanged, back with segments intact | `studio_extractor_test.dart:399` – song unchanged, `libraryFiles == ['bass.mp3']`, `runFolderGone()`, statuses draft; `studio_notifier_test.dart:512`; `e2e/studio_flow_test.dart:350-366` – `_until(_runFolders(phone).isEmpty)` | ✅ PASS |
| STU-37 | A failed segment: others published, failed stays in draft | `studio_extractor_test.dart:278,334` – others published, failed segment `SegmentStatus.failed`; `:313`; `e2e/studio_flow_test.dart:277-289` | ✅ PASS |
| STU-38 | No space → not started, "Falta espaço no celular para extrair as faixas." | `studio_extractor_test.dart:356` – `studio.no_space`, `toolkit.extracted` empty; `:375,387` boundaries; `studio_notifier_test.dart:501`; `studio_screen_test.dart:241` exact toast | ✅ PASS |
| STU-39 | Never a partial or unpublished file in the tracks folder | `studio_extractor_test.dart:278,399,445` – `libraryFiles()` exact lists; `e2e/studio_flow_test.dart:267-272` | ✅ PASS |
| STU-40 | Replaced file released if unused elsewhere | `studio_extractor_test.dart:226` – `oldSoprano.existsSync()` false, `bass.existsSync()` true | ✅ PASS (the "used by another song" branch is the existing `LibraryFileReleaser`, outside this diff) |

### P1: Resultado e fonte

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-41 | Created list (target + duration) and failed list | `presentation/screens/studio/studio_result_view_test.dart:68,79`; `e2e/studio_flow_test.dart:219-230` | ✅ PASS |
| STU-42 | "Alinhar entradas" only primary, opens Alinhamento | `studio_result_view_test.dart:88`; `studio_screen_test.dart:423` – `route:track-align:song-1`; `e2e/studio_flow_test.dart:304-315` | ✅ PASS |
| STU-43 | ≥ 1 track → "Apagar arquivo-fonte" / "Guardar para recortar depois" | `studio_result_view_test.dart:97` – both labels tappable | ✅ PASS |
| STU-44 | "Apagar arquivo-fonte" deletes source, waveform, draft; tracks untouched | `studio_notifier_test.dart:573` – draft gone, `studio/ave` gone, track file exists | ✅ PASS |
| STU-45 | "Guardar para recortar depois" keeps source + segments | `studio_notifier_test.dart:560`; `e2e/studio_flow_test.dart:291-299` | ✅ PASS |
| STU-46 | None created → "Nenhuma faixa foi criada." + "Tentar de novo" back to Studio | `studio_result_view_test.dart:114` – exact text, retry; `studio_notifier_test.dart:592` – Editing with failed segment, `canExtract` true | ✅ PASS |

### P1: Rascunho que sobrevive

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-47 | Saved on every change, no save action | `studio_notifier_test.dart:390` – debounced single save with last value; `:637` – pending drag saved on dispose; `drift_studio_draft_repository_test.dart:126` | ✅ PASS |
| STU-48 | Reopen shows source, waveform, segments | `studio_notifier_test.dart:294`; `e2e/studio_draft_test.dart:179-193` – `reopened == made` after container restart | ✅ PASS |
| STU-49 | "Voltar" with a source asks "Guardar rascunho" / "Descartar rascunho" | `studio_screen_test.dart:465` – both options shown, keep → `['flush']` + leaves | ✅ PASS · ⚠️ Spec-precision gap: dismissing the sheet is not defined by the spec; the code treats it as "Guardar rascunho" and leaves (`studio_screen.dart:66-78`). Android system back has no `PopScope`, so it leaves without asking (draft still saved by `dispose`). |
| STU-50 | Confirm discard → source, waveform, segments deleted, song unchanged | `studio_screen_test.dart:478`; `studio_notifier_test.dart:608` – segments empty, folder gone, song still loads; `drift_studio_draft_repository_test.dart:139` | ✅ PASS |
| STU-51 | Banner "Você tem um corte em andamento." with "Retomar corte" / "Descartar" | `song_detail_screen_test.dart:948,956,962`; `e2e/studio_draft_test.dart:168-175` | ✅ PASS |
| STU-52 | "Descartar" asks via ConfirmSheet first | `song_detail_screen_test.dart:971` (cancel keeps), `:986` (confirm removes draft and banner) | ✅ PASS |
| STU-53 | Missing source → "O áudio deste corte não está mais disponível." + "Descartar rascunho" / "Importar outro áudio" | `studio_notifier_test.dart:312,323,339`; `studio_screen_test.dart:440,450`; `e2e/studio_draft_test.dart:227-233` | ✅ PASS |
| STU-54 | Deleting the song deletes its draft | `song_detail_screen_test.dart:1040` – folder and rows gone; `infrastructure/database/app_database_migration_test.dart:348` – cascade | ✅ PASS |

### P1: Privacidade

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-55 | Source, waveform, temp, outputs only in private storage | `studio_source_importer_test.dart:122` – under `library/studio/<songId>/`; `studio_extractor_test.dart:177` – outputs in `library/tracks`, run folder under app temp | ✅ PASS |
| STU-56 | Never in a room, a `.cantae`, or a backup | `e2e/studio_draft_test.dart:199-221` – package holds manifest + published track only, no source hash, no secrets in manifest | ✅ PASS for `.cantae` · ⚠️ Spec-precision gap: room transfer is excluded by construction (it sends song tracks only) and no backup feature exists in `lib/`; neither has an assertion |
| STU-57 | "Apagar tudo" removes the Studio folder and drafts | `e2e/studio_draft_test.dart:237-261` – `phone.studio` gone, rows `(0, 0)` | ✅ PASS |
| STU-58 | Paths and times as separate validated parameters | `ffmpeg_audio_toolkit_test.dart:10,38,54` (path with spaces and `;` stays one element), `:69` (relative path / bad times refused) | ✅ PASS |
| STU-59 | Logs carry only code, size, format — never path or name | No test. Inspection only: no log call in the Studio code; FFmpegKit set to `neverPrintLogs` + `avLogQuiet` (`lib/infrastructure/audio/ffmpeg_audio_toolkit.dart:58-60`) | ⚠️ Evidence gap (inspection only, no assertion) |

### Edge cases

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| STU-60 | Closed mid-extraction → next start deletes temp, song and draft as before | `infrastructure/studio/studio_bootstrap_test.dart:20`; `e2e/studio_draft_test.dart:157-162` | ✅ PASS |
| STU-61 | Replace sheet uses the song's tracks at extraction time | `extraction_plan_test.dart:101`; `studio_notifier_test.dart:540` – track saved after the draft → `replaced == [Soprano]` | ✅ PASS |
| STU-62 | Segment ending at source end accepted, cut to last ms | `segment_rules_test.dart:115,179`; `studio_extractor_test.dart:177` (`(900000, 1200000)`); `integration_test/studio_toolkit_test.dart:65,80` | ✅ PASS |
| STU-63 | No waveform → ruler + "Não deu para desenhar a forma de onda.", cut still possible | `studio_source_importer_test.dart:205`; `waveform_view_test.dart:159`; `studio_screen_test.dart:317` – exact text, primary enabled | ✅ PASS |
| STU-64 | Both themes, 130 % at 360 dp, ≥ 44 dp incl. handles, screen-reader handles by 0.1 s, live progress | `studio_screen_test.dart:492` (every state, both themes); `waveform_view_test.dart:99` (±100 ms), `:126` (≥ 44 dp); `studio_result_view_test.dart:128`; `song_detail_screen_test.dart:1000` | ✅ PASS |

**Status**: ❌ 1 AC with weak (non-discriminating) evidence (STU-06) · ⚠️ 3 spec-precision / evidence gaps flagged (STU-49 dismissal, STU-56 room/backup, STU-59 inspection-only).

**Spec texts**: every user-facing string the spec defines was found asserted verbatim (STU-02, 04, 05, 06, 15, 16, 17, 18, 19, 22, 28, 29 title/labels, 31, 38, 43, 46, 49 labels, 51, 53, 63). Author-invented texts (sheet messages such as "Sair do Studio?", "Descartar corte?", "Extraindo faixas…", "Nenhum áudio ainda") are not spec-anchored and are not counted as evidence.

---

## Discrimination Sensor

Scratch: `git worktree add --detach D:/tmp_cantae_flutter/wt HEAD` (generated `*.g.dart` copied, `flutter pub get --offline`); each mutant applied, targeted tests run, file restored. Worktree removed with `git worktree remove --force` + `prune`. Real-tree `git status --porcelain` was empty before and after (match confirmed).

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M01 | `lib/domain/studio/segment_rules.dart:25` | `< minSegmentMs` → `<=` (500 ms boundary) | domain, screens/studio | ✅ Killed (`500 ms is accepted`) |
| M02 | `segment_rules.dart:27` | duplicate-target rule → `if (false)` | domain, screens/studio, e2e flow | ✅ Killed (5 tests) |
| M03 | `segment_rules.dart:68` | `endMs > sourceMs` → `>=` (end = source end) | domain, notifier, e2e flow | ✅ Killed |
| M04 | `lib/data/studio/studio_extractor.dart:173` | `drift <= toleranceMs` → `<` (±50 ms) | data/studio | ✅ Killed (`off by 51 ms`: −50 must pass) |
| M05 | `studio_extractor.dart:129` | cancelled branch → `if (false)` (publishes after cancel) | data/studio, notifier, e2e flow | ✅ Killed (3 tests) |
| M06 | `studio_extractor.dart:137` | run-folder delete removed | data/studio, e2e flow | ✅ Killed (6 tests) |
| M07 | `lib/presentation/providers/studio_notifier.dart:161` | `invalidate(songByIdProvider)` removed (L-048) | providers, e2e flow | ✅ Killed |
| M08 | `studio_notifier.dart:160` | `invalidate(songsProvider)` removed | providers, e2e flow | ✅ Killed |
| M09 | `lib/presentation/screens/song_detail/song_detail_screen.dart` (delete flow) | draft `discard(song.id)` on song delete removed (STU-54) | screens/song_detail | ✅ Killed |
| M10 | `lib/data/studio/studio_source_importer.dart:82` | `durationMs > maxSourceMs` → `>=` | data/studio | ✅ Killed (`exactly 60 min is accepted`) |
| M11 | `studio_source_importer.dart:108` | `size > maxSourceBytes` → `>=` (exactly 400 MB refused) | data/studio | ❌ **Survived** |
| M12 | `lib/presentation/screens/studio/studio_screen.dart:110` | replace sheet skipped (`if (false)`) | screens/studio, e2e flow | ✅ Killed |
| M13 | `lib/domain/studio/extraction_plan.dart:22` | Playback track dropped from "existing tracks" | domain, data/studio | ✅ Killed |
| M14 | `song_detail_screen.dart` `_DraftBanner` | `!hasDraft` → `hasDraft` (banner inverted) | screens/song_detail, e2e draft | ✅ Killed |
| M15 | `segment_rules.dart:98` | `newAt` no longer clamps to source end | domain | ✅ Killed |
| M16 | `studio_notifier.dart:405` | `_extracting` double-tap guard removed | notifier | ✅ Killed |
| M17 | `lib/domain/studio/studio_draft.dart:115` | `maxSourceMs` 60 min → 90 min | domain, data/studio, notifier | ❌ **Survived** |
| M18 | `studio_draft.dart:114` | `maxSourceBytes` 400 MB → 800 MB | domain, data/studio | ❌ **Survived** |
| M19 | `studio_draft.dart:118` | `toleranceMs` 50 → 80 | domain, data/studio | ✅ Killed |
| M20 | `studio_notifier.dart:499` | `dispose()` no longer cancels a running extraction | providers, e2e | ❌ **Survived** (behavior not defined by the spec; see Fix 2) |

**Sensor depth**: expanded (20 behavior-level mutants)
**Result**: 16/20 killed — FAIL ❌

Why M11/M17/M18 survive: every STU-06 test expresses the limit as `StudioLimits.maxSourceBytes + 1` / `StudioLimits.maxSourceMs + 1`, so changing the constant moves the test with it; the spec values (400 MB, 60 min) are never asserted, and the "exactly 400 MB is accepted" boundary has no test (the duration side has one, `studio_source_importer_test.dart:198`).

---

## Author-flagged points

1. **Run-folder cleanup timing (STU-36/39)** — The cleanup sits in the `finally` of the `async*` generator (`studio_extractor.dart:134-141`). It runs on every exit: normal end, refused (folder never created), cancelled, and subscription cancel (the notifier's `if (!mounted) return` inside `await for` cancels the subscription; the generator then ends at its next `yield` and runs `finally`). It can run after the Result state is shown because the `await for` pauses while `_onEvent` reloads the draft. M06 is killed by 6 tests, and the E2E waits for `_runFolders(phone).isEmpty` after cancel (`e2e/studio_flow_test.dart:356`). An app kill is covered by `bootstrapStudio()` (STU-60). **Guaranteed.** Side note (M20): when the screen goes away mid-cut, the native FFmpeg session keeps going until `_extractor.cancel()` is called; `dispose()` does call it, but no test asserts that.
2. **Leave sheet / "Apagar arquivo-fonte"** — Dismissing the leave sheet counts as "Guardar rascunho" and still leaves the screen. The spec doesn't define this (flagged as a spec-precision gap on STU-49). Nothing is lost because the draft is kept. "Apagar arquivo-fonte" deletes without a second confirmation. The spec (STU-44) does not require one and ranks above AGENTS.md's ConfirmSheet rule, and the button is itself an explicit choice on the result screen. Not a gap; product can decide.
3. **Invented texts** — Every spec-defined string is asserted verbatim (list above). Author-invented strings are not counted as evidence.
4. **Real toolkit** — `integration_test/studio_toolkit_test.dart` asserts probe ±50 ms (`:52`), 12 000 waveform bytes (`:59`), four cuts within ±50 ms including one ending at the source end (`:80`), cancel → `studio.cancelled` (`:94`) and PNG → `studio.unreadable` (`:103`). The Verifier did not re-run it on the emulator (optional); the authors' run is recorded in `tasks.md` T10.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (only the studio route placeholder test was removed, replaced by the real route test) |
| No scope creep | ✅ (no variants, no silence suggestion) |
| Matches patterns | ✅ (Result/Failure in domain, ports, Riverpod, ConfirmSheet, tokens) |
| Spec-anchored outcome check | ❌ STU-06 values not anchored (see sensor) |
| Per-layer Coverage Expectation met | ✅ domain 1:1; screen/E2E cover happy + edge + error |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` | ✅ (one note: no `PopScope` on the Studio, unlike the room screens, so Android system back skips the leave sheet) |

---

## Edge Cases

- [x] STU-60 app closed mid-extraction: temp emptied at boot, song and draft kept
- [x] STU-61 tracks added after the draft count in the replace sheet
- [x] STU-62 segment ending at the source end
- [x] STU-63 no waveform: ruler + warning, cut still possible
- [x] STU-64 themes / 130 % / 360 dp / 44 dp / screen reader / live region

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py`
- **Result**: analyze 0 issues; format exit 0; `flutter test` **2621 passed, 0 failed, 0 skipped**; `check_layers` OK
- **Test count before feature**: not measured by a base run. The diff removes one parametrised placeholder test (the studio entry in the "renders ComingSoonScreen" loop, superseded by `app_router_test.dart:459`) and adds about 5 070 test lines in 27 files.
- **Skipped tests**: none
- **Failures**: none (the known-flaky room tests passed in this run)
- **Device gate** (`integration_test/studio_toolkit_test.dart`): not re-run by the Verifier

---

## Fix Plans

### Fix 1: STU-06 limits are not anchored to the spec (M11, M17, M18) — Major

- **Root cause**: the importer tests build their inputs from `StudioLimits`, so the spec values are never asserted, and the exact 400 MB boundary is not tested.
- **Fix task**: in `test/data/studio/studio_source_importer_test.dart` (or `test/domain/studio/studio_draft_test.dart`), assert `StudioLimits.maxSourceBytes == 400 * 1024 * 1024` and `StudioLimits.maxSourceMs == 3600000` as literals, and add "exactly 400 MB is accepted" (sparse file `truncateSync(400 * 1024 * 1024)`, expect success).
- **Verify**: re-apply M11, M17, M18 in a scratch worktree; all three must fail `flutter test test/data/studio test/domain/studio`.
- **Done when**: the three mutants are killed and the gate is green.

### Fix 2: Leaving the Studio mid-extraction (M20) — Minor

- **Root cause**: the spec does not say what happens to a running extraction when the Studio is closed. `dispose()` cancels it (`studio_notifier.dart:499`), but no test asserts that.
- **Fix task**: add a notifier test that disposes the container while the fake toolkit holds a segment, then expects the job to be cancelled, the song unchanged and the run folder gone. Optionally record the rule as an assumption in `spec.md` ("Sair do Studio durante a extração cancela a extração").
- **Verify**: M20 is killed.

### Fix 3 (optional, spec-precision): STU-49 dismissal / system back — Minor

- Decide whether dismissing the leave sheet should stay on the Studio, and whether Android system back should open the same sheet (`PopScope`, as the room screens do). Record the decision in `spec.md` and cover it with a widget test.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| STU-06 | Implementing | ❌ Needs Fix |
| STU-01..05, STU-07..64 | Implementing | Implementing (they pass this iteration; set to Verified on the re-verification PASS) |

---

## Summary

**Overall**: ❌ Not Ready (one fix round)

**Spec-anchored check**: 64/64 ACs have test evidence; 63 match the spec outcome, 1 is weak (STU-06); 3 spec-precision/evidence gaps flagged (STU-49, STU-56, STU-59)
**Sensor**: 16/20 mutations killed
**Gate**: 2621 passed, 0 failed

**What works**: segment rules (500 ms, duplicate, end = source end), the ±50 ms check, cancel leaving the song and `library/` untouched, run-folder cleanup on every outcome, the replace sheet including Playback and tracks added later, provider invalidation after publish (L-048), draft discarded with the song, draft kept out of `.cantae`, the Detalhe banner, and verbatim spec texts.

**Issues found**: Fix 1 (pin the STU-06 values and the 400 MB boundary); Fix 2 (cover leaving mid-extraction); Fix 3 (decide what dismissing the leave sheet and system back do).

**Next steps**: route Fix 1 and Fix 2 to an implementer, then run re-verification (iteration 2 of max 3).
