# Layout Matrix Coverage Validation

**Date**: 2026-12-28
**Spec**: `.specs/features/layout-matrix-coverage/spec.md`
**Diff range**: 3be50b7 (merge-base with `develop`)..a080b48 (HEAD), 29 commits. New in this iteration: c1046c6 (T18), a080b48 (T19).
**Verifier**: independent sub-agent (author ≠ verifier), iteration 3 of the fix→re-verify loop (the last one before escalating)

**Verdict**: FAIL

All gates pass: format, analyze, layer check, and 3301 tests. LMX-29 now holds on its own widget test. LMX-30 works in the one case its test covers, but two of its mutants survive (M9, M10). The tests do not pin the "Trecho recusado" path or the `ensureVisible` step. This is the third iteration, so the gaps go to the user, not to another loop.

### Iteration 1 (short)

FAIL, only because commit 9939270 broke `dart format`. f434577 fixed it. 8f4cf56 added the missing LMX-20 title checks (LMX-10, LMX-16, LMX-18).

### Iteration 2 (short)

PASS at c406423 for LMX-01..LMX-29. 3300 tests, 6 of 6 mutants killed. One note: M3 (`FooterButtonPair` max→min) was killed only by the solo matrix, not by the LMX-29 widget test. One spec-precision note on LMX-25 carries over.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1..T17, iteration 1 fixes | ✅ Done | Verified in iterations 1 and 2 |
| T18 | ⚠️ Partial | c1046c6: `_ErrorScroll` jumps the list to the top and calls `ensureVisible` on the banners. The test covers only the metronome error, at scale 1.0, where the jump alone is enough. |
| T19 | ✅ Done | a080b48: `CantaeTypography.pageTitleMaxScale` (`lib/presentation/theme/cantae_typography.dart:142`) used at `cantae_scaffold.dart:63` and `room_join_screen.dart:127`. No literal 1.375 is left in `lib/`. DESIGN_SYSTEM §3:146 lists it. The LMX-29 test checks the label is whole. |

---

## Spec-Anchored Acceptance Criteria (this iteration)

LMX-01..LMX-28 have the evidence recorded in iteration 2 (unchanged files, the whole suite passes). Re-checked here: LMX-29, LMX-30, and LMX-07/LMX-27 after T18 moved the solo body into `_ErrorScroll`.

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| LMX-07 | Solo ready passes the matrix | `test/presentation/screens/solo_player/solo_player_screen_test.dart:935-952`: title and footer labels not cut, `getRect('Tocar').bottom <= size.height` (:945). Passes at HEAD. | ✅ PASS |
| LMX-27 | Both solo banners: matrix passes, 'Pausar' fully on screen | `solo_player_screen_test.dart:954-1003`: both banner titles not cut (:985), `expectTextNotCut('Pausar')` and `getRect('Pausar').bottom <= size.height` (:998). Passes at HEAD. | ✅ PASS |
| LMX-29 | Side by side, both buttons have the same height, the taller one's | `test/presentation/widgets/footer_button_pair_test.dart:157-175`: same top (:169), `second.height == first.height` (:170), pair height (:171-172), and now `expectTextNotCut('Marcar início do loop')` (:174) pins "the taller one's". M3 below is killed by this file alone. | ✅ PASS |
| LMX-30 | A new solo error, raised with the list scrolled down, scrolls the list to its banner, which is visible | `solo_player_screen_test.dart:767-784`: 360×640, drag -3000, tap 'Metrônomo ♩ 72' (click fails), `expect(find.text('Metrônomo desligado').hitTestable(), findsOneWidget)` (:783). | ❌ GAP: the outcome is asserted for the metronome error only. The spec says "um erro novo do Modo solo", which includes "Trecho recusado". No test raises a loop error while scrolled down (M9 survives). The test also never reaches a case where the jump to the top leaves the banner off screen, so `ensureVisible` is unverified (M10 survives). |

**Status**: ❌ LMX-30 partly covered. LMX-29 gap from iteration 2 is closed.

---

## Discrimination Sensor

