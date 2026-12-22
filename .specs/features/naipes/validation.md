# Naipes — Verifier report

**Date**: 2026-12-22
**Spec**: `.specs/features/naipes/spec.md` (NAI-01..NAI-23)
**Diff range**: `839663f..HEAD` (HEAD = a040a51)
**Verifier**: independent sub-agent (author ≠ verifier), re-verify iteration 2

**Verdict**: PASS

**Result**: PASS — M15 and M17 (iteration 1 survivors) are now killed by a040a51; the fix commits cf80309, 7d5bfce, d926f1e are covered by discriminating tests (5 of 6 new mutants killed; the one survivor, M20, is an equivalent mutant). Every AC has file:line evidence.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T9 | ✅ Done (`[x]` in tasks.md) | — |

---

## Spec-Anchored Acceptance Criteria

| ID | Spec-defined outcome | `file:line` + assertion | Verdict |
| -- | -------------------- | ----------------------- | ------- |
| NAI-01 | `mezzoSoprano`, `baritone` exist; `standardNaipes` = S, Mz, C, T, Br, B | `test/domain/entities/naipe_test.dart:10` `expect(standardNaipes, [soprano, mezzoSoprano, contralto, tenor, baritone, bass])`; old indices `:21-25` | ✅ |
| NAI-02 | Detalhe, editor, Alinhamento, Studio, Perfil, sala use that order, extras after | Detalhe `test/presentation/screens/song_detail/song_detail_screen_test.dart:430` (Soprano above Barítono); editor `test/presentation/screens/song_editor/song_editor_screen_test.dart:356` (rows sorted by y); Alinhamento `test/presentation/screens/track_align/track_align_screen_test.dart:249`; Studio `test/presentation/screens/studio/segment_target_sheet_test.dart:60` (exact label list, extras + Playback after); Perfil `test/presentation/screens/profile/profile_form_test.dart:137-141` (3×2 grid in order); sala `test/domain/rehearsal_room/room_mix_plan_test.dart:163` (`options` exact list) | ✅ (Detalhe extras-after: `song_detail_screen_test.dart:557-558`) |
| NAI-03 | "Mz"/"Br", colors A13A4A/E8919D and 2B6670/85C1C9, names from ARB | `test/presentation/widgets/naipe_labels_test.dart:101,109` (letter + text color + background per theme, both themes); `test/presentation/theme/voice_part_colors_test.dart:36,42,72,78` (hex values light + dark); names: `lib/l10n/app_pt.arb:821-822`, rendered in `test/presentation/widgets/lyric_line_row_test.dart:168` | ✅ |
| NAI-04 | Selector letters S, Mz, C, T, Br, B, no duplicate | `test/presentation/widgets/naipe_selector_test.dart:140-142` `find.text(letter), findsOneWidget` for each at 320 dp/200 % | ✅ |
| NAI-05 | Studio files `Mezzo-soprano.m4a` / `Barítono.m4a`, track in that naipe | `test/data/studio/studio_extractor_test.dart:291-294` | ✅ |
| NAI-06 | complete ⇔ ≥1 non-playback track; playback-only and empty are not | `test/domain/entities/song_test.dart:22,26-27,31,35-41,45-46,50-56`; UI: `song_detail_screen_test.dart:460`, `test/presentation/widgets/song_row_test.dart:81,95` | ✅ |
| NAI-07 | RF15 in both PRDs + new AD in STATE.md | `docs/prd-cantae-refatorado.md` RF15/RF17, `docs/prd-cantae-mvp-consolidado.md` RF15, `.specs/STATE.md` AD-024 (doc diff inspected) | ✅ (doc-only) |
| NAI-08 | only naipes with a track, standard order, extras after; "Enviar faixa" row below, opens Faixas; created songs only | only-with-track `song_detail_screen_test.dart:428-438`; empty song `:474-477`; opens Faixas `:494`; received hides it `:914`; complete song shows it `:406` | ✅ order standard < extra < "Enviar faixa": `song_detail_screen_test.dart:557` `expect(ys[0], lessThan(ys[1]))`, `:558` `expect(ys[1], lessThan(ys[2]))` (M17 killed). Deliberate deviation already reported: the row is shown always, not only without naipes |
| NAI-09 | editor lists rows with a track + Playback; sheet = free standard naipes, then "Naipes já criados", "Novo naipe" | `test/presentation/providers/song_editor_notifier_test.dart:212-213,234-245`; `song_editor_screen_test.dart:273-278,433-446` (order, standard before "Novo naipe", used ones absent) | ✅ |
| NAI-10 | choosing a standard naipe creates its row in standard position and opens the picker | `song_editor_notifier_test.dart:345-357`; `song_editor_screen_test.dart:352-357` | ✅ |
| NAI-11 | removing a standard track / cancelling the file drops the row; naipe back in the sheet | `song_editor_notifier_test.dart:367-368` (cancel), `:627-628` (remove, back in `addableStandardNaipes`), `:631-634` (save omits it); `song_editor_screen_test.dart:367,546` | ✅ |
| NAI-12 | limit message only for extras; free standard naipes stay in the sheet | `song_editor_notifier_test.dart:507`; `song_editor_screen_test.dart:495-507` (button enabled, no "Novo naipe", Soprano still addable) | ✅ with an unused device naipe at the limit: `song_editor_screen_test.dart:506` `expect(find.text('Naipes já criados'), findsNothing)`, `:507` `find.text('Coro'), findsNothing` (M15 killed); enabled + Soprano addable `:508-512` |
| NAI-13 | route with `naipe` opens with that row created and picker open | `song_editor_screen_test.dart:600-604` (`?naipe=bass` on a song without Baixo: picker called once, Baixo row shows the file) | ✅ |
| NAI-14 | button with badge + name (or "Nenhum"), ≥48 dp | `test/presentation/widgets/lyric_line_row_test.dart:131-137,149`; "Editar" 48 dp `:112-113` | ✅ |
| NAI-15 | sheet = 6 standard + "Nenhum" in order, current marked; pick closes + saves; dismiss changes nothing | `lyric_line_row_test.dart:169-178` (labels, selected), `:202` (closed), `:209` (`calls.naipes == [baritone, null]` after a scrim dismiss) | ✅ (standard-only is the reported deliberate deviation) |
| NAI-16 | button and sheet fit 320 dp at 200 % | `lyric_line_row_test.dart:223,226,232-233`; selector 48 dp at 320 dp/200 % `naipe_selector_test.dart:150` | ✅ (overflow-exception based) |
| NAI-17 | protocol 5; Mz/Br round-trip in track, lyric line, naipe choice; old indices unchanged | `test/domain/session/room_entry_rules_test.dart:57`; `test/data/session/room_rehearsal_message_test.dart:400-403,410,423-424` | ✅ |
| NAI-18 | export `formatVersion` 2; import accepts 1 and 2; new naipes round-trip | `test/data/package/song_package_exporter_test.dart:113`; `test/data/package/package_manifest_json_test.dart:164,202,235-236`; `test/domain/package/song_package_test.dart:142-155` | ✅ |
| NAI-19 | old default stays valid; Mz/Br selectable as default | `test/data/repositories/local_profile_repository_test.dart:124,131-132`; profile grid `profile_form_test.dart:131-139` | ✅ |
| NAI-20 | old songs load unchanged, no migration | `test/data/mappers/song_track_mapper_test.dart:80` (every `Naipe` by name); `song_editor_notifier_test.dart:228-231` | ✅ |
| NAI-21 | mix order from `standardNaipes`; Mz/Br same volume rules | `room_mix_plan_test.dart:88-100,163-170` | ✅ |
| NAI-22 | Biblioteca: only badges of standard naipes with a track, in order; "Incompleta" with no naipe track; no "Falta…" | `song_row_test.dart:158-164` (3 badges, S < Mz < B by x), `:81-82,95-96`; six badges fit 320 dp/200 % without cutting the title `:171-185` | ✅ |
| NAI-23 | "Mezzo-soprano"/"Barítono" (any case) reserved | `test/domain/library/song_rules_test.dart:114-121` | ✅ |

