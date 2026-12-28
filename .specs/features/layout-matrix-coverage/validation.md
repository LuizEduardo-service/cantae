# Layout Matrix Coverage Validation

**Date**: 2026-12-28
**Spec**: `.specs/features/layout-matrix-coverage/spec.md`
**Diff range**: 3be50b7 (merge-base with `develop`)..c406423 (HEAD), 26 commits
**Verifier**: independent sub-agent (author ≠ verifier), iteration 2 of the fix→re-verify loop

**Verdict**: PASS

All gates pass: format, analyze, layer check, and 3300 tests. All 6 mutants are killed. All 29 requirements have `file:line` evidence. One spec-precision note carries over from iteration 1 (LMX-25). It does not block.

### Iteration 1 (short)

FAIL, only because commit 9939270 broke `dart format`. Commit f434577 fixed it. Commit 8f4cf56 added the missing title checks for LMX-10, LMX-16 and LMX-18 (LMX-20). Phase 4 (T14 to T17, from a ui-reviewer pass) came after and is checked here for the first time.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | `grep -r ComingSoon lib test` finds nothing |
| T12, T13 | ✅ Done | `prepare` hook, `FooterButtonPair` |
| T2..T11 | ✅ Done | One matrix test per spec state |
| T14 | ✅ Done | 9a86ccb: the solo banners moved to the scroll area, UI_SPEC §6.12 updated |
| T15 | ✅ Done | 4d0959e: `FooterButtonPair` gives both buttons one height when side by side |
| T16 | ✅ Done | e9c1048: Studio empty and missing-source states in the matrix |
| T17 | ✅ Done | c406423: `CantaeTypography.titleMaxScale` used by EmptyState, ConfirmSheet and SongChoiceSheet. No literal 1.6 cap is left in widgets. |
| Iteration 1 fixes | ✅ Done | f434577 (format), 8f4cf56 (LMX-20 titles) |

---

## Spec-Anchored Acceptance Criteria

