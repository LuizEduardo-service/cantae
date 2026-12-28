# Layout Matrix Coverage Validation

**Date**: 2026-12-28
**Spec**: `.specs/features/layout-matrix-coverage/spec.md`
**Diff range**: 8fe6cdc..HEAD (af420ab, 18 commits)
**Verifier**: independent sub-agent (author ≠ verifier)

**Verdict**: FAIL

The build gate fails: `dart format --output=none --set-exit-if-changed .` exits 1 on `test/presentation/screens/studio/studio_screen_test.dart:202-203` (commit 9939270). The CI runs the same check. Everything else passes: analyze, layer check, 3296 tests, and 9 of 9 mutants killed.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `grep -r ComingSoon lib test` finds nothing |
| T12 | ✅ Done | `prepare` hook, 3 helper tests |
| T13 | ✅ Done | `FooterButtonPair` with 7 tests, COMPONENTS.md updated |
| T2..T11 | ✅ Done | One matrix test per spec state |
| — | ❌ | Commit 9939270 (the Studio test) is not formatted, so the build gate fails |

---

## Spec-Anchored Acceptance Criteria

Every matrix test calls `expectLayoutMatrix` (`test/helpers/layout_matrix.dart:46`). It covers 24 cells and fails on a layout exception (`:79-82`) or on any failed `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget` or `textContrast` check (`:90-100`). "Passes the full matrix" is the spec-defined outcome. All of these tests pass at HEAD.

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| LMX-01 | Primeiro uso steps 1, 2, 3 pass the matrix | `test/presentation/screens/onboarding/onboarding_screen_test.dart:377-405`: one test per step; `expect(find.text('Passo $step de 3'), findsOneWidget)`, `expectTextNotCut` on the title and footer labels (:392, :398) | ✅ PASS |
| LMX-02 | Complete song + custom naipe + pending-cut banner | `test/presentation/screens/song_detail/song_detail_screen_test.dart:1274-1318`: `find.textContaining('Incompleta')` findsNothing (:1302), banner `expectTextNotCut` (:1304-1305), custom naipe 'Solista' scrolled to and not cut | ✅ PASS |
| LMX-03 | Incomplete song | `song_detail_screen_test.dart:1320-1346`: `find.textContaining('Incompleta')` findsOneWidget (:1343) | ✅ PASS |
| LMX-04 | Editor with marked lines | `test/presentation/screens/lyrics_editor/lyrics_editor_screen_test.dart:629` (fixture `_song` :130-134 has one line with an onset) | ✅ PASS |
| LMX-05 | Editor with no lines | `lyrics_editor_screen_test.dart:633-639`: 'Nenhuma linha ainda' and 'Acrescentar linha' not cut | ✅ PASS |
| LMX-06 | Editor with the save-error banner | `lyrics_editor_screen_test.dart:641-651`: save fails, 'Não foi possível salvar' not cut | ✅ PASS |
| LMX-26 | Marking while playing: Marcar agora, Pausar, Salvar letra | `lyrics_editor_screen_test.dart:653-659` | ✅ PASS |
| LMX-07 | Solo ready, with tracks and lyrics | `test/presentation/screens/solo_player/solo_player_screen_test.dart:916-931`: three footer labels not cut, 'Tocar' bottom ≤ screen height (:926-928) | ✅ PASS |
| LMX-08 | Solo read error | `solo_player_screen_test.dart:933-946` | ✅ PASS |
| LMX-09 | History with rehearsals | `test/presentation/screens/history/rehearsal_history_screen_test.dart:380-387` | ✅ PASS |
| LMX-10 | History empty | `rehearsal_history_screen_test.dart:389-392` | ⚠️ The matrix passes, but the page title 'Ensaios' is not checked (LMX-20) |
| LMX-11 | History read error | `rehearsal_history_screen_test.dart:394-398` (this state has no page title) | ✅ PASS |
| LMX-12 | Import, invalid package | `test/presentation/screens/package_import/package_import_screen_test.dart:462-487` | ✅ PASS |
| LMX-13 | Conflict sheet, "Substituir a minha" chosen (warning visible) | `test/presentation/screens/package_import/package_conflict_sheet_test.dart:328-366`: the warning text is not cut | ✅ PASS |
| LMX-14 | Seus dados with storage computed | `test/presentation/screens/privacy/your_data_screen_test.dart:516-532` | ✅ PASS |
| LMX-15 | Delete-all step 2 with "APAGAR" typed | `your_data_screen_test.dart:534-555`: `expect(_finalEnabled(tester), Tristate.isTrue)` (:546) | ✅ PASS |
| LMX-16 | Visitor: audio released, playing, with lyrics | `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:577-589`: 'Silenciar' on screen (:570-572) | ⚠️ The matrix passes, but the page title (song name, `state.title`) is not checked (LMX-20) |
| LMX-17 | Visitor with no song | `visitor_room_screen_test.dart:591-597`: title 'Sala de Marina' not cut | ✅ PASS |
| LMX-18 | Visitor with the load-failure banner | `visitor_room_screen_test.dart:599-605` | ⚠️ The matrix passes, but the page title is not checked (LMX-20) |
| LMX-19 | Name sheet, empty name, hint visible | `test/presentation/screens/room/display_name_sheet_test.dart:144-166`: hint `displayNameHint` not cut | ✅ PASS |
| LMX-20 | `expectTextNotCut` on the title and every footer label in each state | Present in every matrix test above | ⚠️ Partial: the title is missing in LMX-10, LMX-16 and LMX-18 |
| LMX-21 | Stop and record the user's decision when a fix would change UI_SPEC behavior | Assumptions table, two rows confirmed 2026-12-28; `docs/design/UI_SPEC.md` (footer pair rule), `docs/design/DESIGN_SYSTEM.md` §3 (title ceilings) | ✅ PASS. Note: the ConfirmSheet 1.6× ceiling has no user decision row. It follows the existing UI_SPEC rule "títulos até 1,6×", so it is not a behavior change. |
| LMX-22 | No ComingSoonScreen class, file, test or string | `grep -rn "ComingSoon\|comingSoon" lib test` finds nothing; keys removed from `lib/l10n/app_pt.arb` | ✅ PASS |
| LMX-23 | Analyze clean and the full suite passes | Scratch worktree at HEAD: `flutter analyze` "No issues found!"; `flutter test` 3296 passed | ✅ PASS (the format gate fails separately, see Gate Check) |
| LMX-24 | Loaded screens use `settle: true` | onboarding :388, song_detail :1299/:1341, lyrics :615, solo :920/:938, history :372, import :474, privacy :520/:539, visitor :563 | ✅ PASS |
| LMX-25 | At 320×640 and 200 %, the primary footer action is visible without scrolling | onboarding :400-402 (`primary.bottom <= size.height`), solo :926-928, visitor :570-572 | ⚠️ Spec-precision gap: the spec does not say which screens. The bottom edge is not asserted for Song detail ('Ensaiar só'), the Lyrics editor ('Salvar letra') or History. Those footers are pinned by `CantaeScaffold`. |