Run in a temporary worktree at `D:/tmp_cantae_flutter/v3wt` (detached at a080b48). `app_database.g.dart` was copied in and `pub get --offline` was run. Each mutant was reverted before the next. The worktree was removed with `git worktree remove --force`. `git status --porcelain` of the real tree was the same before and after (only the locally excluded `tool_lits.dart`, not touched).

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M7 | `lib/presentation/screens/solo_player/solo_player_screen.dart:464-468` | `jumpTo(0)` and the `ensureVisible` callback removed | solo_player_screen_test | ✅ Killed by "an error raised while scrolled down brings its banner in view" |
| M8 | `solo_player_screen.dart:464` | Only `ensureVisible`, no `jumpTo(0)` (lazy list: the banner is not built when far down) | solo_player_screen_test | ✅ Killed by the same test |
| M3' | `lib/presentation/widgets/footer_button_pair.dart:82` | `math.max` → `math.min` | footer_button_pair_test alone | ✅ Killed by "side by side, a wrapped label gives both the same height (mode 8, LMX-29)" |
| M11 | `lib/presentation/theme/cantae_typography.dart:142` | `pageTitleMaxScale` 1.375 → 2.0 | cantae_scaffold_test, room_join_screen_test | ✅ Killed by LAY-06 ("never grows past 44 px") and LAY-17 |
| M12 | `lib/presentation/screens/room_join/room_join_screen.dart:127` | The cap at that call site → 2.0 | room_join_screen_test | ✅ Killed by ABA-09 |
| M9 | `solo_player_screen.dart:461` | The loop-error half of `appeared` → `false` (a new "Trecho recusado" no longer scrolls) | solo_player_screen_test | ❌ Survived (39 of 39 pass) |
| M10 | `solo_player_screen.dart:465-468` | `ensureVisible` callback removed, `jumpTo(0)` kept | solo_player_screen_test | ❌ Survived (39 of 39 pass) |

**Sensor depth**: lightweight plus (7 mutations on the T18 and T19 code)
**Result**: 5 of 7 killed. ❌ FAIL

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ T19 removes two private copies of one constant. T18 adds one small state class. Whether `ensureVisible` is needed is not shown by any test (M10). |
| Surgical changes | ✅ The solo diff is mostly re-indentation from wrapping the `ListView`. The banners moved into `_ErrorBanners` unchanged. |
| No scope creep | ✅ |
| Matches patterns | ✅ Format is clean. UI_SPEC §6.12 updated in the same commit. |
| Spec-anchored outcome check | ❌ LMX-30 asserts one of its two error sources |
| Every test maps to a requirement | ✅ The new test is a tagged regression for the ui-reviewer finding (LMX-30) |
| Guidelines followed: CLAUDE.md (regression test red first), AGENTS.md §6 (UI_SPEC and DESIGN_SYSTEM updated) | ✅ |

---

## Edge Cases

- [x] LMX-24: the loaded state is checked with `settle: true`
- [~] LMX-25: unchanged spec-precision note from iteration 1 (screens not listed)
- [ ] LMX-30 with "Trecho recusado", and with a large font where the banner sits below the fold at offset 0: not tested

---

## Gate Check

- **Gate command**: `dart format --output=none --set-exit-if-changed lib test && flutter analyze && python3 scripts/check_layers.py && flutter test`
- **Result**: format exit 0 (524 files, 0 changed); analyze "No issues found", exit 0; check_layers OK, exit 0; `flutter test` **3301 passed**, 0 failed, 0 skipped
- **Test count before feature**: 3264
- **Test count after feature**: 3301 (+37; T18 added 1)
- **Failures**: none

---

## Fix Plans

### Fix 1: LMX-30 loop-error path untested (M9)

- **Root cause**: the regression test raises only the metronome error.
- **Fix task**: in `solo_player_screen_test.dart`, add a test that scrolls down, makes the loop refused (start = end, as the LMX-27 test does), and expects `find.text('Trecho recusado').hitTestable()` to find one widget. It must fail with M9 applied.
- **Priority**: Major

### Fix 2: `ensureVisible` not discriminated (M10)

- **Root cause**: at 360×640 and scale 1.0 the banner is on screen right after `jumpTo(0)`, so the second step never matters.
- **Fix task**: run the LMX-30 test (or a second one) at 320×640 and 200 %, ideally with both banners up, and assert the new banner is hit-testable. If it still passes with M10, the `ensureVisible` step is not needed and should be removed instead.
- **Priority**: Minor

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| LMX-01..28 | Verified | Verified (unchanged) |
| LMX-29 | Verified | ✅ Verified (now pinned by its own widget test) |
| LMX-30 | Implementing | ❌ Needs Fix |

---

## Summary

**Overall**: ❌ Not Ready (iteration 3 of 3: escalate to the user)

**Spec-anchored check**: 29 of 30 requirements fully covered. LMX-30 is covered for the metronome error only.
**Sensor**: 5 of 7 mutations killed (M9, M10 survive)
**Gate**: 3301 passed; format, analyze and layers are clean

**What works**: a new metronome error scrolls back to its banner. The solo matrices (LMX-07, LMX-27) still pass after the body moved into `_ErrorScroll`. The page title cap is one constant, and a test catches a change at either call site. The LMX-29 widget test now catches the max→min fault alone.

**Issues found**: Fix 1 (Major) and Fix 2 (Minor) above. Both are test-only; the code may already be right.

**Lessons recorded**: L-094 (one test per OR'ed trigger source), L-095 (test where the coarse step alone falls short).
