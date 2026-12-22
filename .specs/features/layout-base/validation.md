# Layout Base Validation

**Date**: 2026-12-21
**Spec**: `.specs/features/layout-base/spec.md`
**Diff range**: `8452c02..8aa8018` (branch `feature/layout-base`, 36 files, +2240 / −179)
**Verifier**: independent sub-agent (author ≠ verifier), iteration 3 (the last before escalation)

**Result**: PASS

**Verdict**: PASS (closed by the user on 2026-12-22 after the iteration cap; G3 fixed in T16, re-checked by the author)

**Closing note**: iteration 3 left one gap, G3. T16 (`da51980`) adds `test/helpers/layout_matrix_test.dart:119-139`: "Contralto" in a 40 dp box must fail `expectTextNotCut` with `contains('cut at the side')`. With the side clause of `test/helpers/layout_matrix.dart:106-110` removed, that test fails; with it, it passes. Full gate after T16: format ok, `flutter analyze` clean, `check_layers` OK, `flutter test` +2671 all passed. The user chose to accept this author re-check instead of a 4th Verifier round. The iteration 3 report below is kept as written.

T15 works. F1 and F1b are now killed by the 46 dp self-test (`test/helpers/layout_matrix_test.dart:159-185`), so LAY-16 and the 48 dp part of LAY-11 are now pinned. One fresh mutant (G3) survives. It removes the "cut at the side" check from `expectTextNotCut` (`test/helpers/layout_matrix.dart:106-110`), and all 369 helper and widget tests stay green. A probe proves the clause matters: with it, a word broken mid-word ("Contralto" in a 40 dp box) fails the check; without it, the check passes. `tasks.md:180` says this clause has a self-test, but only the bottom-cut clause has one (`layout_matrix_test.dart:100-117`). This is a test-strength gap in the LAY-12 guard ("sem texto cortado"). No product defect was found, and every component passes today.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T11 | ✅ Done | See iteration 1. Deviations are documented in `tasks.md:16,104,130`. |
| T12–T14 | ✅ Done | See iteration 2. |
| T15 | ✅ Done | `layout_matrix_test.dart:159-185`: a labeled 46×46 tappable must fail with `contains('androidTapTarget')` (`:184`). It kills F1 and F1b. |

---

## Spec-Anchored Acceptance Criteria

Unchanged code since iteration 2 apart from T15 (test only), so the iteration 2 evidence is reused. Spot-checked lines are marked (sc).