**Status**: ⚠️ All 26 requirements have evidence. LMX-20 is partial in 3 states, and LMX-25 has a spec-precision gap.

---

## Discrimination Sensor

Run in a temporary worktree at `D:/cantae_verify_wt` (HEAD af420ab), with `pub get` and `build_runner` run first. The worktree was removed afterwards. `git status --porcelain` of the real tree was empty before and after.

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M1 | `lib/presentation/widgets/footer_button_pair.dart:62` | `_fits` always true (never stacks) | footer_pair, onboarding (step 3), solo (LMX-07) | ✅ Killed by all 3 |
| M2 | `footer_button_pair.dart:91-92` | Stacked with the primary on top | footer_pair ("stacked, primary below") | ✅ Killed (the onboarding matrix alone does not catch it) |
| M3 | `footer_button_pair.dart:60` | `secondFlex` ignored (always 1:2) | footer_pair (mode 7), solo | ✅ Killed |
| M4 | `lib/presentation/widgets/empty_state.dart:58` | Title clamp removed | empty_state ("1.6x"), history LMX-10 | ✅ Killed by both |
| M5 | `lib/presentation/widgets/confirm_sheet.dart:126` | Title clamp removed | confirm_sheet ("1.6x"), privacy LMX-15 | ✅ Killed by both |
| M6 | `empty_state.dart:76,79` | Actions back to fixed height 54 | empty_state ("wrapped action labels"), import LMX-12 | ✅ Killed by both |
| M7 | `lib/presentation/screens/onboarding/onboarding_screen.dart:127` | Scroll `ValueKey(_step)` removed | onboarding step 3 | ✅ Killed |
| M8 | `lib/presentation/screens/package_import/package_import_screen.dart:88-90` | Refused state without `SliverFillRemaining` and scroll | import LMX-12: "320x640 scale 2.0 light: layout error: RenderFlex overflowed by 20 pixels" | ✅ Killed |
| M9 | `test/helpers/layout_matrix.dart:72-78` | `prepare` runs after the checks | layout_matrix_test ("checks the layout prepare reached") | ✅ Killed |

