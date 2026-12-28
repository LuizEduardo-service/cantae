# Layout Matrix Coverage Validation

**Date**: 2026-12-28
**Spec**: `.specs/features/layout-matrix-coverage/spec.md`
**Diff range**: 3be50b7 (merge-base with `develop`)..10a0f64 (HEAD). New in this iteration: 10a0f64 (T20).
**Verifier**: independent sub-agent (author ≠ verifier), iteration 4 of the fix→re-verify loop (one extra iteration approved by the user on 2026-12-28)

**Verdict**: PASS

All gates pass: format, analyze, layer check, and 3304 tests. LMX-30 now has a test for each error source at 360×640 / 1.0 and 320×640 / 2.0. Every mutant on the `_ErrorScroll` trigger and jump is killed. The one survivor (M15, the `hasClients` guard removed) is an equivalent mutant.

### Iteration 1 (short)

FAIL, only because commit 9939270 broke `dart format`. f434577 fixed it. 8f4cf56 added the missing LMX-20 title checks (LMX-10, LMX-16, LMX-18).

### Iteration 2 (short)

PASS at c406423 for LMX-01..LMX-29. 3300 tests, 6 of 6 mutants killed. One spec-precision note on LMX-25 carries over.

### Iteration 3 (short)

FAIL at a080b48 on LMX-30 only. The test raised the metronome error at 360/1.0 only. M9 (loop half of the trigger dropped) and M10 (`ensureVisible` dropped) survived. LMX-29 was closed (own widget test, M3' killed). 3301 tests. Lessons L-094, L-095.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1..T19 | ✅ Done | Verified in iterations 1 to 3 |
| T20 | ✅ Done | 10a0f64: LMX-30 tests both banners at two sizes and scales. The `ensureVisible` post-frame step and its `GlobalKey` were removed, since M10 survived even at 320/200 %. The class doc (`solo_player_screen.dart:438-440`) says why. |

---

## Spec-Anchored Acceptance Criteria (this iteration)

LMX-01..LMX-26, LMX-28, LMX-29 keep the evidence from iterations 2 and 3 (their files did not change in 10a0f64, and the whole suite passes). Re-checked here: LMX-30, and LMX-07/LMX-27 because the solo body changed again.

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| LMX-07 | Solo ready passes the matrix | `test/presentation/screens/solo_player/solo_player_screen_test.dart:916-931`: `expectTextNotCut` on the title (:922) and the footer labels (:924), `getRect('Tocar').bottom` within the screen (:926). Passes at HEAD. | ✅ PASS |
| LMX-27 | Both solo banners: matrix passes, 'Pausar' fully on screen | `solo_player_screen_test.dart:935-983`: `expectTextNotCut(find.text('Pausar'))` (:978) and `getRect('Pausar').bottom` within the screen (:979). Passes at HEAD. | ✅ PASS |
| LMX-30 | A new solo error, raised with the list scrolled down, scrolls the list to its banner, which is visible | `solo_player_screen_test.dart:986-1023`: four tests, {360×640 / 1.0, 320×640 / 2.0} × {"Trecho recusado" (loop start = end, :1008-1011 and the tap on "Marcar fim do loop" at :1016-1017), "Metrônomo desligado" (click fails)}. Each drags -3000, raises the error from the footer, then `expect(find.text(banner).hitTestable(), findsOneWidget)` (:1020). Geist fonts loaded by the group's `setUpAll(loadGeistFonts)` (:901). | ✅ PASS |

**Status**: ✅ All 30 requirements covered. The LMX-25 spec-precision note from iteration 1 stays.

---

## Discrimination Sensor

Run in a temporary worktree at `D:/tmp_cantae_flutter/v4wt` (detached at 10a0f64). `app_database.g.dart` was copied in and `pub get --offline` was run. Baseline: `solo_player_screen_test.dart` 42 of 42 pass. Each mutant was reverted before the next. The worktree was removed with `git worktree remove --force`. `git status --porcelain` of the real tree was empty before and after (the locally excluded `tool_lits.dart` was not touched).

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M9 | `lib/presentation/screens/solo_player/solo_player_screen.dart:458` | Loop-error half of `appeared` → `false` | solo_player_screen_test | ✅ Killed (2 failures: "Trecho recusado" at 360/1.0 and 320/2.0) |
| M13 | `solo_player_screen.dart:459` | Metronome half of `appeared` → `false` | solo_player_screen_test | ✅ Killed (2 failures: "Metrônomo desligado" at both scales) |
| M14 | `solo_player_screen.dart:461` | `_controller.jumpTo(0)` removed | solo_player_screen_test | ✅ Killed (all 4 LMX-30 tests fail) |
| M15 | `solo_player_screen.dart:460` | `\|\| !_controller.hasClients` removed | solo_player_screen_test | ⚪ Survived, equivalent: the builder always attaches the controller to the `ListView`, so it has a client by the time `didUpdateWidget` runs. The guard only protects against a crash that cannot happen here. Not a test gap. |

**Sensor depth**: lightweight (4 mutations on the T20 code)
**Result**: 3 of 3 non-equivalent mutants killed. ✅ PASS

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ T20 deletes the untested `ensureVisible` step and its key instead of keeping dead weight |
| Surgical changes | ✅ Only `_ErrorScroll`, `_ErrorBanners` (key param dropped) and the LMX-30 test changed |
| No scope creep | ✅ |
| Matches patterns | ✅ Format clean. The test uses the file's `_open` / `_tapText` helpers and the group's Geist setup |
| Spec-anchored outcome check | ✅ LMX-30 asserts "banner visible" (hit-testable) for both sources |
| Every test maps to a requirement | ✅ The four tests are tagged LMX-30; the old single test was replaced, not kept alongside |
| Guidelines followed: CLAUDE.md, AGENTS.md §6 | ✅ |

---

## Edge Cases

- [x] LMX-24: the loaded state is checked with `settle: true`
- [~] LMX-25: unchanged spec-precision note from iteration 1 (screens not listed)
- [x] LMX-30 with "Trecho recusado", and at 320 dp / 200 %: tested
- [~] Recorded in T20, not tested: a repeated loop refusal while its banner is already open and scrolled away does not jump (the state does not change). Outside LMX-30, which speaks of a new error.

---

## Gate Check

- **Gate command**: `dart format --output=none --set-exit-if-changed lib test && flutter analyze && python3 scripts/check_layers.py && flutter test`
- **Result**: format exit 0 (524 files, 0 changed); analyze "No issues found!", exit 0; check_layers OK, exit 0; `flutter test` **3304 passed**, 0 failed, 0 skipped (exit 0)
- **Test count before feature**: 3264
- **Test count after feature**: 3304 (+40; T20 replaced 1 test with 4)
- **Failures**: none

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| LMX-01..29 | Verified | Verified (unchanged) |
| LMX-30 | Needs Fix | ✅ Verified |

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 30 of 30 requirements covered (LMX-25 spec-precision note carries over)
**Sensor**: 3 of 3 non-equivalent mutations killed (M15 equivalent)
**Gate**: 3304 passed; format, analyze and layers are clean

**What works**: a new error from either source jumps the list back to its banner, at 360/1.0 and 320/200 %. The solo matrices (LMX-07, LMX-27) still pass.

**Lessons recorded**: none (no new grounded failure)
