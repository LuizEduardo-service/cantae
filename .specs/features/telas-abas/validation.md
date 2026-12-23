# Telas das abas Validation

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-abas/spec.md`
**Diff range**: `develop..feature/telas-abas` (dac374a..d3e1890, 14 commits)
**Verifier**: independent sub-agent (author ≠ verifier)

**Result:** FAIL

One surviving mutant (M5): no test pins the Biblioteca's sort under the count when the two do not fit side by side, a behavior the spec's decisions table sets. Every AC has evidence; the gate is green. One fix task below.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1..T11 | ✅ Done | all `[x]` in tasks.md |

---

## Spec-Anchored Acceptance Criteria

Paths: `LT` = `test/presentation/screens/library/library_screen_test.dart`, `LL` = `test/presentation/screens/library/library_screen_layout_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| ABA-01 | With songs, "Nova música" and "Importar" on the top line; each opens its screen | `LT:543`, `LT:545` - both pills' bottom `lessThanOrEqualTo(title)`; `LT:550` - `find.text('route:song-create')` after tapping "Nova música"; `LT:577` - `find.text('route:package-import')` after tapping "Importar" | ✅ PASS |
| ABA-02 | Empty: only "Importar" on top; empty state keeps both actions | `LT:561` - `find.text('Nova música'), findsNothing`; `LT:564` - `'Abrir pacote .cantae'` found; `LT:563` - `'Cadastrar primeira música'` found | ✅ PASS |
| ABA-03 | "1 música", "3 músicas", "0 músicas"; number in Geist Mono | `LT:344` - `find.text('1 música')`; `LT:357` + `LT:366` - `'3 músicas'`, number span `fontFamily == 'Geist Mono'` (words not mono, `LT:368`); `LT:381` - `find.text('0 músicas')` | ✅ PASS |
| ABA-04 | Search, filters, count, sort and list scroll together | `LT:244-247` - after a drag, search field, "Todas" filter and first row moved by the same `moved > 100` | ✅ PASS (count/sort not measured directly; they sit in the same sliver as the search, M13 killed) |
| ABA-05 | 320 dp / 200 %: filters and sort wrap, first row reachable, no overflow | `LT:262-263` - `expectTextNotCut` on "Nome (A-Z)" and "Recebidas"; `LT:268-273` - `takeException() isNull`, first row inside 0..640 after `scrollUntilVisible` | ✅ PASS for the AC; ❌ the decisions-table rule "sort on its own line below the count" is untested (M5 survived) |
| ABA-06 | Loading, empty, filtered-empty, error keep behavior and texts | pre-existing tests unchanged in the diff: `LT:295` (skeleton), `LT:392` (empty), `LT:423-424` (filtered-empty), `LT:492-497` (error + retry); `LL:96..143` - the five states pass the matrix | ✅ PASS |
| ABA-07 | Perfil keeps §6.13 layout, no overflow across the matrix | `test/presentation/screens/profile/profile_screen_test.dart:431-434` - matrix + `expectTextNotCut` on name, naipe, "Editar", "Aparência"; sections by pre-existing tests at `:190`, `:262`, `:301` | ✅ PASS (matrix checks short words only: the test font is ~2× Geist width) |
| ABA-08 | "Salvar perfil" in the fixed footer, on screen without scrolling, every cell | `test/presentation/screens/profile/profile_edit_screen_test.dart:226-229` - `save.top >= 0`, `save.bottom <= combination.size.height`, not cut | ✅ PASS |
| ABA-09 | Criar sala, Entrar em sala, song sheet keep behavior; primary in fixed footer on screen | Criar sala: `test/presentation/screens/room_create/room_create_screen_test.dart:430-433` - "Começar a conduzir" inside the screen in every cell. Song sheet: `test/presentation/screens/room_create/song_choice_sheet_test.dart:163` - "Sem música" reached and picked at 320/200 %. Entrar em sala: `test/presentation/screens/room_join/room_join_screen_test.dart:566-570` - "Entrar como", "Cantor", "Visitante" inside the screen | ⚠️ Spec-precision gap (see below) |
| ABA-10 | Matrix 4 sizes × 3 scales × 2 themes, no overflow, 4 guidelines | `test/helpers/layout_matrix.dart:70-90` (takeException + androidTapTarget, iOSTapTarget, labeledTapTarget, textContrast), called at `LL:96,112,123,133,143`, `profile_screen_test.dart:417`, `profile_edit_screen_test.dart:210`, `room_create_screen_test.dart:411`, `song_choice_sheet_test.dart:127`, `room_join_screen_test.dart:545` | ✅ PASS |
| ABA-11 | 7 files with no literal, out of `redesign` | `test/presentation/l10n/ui_literal_guard_test.dart:10-114` - the 7 paths removed from `redesign` (only allow-list); M10 killed | ✅ PASS |
| ABA-12 | Texts unchanged word for word | Independent check: all 142 UI literals removed from `lib/presentation` in the diff are present in `app_pt.arb` values (script, 0 missing); pre-existing text assertions unchanged except "1 músicas" → "1 música" (`LT:344`); M11 killed | ✅ PASS |
| ABA-13 | Filtered-empty inside the scroll area; "Limpar busca" clears field and filter | `LT:289-292` - "Limpar busca" and "Nada encontrado para "zzzz"" share the search field's `Scrollable`; `LT:458` - field text empty after tap; `LT:460` - list back | ✅ PASS |
| ABA-14 | Long title at 200 %: ≤ 2 lines, badges below | `test/presentation/widgets/song_row_test.dart:292` - height `<= 2 * oneLine`; `:297` - each badge top `>=` title bottom | ✅ PASS |