Every matrix test calls `expectLayoutMatrix` (`test/helpers/layout_matrix.dart:46`). It covers 24 cells. A cell fails on a layout exception or on a failed `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget` or `textContrast` check. "Passes the full matrix" is the outcome the spec defines. All of these tests pass at HEAD.

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| LMX-01 | Primeiro uso, steps 1 to 3, pass the matrix | `test/presentation/screens/onboarding/onboarding_screen_test.dart:377`: one test per step, `expectTextNotCut` on the title and the footer labels | ✅ PASS |
| LMX-02 | Complete song with a custom naipe and the pending-cut banner | `test/presentation/screens/song_detail/song_detail_screen_test.dart:1274-1318`: `'Incompleta'` findsNothing, the banner and 'Solista' are not cut | ✅ PASS |
| LMX-03 | Incomplete song | `song_detail_screen_test.dart:1320-1346`: `'Incompleta'` findsOneWidget | ✅ PASS |
| LMX-04 | Editor with marked lines | `test/presentation/screens/lyrics_editor/lyrics_editor_screen_test.dart:629` | ✅ PASS |
| LMX-05 | Editor with no lines | `lyrics_editor_screen_test.dart:633-639` | ✅ PASS |
| LMX-06 | Editor with the save-error banner | `lyrics_editor_screen_test.dart:641-651` | ✅ PASS |
| LMX-26 | Marking while playing (Marcar agora, Pausar, Salvar letra) | `lyrics_editor_screen_test.dart:653-659` | ✅ PASS |
| LMX-07 | Solo ready, with tracks and lyrics | `test/presentation/screens/solo_player/solo_player_screen_test.dart:916-931`: title and 3 footer labels not cut, 'Tocar' bottom ≤ screen height | ✅ PASS |
| LMX-08 | Solo read error | `solo_player_screen_test.dart:986` | ✅ PASS |
| LMX-09 | History with rehearsals | `test/presentation/screens/history/rehearsal_history_screen_test.dart:380` | ✅ PASS |
| LMX-10 | History empty | `rehearsal_history_screen_test.dart:389-395`: 'Ensaios', the EmptyState title and 'Ensaiar agora' not cut | ✅ PASS (fixed in 8f4cf56) |
| LMX-11 | History read error | `rehearsal_history_screen_test.dart:397-401` | ✅ PASS |
| LMX-12 | Import, invalid package | `test/presentation/screens/package_import/package_import_screen_test.dart:462` | ✅ PASS |
| LMX-13 | Conflict sheet with "Substituir a minha" chosen | `test/presentation/screens/package_import/package_conflict_sheet_test.dart:328` | ✅ PASS |
| LMX-14 | Seus dados with storage computed | `test/presentation/screens/privacy/your_data_screen_test.dart:516` | ✅ PASS |
| LMX-15 | Delete-all step 2 with "APAGAR" typed | `your_data_screen_test.dart:534`: the final button is enabled | ✅ PASS |
| LMX-16 | Visitor: audio released, playing, with lyrics | `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:577-589`: 'Ave Verum Corpus', 'Áudio liberado', 'Silenciar' not cut, and 'Silenciar' on screen | ✅ PASS (fixed in 8f4cf56) |
| LMX-17 | Visitor with no song | `visitor_room_screen_test.dart:591-597` | ✅ PASS |
| LMX-18 | Visitor with the load-failure banner | `visitor_room_screen_test.dart:599-609`: 'Ave Verum Corpus' and the banner not cut | ✅ PASS (fixed in 8f4cf56) |
| LMX-19 | Name sheet, empty name, hint visible | `test/presentation/screens/room/display_name_sheet_test.dart:144` | ✅ PASS |
| LMX-20 | `expectTextNotCut` on the title and every footer label in each state | In every matrix test above, including LMX-27 (`solo_player_screen_test.dart:978`) and LMX-28 (`studio_screen_test.dart:671-672`) | ✅ PASS |
| LMX-21 | Stop and record the user's decision when a fix changes UI_SPEC behavior | Assumptions table in spec.md, 4 rows confirmed 2026-12-28 (footer pair, EmptyState cap, solo banners, ConfirmSheet cap). `docs/design/UI_SPEC.md` §6.12 places the banners in the content. | ✅ PASS |
| LMX-22 | No ComingSoonScreen class, file, test or string | `grep -rn "ComingSoon\|comingSoon" lib test` finds nothing | ✅ PASS |
| LMX-23 | Analyze clean and the full suite passes | `flutter analyze`: no issues. `flutter test`: 3300 passed. | ✅ PASS |
| LMX-24 | Loaded screens use `settle: true` | All screen matrices, including solo LMX-27 and studio LMX-28 | ✅ PASS |
| LMX-25 | At 320×640 and 200 %, the primary footer action is visible without scrolling | Asserted on onboarding, solo LMX-07 ('Tocar', `solo_player_screen_test.dart:926-928`), solo LMX-27 ('Pausar', `:979-981`) and visitor ('Silenciar') | ⚠️ Spec-precision note (from iteration 1): the spec does not say which screens. Song detail, Lyrics editor and History rely on the pinned `CantaeScaffold` footer and have no bottom-edge assertion. Not a blocker. |
| LMX-27 | Both solo banners shown: the matrix passes and 'Pausar' stays fully on screen | `solo_player_screen_test.dart:935-984`: a refused loop (start = end) and a failing click builder show both banners. `expectTextNotCut(tester, find.text('Pausar'))` (:978), `getRect('Pausar').bottom <= combination.size.height` (:979-981) | ✅ PASS |
| LMX-28 | Studio empty and source missing pass the matrix | `test/presentation/screens/studio/studio_screen_test.dart:643-676`: both states, title and action not cut (:671-672) | ✅ PASS |
| LMX-29 | Side by side, both buttons have the same height, the taller one's | `test/presentation/widgets/footer_button_pair_test.dart:157-174`: same top (:169), `second.height == first.height` (:170), pair height == button height (:171-172). The "taller one's" part is pinned by the solo LMX-07 matrix (`expectTextNotCut` on 'Marcar início do loop', `solo_player_screen_test.dart:922-924`), see M3. | ✅ PASS (see note under the sensor) |

**Status**: ✅ All 29 requirements are covered. One spec-precision note (LMX-25) carries over.

---

## Discrimination Sensor