| ID | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| LAY-01 | footer.bottom ≤ screen − keyboard | `test/presentation/widgets/cantae_scaffold_test.dart:132`: `expect(footer.bottom, lessThanOrEqualTo(screen.height - keyboard))` | ✅ PASS |
| LAY-02 | focused field between the top row and the footer, above the keyboard | `cantae_scaffold_test.dart:154-156`: `rect.top >= top.bottom`, `rect.bottom <= footer.top`, `rect.bottom <= screen.height - keyboard` | ✅ PASS (generic scaffold, not the Alinhar entradas screen: note only) |
| LAY-03 | footer visible right above the keyboard | `cantae_scaffold_test.dart:134-138`: `footer.bottom == screen.height - keyboard - CantaeSpacing.safeBottom`; `find.text('Salvar atrasos').hitTestable()` findsOneWidget | ✅ PASS |
| LAY-04 | keyboard closed: footer back above the bottom safe area | `cantae_scaffold_test.dart:163,171-174`: `footer.bottom == screen.height - safeArea - CantaeSpacing.safeBottom` | ✅ PASS |
| LAY-05 | title on its own line, full content width | `cantae_scaffold_test.dart:234-238`; header semantics `:264-267` (F3 killed) | ✅ PASS |
| LAY-06 | `titlePage`, effective ≤ 44 px at any scale | `cantae_scaffold_test.dart:247-248`: `fontSize == 32`, `textScaler.scale(32) <= 44` at 2.0; `:257` `closeTo(41.6)` at 1.3. (sc) G2 (`_titleMaxScale` 1.375 → 1.5) killed, 2 failures | ✅ PASS |
| LAY-07 | 320×640 @2.0: "Biblioteca" on one line | `test/presentation/screens/library/library_screen_test.dart:192`: `expect(tester.getSize(title).height, oneLine.height)` | ✅ PASS (song-list overflows are discarded at `:183`; they belong to #14) |
| LAY-08 | "Importar" and avatar whole within 320 | `library_screen_test.dart:200-201`; `cantae_scaffold_test.dart:333-338`. (sc) G1 (right-only top row aligned to the start) killed | ✅ PASS |
| LAY-09 | ≥ 600 dp: centered, max 600 | `cantae_scaffold_test.dart:389-400` (F6 killed) | ✅ PASS |
| LAY-10 | token 48; DESIGN_SYSTEM says 48 | `lib/presentation/theme/cantae_spacing.dart:11` `minTouchTarget = 48`; `test/presentation/widgets/buttons_test.dart:199`; `docs/design/DESIGN_SYSTEM.md:157` | ✅ PASS |
| LAY-11 | the 7 tappables ≥ 48×48 | (sc) matrices: `nav_pill_test.dart:189`, `buttons_test.dart:375,409`, `segmented_control_test.dart:229`, `search_field_test.dart:79`, `mute_solo_toggle_test.dart:123`, each running `androidTapTarget` (`test/helpers/layout_matrix.dart:79`). That clause is pinned by `layout_matrix_test.dart:184` `expect(failure.toString(), contains('androidTapTarget'))`. A 44 dp `NavPill` alone fails `nav_pill_test.dart` (+9 −1), and a 44 dp `MuteSoloToggle` alone fails `mute_solo_toggle_test.dart` (+6 −1) | ✅ PASS |
| LAY-12 | at 2.0 / 320 dp: grow, no overflow, no cut text | `expectTextNotCut` (`layout_matrix.dart:99-111`) in each matrix above, plus `status_pill_test.dart:162`, `voice_part_badge_test.dart:176`. Bottom-cut clause pinned by `layout_matrix_test.dart:113-116` `throwsA(isA<TestFailure>())`. Side-cut clause (`layout_matrix.dart:106-110`) is pinned by nothing (G3 survives) | ⚠️ Holds today; the guard against a word broken mid-word is not proven (G3) |
| LAY-13 | badge letter whole inside the badge at 2.0 | `voice_part_badge_test.dart:168-170`: `badge.contains(letter.topLeft/bottomRight)`. (sc) G5 (badge side = `size`, not scaled) killed, 3 failures | ✅ PASS |
| LAY-14 | 4 × 3 × 2 = 24 cells | `test/helpers/layout_matrix_test.dart:8-33` | ✅ PASS |
| LAY-15 | overflow fails naming size, scale and theme | `layout_matrix_test.dart:51-55`: `contains('320x640')`, `'scale 1.0'`, `'light'`. (sc) G6 (drop the `takeException` layout-error check) killed | ✅ PASS |
| LAY-16 | helper checks androidTapTarget, iOSTapTarget, labeledTapTarget and textContrast in each cell | `layout_matrix.dart:78-87`. androidTapTarget: `layout_matrix_test.dart:184` `contains('androidTapTarget')` (46 dp box at `:169`). labeledTapTarget: `:208` `contains('labeledTapTarget')`. textContrast: `:211-230` `expect(failure, isA<TestFailure>())`. iOSTapTarget: accepted equivalent (M10) | ✅ PASS |
| LAY-17 | scaffold and the LAY-11 components pass the matrix | `cantae_scaffold_test.dart:403-416`; the component matrices above | ✅ PASS |
| LAY-18 | no title → top row only | `cantae_scaffold_test.dart:288-291` | ✅ PASS |
| LAY-19 | no footer + keyboard → body ends at the keyboard | `cantae_scaffold_test.dart:194` | ✅ PASS |
| LAY-20 | scale < 1.0 → no floor | `cantae_scaffold_test.dart:277`: `closeTo(25.6, 0.01)` at 0.8 | ✅ PASS |

**Status**: ⚠️ 19/20 fully proven; LAY-12 holds but its side-cut guard is unpinned (G3)

---

## Discrimination Sensor

Run in a temporary `git worktree` at `8aa8018` inside the session scratchpad. The ignored `app_database.g.dart` was copied in. Baseline was green (28/28 on helpers + nav pill + toggle). Each mutant was reverted with `git checkout` in the scratch, and the worktree was removed with `git worktree remove --force`. The real tree's `git status --porcelain` was empty before and after (diffed, identical).

| # | File | Mutation | Tests run | Killed? |
| - | ---- | -------- | --------- | ------- |
| F1 | `test/helpers/layout_matrix.dart:79` | drop `androidTapTarget` | `test/helpers`, `test/presentation/widgets` | ✅ Killed (+368 −1, `layout_matrix_test.dart:184`) |
| F1b | F1 + `nav_pill.dart:22` 44 dp + `mute_solo_toggle.dart` 44×44 | double mutant | helpers, nav pill, toggle | ✅ Killed (+27 −1) |
| G0 | `nav_pill.dart:22` 44 dp, helper intact | LAY-11 regression alone | `nav_pill_test.dart` | ✅ Killed (+9 −1) |
| G0b | `mute_solo_toggle.dart` 44×44, helper intact | LAY-11 regression alone | `mute_solo_toggle_test.dart` | ✅ Killed (+6 −1) |
| G1 | `lib/presentation/widgets/cantae_scaffold.dart:110` | right-only top row `centerEnd` → `centerStart` | scaffold test | ✅ Killed |
| G2 | `cantae_scaffold.dart:22` | `_titleMaxScale` 1.375 → 1.5 | scaffold test | ✅ Killed (2 failures) |
| G3 | `test/helpers/layout_matrix.dart:106-110` | drop the "text cut at the side" expect in `expectTextNotCut` | `test/helpers`, `test/presentation/widgets` | ❌ **Survived** (+369, all green) |
| G3-probe | scratch-only test: `Text('Contralto')` in a 40 dp `SizedBox`, no layout error | shows G3 is not equivalent | probe | intact helper: probe passes (check fails as it should); G3 helper: probe fails (check no longer catches the mid-word break) |
| G4 | `lib/presentation/widgets/search_field.dart:53` | drop `hintMaxLines: 3` | search field + library tests | ✅ Killed |
| G5 | `lib/presentation/widgets/voice_part_badge.dart:108` | badge side = `size` (no text scaling) | badge test | ✅ Killed (3 failures) |
| G6 | `test/helpers/layout_matrix.dart:67-70` | drop the `takeException` layout-error check | `test/helpers` | ✅ Killed |

**Sensor depth**: expanded (re-ran F1/F1b, added 8 fresh mutants across the scaffold, 3 components and the helper)
**Sensor outcome (iteration 3)**: 9 killed, 1 survived (G3). M10 stays accepted as equivalent. G3 later killed by T16

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical / no scope creep | ✅ (T15 adds one test and its task note) |
| Matches patterns | ✅ |
| Spec-anchored outcome check | ⚠️ LAY-12 side-cut clause (G3) |
| Every test maps to a requirement | ✅ LAY-xx tags in test names |
| Guidelines followed | `CLAUDE.md` Testing Rules, `AGENTS.md` §7 ✅ |

Carried over: `segmented_control.dart:130` has a literal `Color(0x14000000)`. It predates this diff. `tasks.md:180` claims both `expectTextNotCut` clauses have self-tests; only the bottom-cut one does.

---

## Edge Cases

- [x] LAY-18 no title: tested (`cantae_scaffold_test.dart:288`)
- [x] LAY-19 no footer with keyboard: tested (`:194`)
- [x] LAY-20 scale < 1.0: tested (`:277`)

---

## Gate Check

- **Command**: `flutter test` (full suite, real tree at `8aa8018`)
- **Result**: `03:37 +2670: All tests passed!` on the first run, no flaky failures
- **Test count**: 2669 (iteration 2) → 2670 (+1: T15 self-test)
- **Skipped**: none
- `flutter analyze` was not re-run (T15 is a test-only change that compiled and ran in the suite)

---

## Fix Plans

### Fix 1 (Minor): pin the side-cut clause of `expectTextNotCut` (LAY-12)
- **Root cause**: the only failing self-test for `expectTextNotCut` (`layout_matrix_test.dart:100-117`) clips text by height. Nothing exercises the "longest word vs width" clause (`layout_matrix.dart:106-110`).
- **Fix task**: in `test/helpers/layout_matrix_test.dart`, add a self-test with `Text('Contralto')` in a `SizedBox(width: 40)` (no layout error, the word breaks mid-word). Assert `expectTextNotCut` throws a `TestFailure` whose message contains `cut at the side`. Making the bottom-cut test assert `cut at the bottom` would make each clause's test specific.
- **Done when**: G3 is killed.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| LAY-01–11, 13–20 | ✅ Verified |
| LAY-12 | ⚠️ Verified behavior; guard needs Fix 1 |

---

## Iteration History

| Iteration | Range | Verdict | Survivors | Fixes |
| --------- | ----- | ------- | --------- | ----- |
| 1 | `8452c02..0a9814b` | FAIL (tests only, no product bug) | M10, M11, M16, M18 of 18 | T12 (M11), T13 (M16, M18), T14 (LAY-11 text) |
| 2 | `8452c02..ed1c875` | FAIL (tests only, no product bug) | F1/F1b; M10 accepted as equivalent | T15 (F1) |
| 3 | `8452c02..8aa8018` | FAIL (tests only, no product bug) | G3 (new, helper side-cut clause); F1/F1b killed | Fix 1 above. Iteration cap reached: escalate to the user |
| close | `8452c02..da51980` | PASS (user accepted author re-check) | none; G3 killed by T16 | none |

---

## Summary

**Overall**: ❌ Not Ready (one test-strength gap, a one-test fix; no product defect)
**Spec-anchored check**: 19/20 fully proven, LAY-12 guard partially unpinned
**Sensor**: 9 killed, 1 survived (G3), 1 equivalent (M10)
**Gate**: 2670 passed
**Next steps**: escalate to the user (third iteration). Fix 1 is a single self-test; the user can accept it with a short author re-check instead of a fourth Verifier round.