**Status**: ✅ All 14 ACs have evidence. ⚠️ 1 spec-precision gap (ABA-09).

### Spec-precision gap: ABA-09 on Entrar em sala

ABA-09 says the primary action of all three screens lives in the fixed footer. UI_SPEC §6.8 puts [P] "Entrar" in the code card and "Entrar como" in the footer; the code follows §6.8 (`lib/presentation/screens/room_join/room_join_screen.dart:268`, footer `:160`). The author reported this; no `// SPEC_DEVIATION` marker was needed since UI_SPEC is the screen source. The test asserts the footer control, and no test checks that "Entrar" is reachable across the matrix (pre-existing behavior tests cover it at default size). Fix the spec wording, not the code.

### Other author notes checked

- Short words in `expectTextNotCut` checks: the test font draws each glyph 1 em wide, about twice Geist; justified in the test comments (`profile_screen_test.dart:412-414`, `room_join_screen_test.dart:572-575`). Not a gap.
- Dashed badges for missing naipes in `SongRow`: no AC asks for it. Out of this spec.

---

## Discrimination Sensor

Scratch: temporary `git worktree` of d3e1890 under the session scratchpad, removed after the run. Real-tree `git status --porcelain` matched the empty pre-sensor baseline.

| # | File | Mutation | Tests | Killed? |
| - | ---- | -------- | ----- | ------- |
| M1 | `library_screen.dart:45` | `!hasSongs` → `hasSongs` (pills on the wrong state) | LT | ✅ Killed (ABA-01, ABA-02, LAY-07) |
| M2 | `library_screen.dart:55` | "Nova música" opens `package-import` | LT | ✅ Killed (ABA-01) |
| M3 | `app_localizations_pt.dart:1546` | `one: '1 música'` → `'1 músicas'` | LT | ✅ Killed |
| M4 | `library_screen.dart:318` | `MonoNumbersText` → `Text` | LT | ✅ Killed (ABA-03) |
| M5 | `library_screen.dart:324` | sort never moves below the count (`if (false && stacks(...))`) | LT + LL | ❌ Survived |
| M6 | `library_screen.dart:358` | drop `_search.clear()` | LT | ✅ Killed (#11) |
| M7 | `library_screen.dart:290` | filtered-empty replaces the scroll area | LT | ✅ Killed (ABA-13, ABA-03) |
| M8 | `song_row.dart:46` | `maxLines: 2` → `3` | song_row_test | ✅ Killed (ABA-14) |
| M9 | `room_join_screen.dart:187` | footer no longer scrolls | room_join test | ✅ Killed (ABA-09/10) |
| M10 | `library_screen.dart:43` | literal `'Biblioteca'` back | l10n guard | ✅ Killed (ABA-11) |
| M11 | `app_localizations_pt.dart:1703` | "Começar a conduzir" → "Começar conduzir" | room_create test | ✅ Killed (ABA-12) |
| M12 | `library_screen.dart:292` | header `SliverToBoxAdapter` → `PinnedHeaderSliver` (search fixed) | LT | ✅ Killed (ABA-04, ABA-05) |

**Sensor depth**: lightweight+ (12 mutants)
**Result**: 11/12 killed - FAIL ❌

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (SongRow: 3 lines; shared `CantaeScaffold`/`CantaeNavBar`/`SegmentedControl` untouched) |
| No scope creep | ✅ |
| Matches patterns | ✅ |
| Spec-anchored outcome check | ✅ except ABA-09 gap |
| Every test maps to a spec requirement | ✅ (19 new widget tests, each tagged with its AC) |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §3/§7, `test/helpers/layout_matrix.dart` | ✅ |

---

## Edge Cases

- [x] ABA-13: filtered-empty inside the scroll area, "Limpar busca" clears field and filter
- [x] ABA-14: long title wraps to 2 lines, badges below

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (run in the scratch worktree at d3e1890)
- **Result**: format OK, analyze no issues, layers OK, 2904 passed, 0 failed, 0 skipped
- **Delta**: +19 new widget tests; no test removed; one assertion changed by the spec ("1 músicas" → "1 música")

---

## Fix Plans

### Fix 1: pin the sort under the count when they don't fit side by side

- **Root cause**: ABA-05's tests check that nothing overflows or cuts, and `SegmentedControl` stacks its options inside a narrow `Expanded`, so a layout that never moves the sort below the count passes too.
- **Fix task**: in `LT`, at 320×640 and 200 %, assert the sort's top (`find.text('Nome (A-Z)')`) is at or below the bottom of the count text (`find.text('3 músicas')`); at 390×844 and 100 %, assert they share a line (sort top above count bottom). Must kill M5.
- **Priority**: Minor

### Fix 2 (spec, no code): ABA-09 wording

- Say the primary action is in the fixed footer for Criar sala and Editar perfil, and that on Entrar em sala the footer holds "Entrar como" with "Entrar" in the code card (§6.8).

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| ABA-01..04, ABA-06..08, ABA-10..14 | ✅ Verified |
| ABA-05 | ❌ Needs fix (Fix 1) |
| ABA-09 | ⚠️ Verified against UI_SPEC §6.8; spec wording to fix |

---

## Summary

**Overall**: ⚠️ Issues

**Spec-anchored check**: 14/14 ACs with evidence, 1 spec-precision gap (ABA-09)
**Sensor**: 11/12 killed (M5 survived)
**Gate**: 2904 passed, 0 failed

**Next steps**: Fix 1 (one test), fix the ABA-09 wording, re-run the Verifier.
