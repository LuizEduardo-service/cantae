# Layout Base Validation

**Date**: 2026-12-21
**Spec**: `.specs/features/layout-base/spec.md`
**Diff range**: `8452c02..ed1c875` (branch `feature/layout-base`)
**Verifier**: independent sub-agent (author ≠ verifier), iteration 2

**Verdict**: FAIL

The T12–T14 fixes work: M11, M16 and M18 are now killed, and every requirement has spec-anchored evidence. A new mutant (F1) survives. If you remove `androidTapTarget` from the matrix helper, all 1355 helper and presentation tests stay green. Paired with a 44 dp `NavPill` and a 44 dp `MuteSoloToggle`, that mutant also stays green (F1b). So the 48 dp part of LAY-11 for those two components rests on a helper clause that no test pins. This is a test-strength gap. No product defect was found.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T11 | ✅ Done | See iteration 1. Deviations are documented in `tasks.md:16,104,130`. |
| T12 | ✅ Done | `layout_matrix_test.dart:159-181`: a labeled-tap-target self-test. M10 is recorded as redundant (see the sensor section). |
| T13 | ✅ Done | `cantae_scaffold_test.dart:134-137` (LAY-03 adjacency), `:156` (LAY-02 keyboard edge), `:162-174` (LAY-04 with a 34 dp safe area), `:251-258` (LAY-06 at 1.3) |
| T14 | ✅ Done | Spec LAY-11 now lists only the tappable components. `StatusPill` stays in LAY-12. |

---

## Spec-Anchored Acceptance Criteria