**Status**: 23/23 ACs have evidence; the 2 compound clauses flagged in iteration 1 (NAI-08, NAI-12) are now asserted.

---

## Discrimination Sensor

Scratch: `git worktree add --detach` under the session scratchpad (git-ignored `lib/infrastructure/database/app_database.g.dart` copied in). Iteration 1 rows M1–M16 are kept from that run. Iteration 2 (HEAD a040a51): real tree porcelain before = `?? .specs/features/naipes/validation.md`, after worktree removal = same; worktree porcelain clean after each mutant was reverted.

| # | File | Mutation | Tests run | Outcome |
| - | ---- | -------- | --------- | ------- |
| M1 | `lib/domain/entities/song.dart:33` | `any(!isPlayback)` → `isNotEmpty` | song_test | ✅ Killed |
| M2 | `lib/domain/entities/naipe.dart:14` | swap Mezzo-soprano / Contralto in `standardNaipes` | naipe, profile_form, lyric_line_row, segment_target_sheet | ✅ Killed (4 files) |
| M3 | `lib/presentation/widgets/voice_part_badge.dart:83` | Br → B | naipe_selector, naipe_labels | ✅ Killed |
| M4 | `lib/domain/session/room_entry_rules.dart:7` | protocol 5 → 4 | room_entry_rules | ✅ Killed |
| M5 | `lib/domain/package/song_package.dart:46` | `< oldestFormatVersion` → `< formatVersion` | song_package, package_manifest_json | ✅ Killed |
| M6 | `lib/presentation/providers/song_editor_notifier.dart:140` | `addableStandardNaipes` unfiltered | editor notifier + screen | ✅ Killed |
| M7 | `song_editor_notifier.dart:379` | `_dropEmptyStandardRow` no-op | editor notifier + screen | ✅ Killed |
| M8 | `lib/domain/library/song_rules.dart:17` | drop reserved `barítono` | song_rules | ✅ Killed |
| M9 | `lib/presentation/screens/song_detail/song_detail_screen.dart:223` | list all standard naipes | song_detail_screen | ✅ Killed |
| M10 | `lib/presentation/widgets/lyric_line_row.dart:412` | report `null` on sheet dismiss | lyric_line_row | ✅ Killed |
| M11 | `song_editor_notifier.dart:371` | new standard row appended instead of ranked | editor notifier + screen | ✅ Killed |
| M12 | `lib/presentation/widgets/song_row.dart:31` | badges in track order, not `standardNaipes` | song_row | ✅ Killed |
| M13 | `lib/data/studio/studio_extractor.dart:288` | `Barítono` → `Baritono` file name | studio_extractor | ✅ Killed |
| M14 | `lib/presentation/screens/song_editor/song_editor_screen.dart:276` | "Adicionar naipe" disabled at the extras limit | song_editor_screen | ✅ Killed |
| M15 | `lib/presentation/screens/song_editor/add_naipe_sheet.dart:148` | drop `canCustom &&` (existing extras offered at the limit) | song_editor_screen | ✅ Killed (iter 2; survived iter 1) |
| M16 | `song_detail_screen.dart:228` | "Enviar faixa" shown on received songs | song_detail_screen | ✅ Killed |
| M17 | `song_detail_screen.dart:223-227` | custom naipe rows before the standard ones | song_detail_screen | ✅ Killed (iter 2; survived iter 1) |
| M18 | `lib/presentation/widgets/song_row.dart:110` | badges beside the title up to the full row width (`<= maxWidth` instead of `maxWidth / 2`) | song_row | ✅ Killed |
| M19 | `lib/presentation/widgets/segmented_control.dart:57` | drop `share < CantaeSpacing.minTouchTarget ||` | naipe_selector, segmented_control | ✅ Killed |
| M20 | `lib/presentation/widgets/lyric_line_row.dart:334` | "Editar" `minWidth` 48 → 44 | lyric_line_row | ⚪ Survived — equivalent: "Editar" + 2×8 dp padding is already wider than 48 dp, and `widthOf` keeps `math.max(…, 48)` |
| M21 | `song_row.dart` stacked branch | stacked `Column` → `Row` (badges never go below) | song_row | ✅ Killed |
| M22 | `lyric_line_row.dart:335` | "Editar" `minHeight` 48 → 44 (the actual d926f1e fix) | lyric_line_row | ✅ Killed |