**Sensor depth**: expanded (9 mutations on shared widgets and the helper)
**Result**: 9 of 9 killed. ✅ PASS

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ `FooterButtonPair` is a custom RenderBox. It is justified because the stack-or-split choice must measure the min intrinsic widths of the children. It is used in 2 places. |
| Surgical changes | ✅ |
| No scope creep | ✅ |
| Matches patterns | ⚠️ `studio_screen_test.dart:202-203` is not formatted |
| Spec-anchored outcome check | ⚠️ LMX-20 partial (3 states) |
| Every test maps to a requirement | ✅ The new widget tests list their failure modes first (`footer_button_pair_test.dart:1-10`, per CLAUDE.md) |
| Guidelines followed: CLAUDE.md, AGENTS.md §3 and §6 (docs updated: COMPONENTS, DESIGN_SYSTEM, UI_SPEC) | ✅ |

---

## Edge Cases

- [x] LMX-24: loaded state checked with `settle: true`
- [~] LMX-25: asserted on Primeiro uso, Modo solo and Visitante only (see the gap above)

---

## Gate Check

- **Gate command**: `dart format --output=none --set-exit-if-changed . && flutter analyze && python scripts/check_layers.py && flutter test`
- **Result**: ❌ The format step fails: `Changed test/presentation/screens/studio/studio_screen_test.dart` (exit 1). Analyze: no issues. check_layers: OK. Tests: **3296 passed**, 0 failed, 0 skipped.
- **Test count before feature**: 3264 (tasks.md T1)
- **Test count after feature**: 3296 (+32: 3 coming-soon tests removed, 35 added)
- **Failures**: none in the tests.

---

## Fix Plans

### Fix 1 (Blocker): format the Studio test

- **Root cause**: commit 9939270 left `expect(find.widgetWithText(PrimaryButton, 'Importar áudio'),\n findsOneWidget);` in a layout `dart format` rewrites.
- **Fix task**: run `dart format test/presentation/screens/studio/studio_screen_test.dart` and commit as `style(test): ...`.
- **Done when**: `dart format --output=none --set-exit-if-changed .` exits 0.

### Fix 2 (Minor): titles missing from LMX-20

- Add `expectTextNotCut(tester, find.text('Ensaios'))` to the History empty matrix (`rehearsal_history_screen_test.dart:389`).
- Add `expectTextNotCut` on 'Ave Verum Corpus' to the Visitante LMX-16 and LMX-18 matrices (`visitor_room_screen_test.dart:577`, `:599`).

### Fix 3 (Minor, spec): LMX-25 scope

- Either list in the spec which screens LMX-25 applies to, or add the `bottom <= size.height` assertion for the primary footer action in Song detail, the Lyrics editor and History.

---

## Requirement Traceability Update

The verifier may write only this file, so the statuses in spec.md still read "Implementing", and its Coverage line ("0 mapped") is stale.

| Requirement | New Status |
| ----------- | ---------- |
| LMX-01..09, 11..15, 17, 19, 21..24, 26 | ✅ Verified |
| LMX-10, LMX-16, LMX-18, LMX-20 | ⚠️ Needs fix (title not checked) |
| LMX-25 | ⚠️ Spec-precision gap |

---

## Summary

**Overall**: ❌ Not Ready (format gate only)

**Spec-anchored check**: 26 of 26 requirements have evidence. LMX-20 is partial (3 states), and LMX-25 has one spec-precision gap.
**Sensor**: 9 of 9 mutations killed
**Gate**: 3296 passed; the format check fails

**What works**: all 20 states pass the 24-cell matrix. `FooterButtonPair`, the title ceilings, the EmptyState buttons, the import scroll and the `prepare` hook are each pinned by a test that kills its mutant.

**Next steps**: Fix 1 (blocks CI), then Fixes 2 and 3, then verify again.