Run in a temporary worktree at `D:/tmp_cantae_flutter/v2wt` (detached at c406423). Before the run, `app_database.g.dart` was copied in and `pub get --offline` was run. The worktree was removed afterwards with `git worktree remove --force`. `git status --porcelain` of the real tree was empty before and after. The locally excluded `tool_lits.dart` was not touched.

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M1 | `lib/presentation/screens/solo_player/solo_player_screen.dart` | Banners back in the fixed footer (the file reverted to 9a86ccb^) | solo LMX-27 | ✅ Killed: "320x640 scale 2.0 light: layout error: A RenderFlex overflowed by 73 pixels on the bottom" |
| M2 | `lib/presentation/widgets/footer_button_pair.dart:80-91` | Side by side, re-centered instead of equal height (the file reverted to 4d0959e^) | footer_button_pair_test (mode 8, LMX-29) | ✅ Killed |
| M3 | `footer_button_pair.dart:82` | `math.max` → `math.min`, so both buttons get the shorter height | footer_button_pair_test; solo LMX-07 | ✅ Killed by solo LMX-07 ("320x640 scale 1.0 light", text cut). The footer_button_pair_test file alone lets it survive. |
| M4 | `lib/presentation/widgets/empty_state.dart:55` | Title cap raised to 2.0 | empty_state_test; history LMX-10; studio LMX-28 | ✅ Killed by all 3 |
| M5 | `lib/presentation/widgets/confirm_sheet.dart:126` | Title cap removed (`double.infinity`) | confirm_sheet_test; privacy LMX-15 | ✅ Killed by both |
| M6 | `lib/presentation/screens/room_create/song_choice_sheet.dart:88` | Title cap removed (`double.infinity`) | song_choice_sheet_test | ✅ Killed |

**Sensor depth**: lightweight plus (6 mutations on the Phase 4 code)
**Result**: 6 of 6 killed. ✅ PASS

**Note on M3 (minor, not a gap)**: the LMX-29 widget test checks that the two heights are equal. It does not check that they equal the taller one's. The solo matrix catches the fault, so the behavior is pinned. Adding `expectTextNotCut(tester, find.text('Marcar início do loop'))` to `footer_button_pair_test.dart:157` would make the widget test catch it alone.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ T15 re-lays out the children only when their heights differ. T17 replaces three copies of 1.6 with one constant. |
| Surgical changes | ✅ |
| No scope creep | ✅ T17 also caught a third, unregistered 1.6 copy in SongChoiceSheet. It is now listed in DESIGN_SYSTEM §3. |
| Matches patterns | ✅ Solo banners follow the Tela do Cantor layout. Format is clean. |
| Spec-anchored outcome check | ✅ (LMX-25 note) |
| Every test maps to a requirement | ✅ The new tests are tagged LMX-27, LMX-28 and LMX-29. The footer pair test adds failure mode 8 to its list first, as CLAUDE.md asks. |
| Guidelines followed: CLAUDE.md, AGENTS.md §3 and §6 (UI_SPEC, COMPONENTS, DESIGN_SYSTEM and UI_GUIDELINES updated in the same commits) | ✅ |

---

## Edge Cases

- [x] LMX-24: the loaded state is checked with `settle: true`
- [~] LMX-25: asserted on Primeiro uso, Modo solo (Tocar, Pausar) and Visitante. The other screens rely on the pinned footer.

---

## Gate Check

- **Gate command**: `dart format --output=none --set-exit-if-changed lib test && flutter analyze && python3 scripts/check_layers.py && flutter test`
- **Result**: format exit 0; analyze "No issues found", exit 0; check_layers exit 0; `flutter test` **3300 passed**, 0 failed, 0 skipped (exit 0)
- **Test count before feature**: 3264 (tasks.md T1)
- **Test count after feature**: 3300 (+36: 3 coming-soon tests removed, 39 added. Phase 4 added 4: LMX-27, LMX-29 and 2 for LMX-28.)
- **Failures**: none

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| LMX-01..24, LMX-26..29 | Implementing | ✅ Verified |
| LMX-25 | Implementing | ✅ Verified (with the spec-precision note) |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 29 of 29 requirements have evidence. One spec-precision note (LMX-25) carries over from iteration 1, and its lesson is already recorded.
**Sensor**: 6 of 6 mutations killed
**Gate**: 3300 passed; format, analyze and layers are clean

**What works**: all 25 matrix states pass the 24 cells. The solo banners no longer push 'Pausar' off screen. The side-by-side footer buttons share one height. The three 1.6× title caps share one constant, and a test catches each cap if it is removed.

**Optional follow-ups**: list the LMX-25 screens in the spec. Add `expectTextNotCut` to the LMX-29 widget test.