**Sensor depth**: expanded (22 manual mutants). 21/22 killed; 1 equivalent survivor (M20), no test gap.

---

## Code Quality

| Check | Status |
| ----- | ------ |
| Minimum code / no scope creep | ✅ (8 copies of the standard list replaced by one `standardNaipes`) |
| Surgical changes | ✅ (`_AddLineButton` 44→48 dp touch target is a small a11y fix in a touched screen) |
| Matches patterns (Result in domain, l10n, tokens) | ✅ — `Mz`/`Br` literals carry `// l10n-ignore`, same as the other badge letters |
| `domain/` layer rule | ✅ `scripts/check_layers.py` OK |
| Spec-anchored outcome check | ✅ all clauses asserted |
| Every new test maps to an AC | ✅ (NAI tags in comments/names) |
| Guidelines followed | `CLAUDE.md`, `AGENTS.md` (testing rules, l10n, tokens) |

---

## Edge Cases

- [x] NAI-19 profile default — repository + form tests
- [x] NAI-20 pre-feature songs — mapper by name, no migration
- [x] NAI-21 mix rules — gains test
- [x] NAI-22 Biblioteca row — badges + "Incompleta"
- [x] NAI-23 reserved names — domain test

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test` (run in the scratch worktree at HEAD a040a51)
- format: 510 files, 0 changed; analyze: "No issues found!"; check_layers: OK
- **flutter test**: +2740, 0 failed, 0 skipped — "All tests passed!" (iteration 1: 2737; +3 new regression tests, none removed)
- Known flaky (CTL-36, VIS-34): did not fail in this run.

---

## Fix Plans

None. Iteration 1 fixes 1 (NAI-12, M15) and 2 (NAI-08, M17) landed in a040a51 and both mutants are killed.

Note (not a gap): M20 is equivalent for the "Editar" label. If the label ever gets shorter than ~32 dp, a width assertion with a short label would be needed; `lyric_line_row_test.dart:113` already asserts width ≥ 48 for the current label.

---

## Requirement Traceability Update

| Requirement | Previous | New |
| ----------- | -------- | --- |
| NAI-01..23 | Implemented | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready.
**Spec-anchored check**: 23/23 ACs evidenced, all clauses asserted.
**Sensor**: 21/22 killed (1 equivalent).
**Gate**: 2740 passed, 0 failed.