| ID | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| LAY-01 | footer.bottom ≤ screen − keyboard | `test/presentation/widgets/cantae_scaffold_test.dart:132`: `expect(footer.bottom, lessThanOrEqualTo(screen.height - keyboard))` | ✅ PASS |
| LAY-02 | focused field fully between the top row and the footer, above the keyboard | `cantae_scaffold_test.dart:154-156`: `rect.top >= top.bottom`, `rect.bottom <= footer.top`, `rect.bottom <= screen.height - keyboard` (kills M16 alone) | ✅ PASS (generic scaffold; the Independent Test's Alinhar entradas screen is not used, ⚠️ note only) |
| LAY-03 | footer visible right above the keyboard | `cantae_scaffold_test.dart:134-138`: `footer.bottom == screen.height - keyboard - CantaeSpacing.safeBottom`; `find.text('Salvar atrasos').hitTestable()` findsOneWidget | ✅ PASS |
| LAY-04 | keyboard closed: footer back above the bottom safe area | `cantae_scaffold_test.dart:163,171-174`: view padding bottom 34; `footer.bottom == screen.height - safeArea - CantaeSpacing.safeBottom` (kills M18) | ✅ PASS |
| LAY-05 | title on its own line, full content width | `cantae_scaffold_test.dart:234-238`: `title.top >= left.bottom/right.bottom`; `paragraph.constraints.maxWidth == 320 - 2*space5`; header semantics at `:264-267` | ✅ PASS |
| LAY-06 | `titlePage`, effective ≤ 44 px at any scale | `cantae_scaffold_test.dart:247-248`: `fontSize == 32`, `textScaler.scale(32) <= 44` at 2.0; `:257` `closeTo(41.6)` at 1.3 | ✅ PASS |
| LAY-07 | 320×640 @2.0: "Biblioteca" on one line | `test/presentation/screens/library/library_screen_test.dart:192`: `expect(tester.getSize(title).height, oneLine.height)` | ✅ PASS (the test discards song-list overflows with `takeException()` at `:183`. The comment says they belong to the #14 redesign, which is out of scope here) |
| LAY-08 | "Importar" and avatar whole within 320 | `library_screen_test.dart:200-201`: `rect.left >= 0`, `rect.right <= 320`; scaffold `cantae_scaffold_test.dart:333-338` | ✅ PASS |
| LAY-09 | ≥ 600 dp: centered, max 600 | `cantae_scaffold_test.dart:389-400`: body/footer width `== maxContentWidth - 2*space5`, `left == 900 - right`, top-left and title at the centered edge | ✅ PASS |
| LAY-10 | token 48; DESIGN_SYSTEM says 48 | `lib/presentation/theme/cantae_spacing.dart:11` `minTouchTarget = 48`; `test/presentation/widgets/buttons_test.dart:199` (height 48); `docs/design/DESIGN_SYSTEM.md:157` | ✅ PASS |
| LAY-11 | the 7 tappables ≥ 48×48 (android + iOS) | matrix: `nav_pill_test.dart:189`, `buttons_test.dart:375,409`, `segmented_control_test.dart:229`, `search_field_test.dart:79`, `mute_solo_toggle_test.dart:123`. Direct size pins exist for TonalButton (`buttons_test.dart:199`) and SearchField (`search_field_test.dart:88-90`) | ⚠️ Holds today, but for `NavPill` and `MuteSoloToggle` the 48 dp only comes from the helper's `androidTapTarget`, which no test pins (F1b) |
| LAY-12 | at 2.0 / 320 dp: grow, no overflow, no cut text | `expectTextNotCut` (`test/helpers/layout_matrix.dart:99-111`) in each component matrix listed above, plus `status_pill_test.dart:162`, `voice_part_badge_test.dart:176` | ✅ PASS |
| LAY-13 | badge letter whole inside the badge at 2.0 | `voice_part_badge_test.dart:168-170`: `badge.contains(letter.topLeft/bottomRight)` | ✅ PASS |
| LAY-14 | 4 × 3 × 2 = 24 cells | `test/helpers/layout_matrix_test.dart:8-20` (exact lists), `:23-33` | ✅ PASS |
| LAY-15 | overflow fails naming size, scale and theme | `layout_matrix_test.dart:51-55`: `contains('320x640')`, `'scale 1.0'`, `'light'` | ✅ PASS |
| LAY-16 | helper checks androidTapTarget, iOSTapTarget, labeledTapTarget and textContrast in each cell | `layout_matrix.dart:78-87`. labeledTapTarget: `layout_matrix_test.dart:180` `contains('labeledTapTarget')` ✅. textContrast: `:202` ✅. The tap-target test at `:155-156` uses a 30 dp box, which iOS also rejects | ❌ GAP: no test pins `androidTapTarget` (F1 survives). iOSTapTarget is an accepted equivalent mutant (M10) |
| LAY-17 | scaffold and the LAY-11 components pass the matrix | `cantae_scaffold_test.dart:403-416`; the component matrices above | ✅ PASS |
| LAY-18 | no title → top row only | `cantae_scaffold_test.dart:288-291`: `body.top == max(left.bottom, right.bottom)` | ✅ PASS |
| LAY-19 | no footer + keyboard → body ends at the keyboard | `cantae_scaffold_test.dart:194`: `expect(body.bottom, screen.height - keyboard)` | ✅ PASS |
| LAY-20 | scale < 1.0 → no floor | `cantae_scaffold_test.dart:277`: `closeTo(25.6, 0.01)` at 0.8 | ✅ PASS |

**Status**: ❌ 1 gap (LAY-16 androidTapTarget clause, which also weakens LAY-11 for NavPill and MuteSoloToggle)

---

## Discrimination Sensor

Run in a temporary `git worktree` at `ed1c875` inside the session scratchpad. The ignored `*.g.dart` file was copied in, and the baseline run was green (30/30). Each mutant was reverted with `git checkout` in the scratch, and the worktree was removed with `git worktree remove --force`. The real tree's `git status --porcelain` was empty before and after (diffed, identical).

| # | File | Mutation | Tests run | Killed? |
| - | ---- | -------- | --------- | ------- |
| M10 | `test/helpers/layout_matrix.dart:80` | drop `iOSTapTarget` | `test/helpers`, `test/presentation/widgets` | ❌ Survived. **Accepted as equivalent.** Both guidelines are Flutter's `MinimumTapTargetGuideline` (48 vs 44 dp), and Android runs first, so any iOS failure is an Android failure first. This holds only while the Android clause stays (see F1) |
| M11 | `layout_matrix.dart:81` | drop `labeledTapTarget` | same | ✅ Killed (`layout_matrix_test.dart:180`) |
| M16 | `lib/presentation/widgets/cantae_scaffold.dart:46` | `resizeToAvoidBottomInset: false`, LAY-02 test alone | `--plain-name LAY-02` | ✅ Killed (`:156`) |
| M18 | `cantae_scaffold.dart:47` | `SafeArea(bottom: false, …)` | scaffold test | ✅ Killed (LAY-04, `:171`) |
| F1 | `layout_matrix.dart:79` | drop `androidTapTarget` | `test/helpers`, `test/presentation` (1355 tests) | ❌ **Survived** |
| F1b | F1 + `nav_pill.dart:22` `_height = 44` + `mute_solo_toggle.dart:39-40` 44×44 | double mutant: shows F1 hides a real LAY-11 regression | nav pill, mute/solo tests | ❌ **Survived** (17/17 green) |
| F2 | `cantae_scaffold.dart:116` | `WrapAlignment.spaceBetween` → `start` | scaffold test | ✅ Killed (LAY-08 "actions at the right end") |
| F3 | `cantae_scaffold.dart:68` | title `header: false` | scaffold test | ✅ Killed (`:264`) |
| F4 | `lib/presentation/widgets/segmented_control.dart:58` | stacks only when the label is > 2× its share | segmented test | ✅ Killed (segmented matrix) |
| F5 | `lib/presentation/widgets/buttons.dart:53` | PrimaryButton `minHeight: 40` | buttons test | ✅ Killed (buttons matrix) |
| F6 | `cantae_scaffold.dart:51` | `maxWidth: maxContentWidth + 40` | scaffold test | ✅ Killed (LAY-09) |

**Sensor depth**: expanded (re-ran 4 earlier mutants and added 7 new ones)
**Result**: 8 killed, 1 accepted as equivalent (M10), 2 survived (F1, F1b, same root cause). FAIL ❌

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical / no scope creep | ✅ (T12–T14 touch only tests and the spec) |
| Matches patterns | ✅ `flutter analyze`: No issues found |
| Spec-anchored outcome check | ⚠️ LAY-16 (androidTapTarget) |
| Every test maps to a requirement | ✅ LAY-xx tags in test names |
| Guidelines followed | `CLAUDE.md` Testing Rules, `AGENTS.md` §7 ✅ |

Carried over from iteration 1: `segmented_control.dart:130` has a literal `Color(0x14000000)`. It predates this diff.

---

## Edge Cases

- [x] LAY-18 no title: tested (`cantae_scaffold_test.dart:288`)
- [x] LAY-19 no footer with keyboard: tested (`:194`)
- [x] LAY-20 scale < 1.0: tested (`:277`)

---

## Gate Check

- **Command**: `flutter test` (full suite, real tree at `ed1c875`) + `flutter analyze`
- **Result**: `03:17 +2669: All tests passed!` on the first run, with no flaky failures. `flutter analyze`: No issues found.
- **Test count**: 2667 (iteration 1) → 2669 (+2: T12 labeled self-test, T13 LAY-06 at 1.3)
- **Skipped**: none

---

## Fix Plans

### Fix 1 (Minor): pin the androidTapTarget clause (LAY-16, LAY-11)
- **Root cause**: the only tap-target self-test (`layout_matrix_test.dart:131-157`) uses a 30×30 box. The iOS 44 dp check also rejects it, so removing the 48 dp Android check changes nothing. NavPill and MuteSoloToggle have no direct size pin.
- **Fix task**: in `test/helpers/layout_matrix_test.dart`, add a self-test with a labeled 46×46 tappable (it passes iOS 44 and fails Android 48). Assert that the failure contains `androidTapTarget`.
- **Done when**: F1 and F1b are killed. M10 stays recorded as equivalent.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| LAY-01–10, 12–15, 17–20 | ✅ Verified |
| LAY-11 | ⚠️ Verified (behavior holds; Fix 1 makes its guard real) |
| LAY-16 | ❌ Needs Fix (Fix 1) |

---

## Iteration History

| Iteration | Range | Verdict | Survivors | Fixes |
| --------- | ----- | ------- | --------- | ----- |
| 1 | `8452c02..0a9814b` | FAIL (tests only, no product bug) | M10, M11, M16, M18 of 18 | T12 (M11), T13 (M16, M18), T14 (LAY-11 text) |
| 2 | `8452c02..ed1c875` | FAIL (tests only, no product bug) | F1/F1b; M10 accepted as equivalent | Fix 1 above |

Iteration 3 is the last before escalating to the user.

---

## Summary

**Overall**: ❌ Not Ready (one test-strength gap, a one-test fix)
**Spec-anchored check**: 19/20 matched, 1 gap (LAY-16)
**Sensor**: 8 killed, 1 equivalent, 2 survived (one root cause)
**Gate**: 2669 passed, analyze clean
**Next steps**: Fix 1, then Verifier iteration 3.
