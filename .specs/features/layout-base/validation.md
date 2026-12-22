# Layout Base Validation

**Date**: 2026-12-21
**Spec**: `.specs/features/layout-base/spec.md`
**Diff range**: `8452c02..0a9814b` (branch `feature/layout-base`, 12 commits)
**Verifier**: independent sub-agent (author ≠ verifier)

**Verdict**: FAIL

Behavior is implemented and all tests pass, but the discrimination sensor left 3 surviving mutants (2 in the matrix helper's LAY-16 checks, 1 in LAY-04's safe-area clause), and the LAY-02 test does not detect a missing keyboard resize on its own. These are test-strength gaps. No product defect was found.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T11 | ✅ Done | One commit per task in the range. Deviations are documented in `tasks.md`: `RoomPersonRow` and `StatusPill` are out of LAY-11 (scope note at line 16), the top row uses a `Wrap`, `title` is a `String`, and `SegmentedControl` stacks its options. |

---

## Spec-Anchored Acceptance Criteria

| ID | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| LAY-01 | footer.bottom ≤ screen − keyboard | `test/presentation/widgets/cantae_scaffold_test.dart:132`: `expect(footer.bottom, lessThanOrEqualTo(screen.height - keyboard))` | ✅ PASS |
| LAY-01 (content clause) | content above keyboard | `cantae_scaffold_test.dart:182`: `expect(body.bottom, screen.height - keyboard)` (no-footer case); with a footer, the content is implied by the footer's position | ✅ PASS |
| LAY-02 | focused field fully in the visible area between the top row and the footer | `cantae_scaffold_test.dart:149-150`: `rect.top >= top.bottom`, `rect.bottom <= footer.top` | ⚠️ Weak: passes even without the keyboard resize (M16). There is no `rect.bottom <= screen - keyboard`. The spec's Independent Test (Alinhar entradas, "Testar trecho") is run on a generic scaffold instead of that screen. |
| LAY-03 | footer visible just above the keyboard | `cantae_scaffold_test.dart:132-133`: bound + `find.text('Salvar atrasos').hitTestable()` | ✅ PASS (does not assert "logo acima", i.e. adjacent; ⚠️ spec-precision) |
| LAY-04 | after closing, footer back above the bottom safe area | `cantae_scaffold_test.dart:162`: `expect(footer.bottom, screen.height - CantaeSpacing.safeBottom)` | ⚠️ Partial: the test view has 0 bottom padding, so the safe-area clause is never exercised (M18 survives) |
| LAY-05 | title on its own line below the top row, full content width | `cantae_scaffold_test.dart:222-223`: `title.top >= left.bottom / right.bottom`; `:226`: `paragraph.constraints.maxWidth == 320 - 2*space5`; header semantics `:245` | ✅ PASS |
| LAY-06 | `titlePage`, effective size ≤ 44 px at any scale | `cantae_scaffold_test.dart:235-236`: `fontSize == 32`, `textScaler.scale(32) <= 44` (at 2.0 only) | ✅ PASS (asserted at scale 2.0 only; the ceiling is monotonic, so this is acceptable) |
| LAY-07 | 320×640 @2.0: "Biblioteca" on one line | `test/presentation/screens/library/library_screen_test.dart:192`: `expect(tester.getSize(title).height, oneLine.height)` with real Geist fonts | ✅ PASS |
| LAY-08 | "Importar" and avatar whole within 320 | `library_screen_test.dart:200-201`: `rect.left >= 0`, `rect.right <= 320` for each; scaffold `cantae_scaffold_test.dart:311-317` | ✅ PASS |
| LAY-09 | ≥ 600 dp: top, title, content and footer centered, max 600 | `cantae_scaffold_test.dart:369-373` (body/footer width == 600 − 2·space5, centered); `:376-379` (top-left and title start at the centered edge) | ✅ PASS (checked at 900 dp; the 600 dp cell is covered by the matrix) |
| LAY-10 | token = 48; DESIGN_SYSTEM records 48 | `lib/presentation/theme/cantae_spacing.dart:11` `minTouchTarget = 48`; `test/presentation/widgets/buttons_test.dart:205` `height == 48`; `docs/design/DESIGN_SYSTEM.md:157` | ✅ PASS (the doc clause is checked by reading the doc; no test) |
| LAY-11 | each listed tappable ≥ 48×48 (android+iOS tap target) | matrix (`androidTapTarget` and `iOSTapTarget` in each cell): NavPill `nav_pill_test.dart:189`; Primary/Secondary/Tonal `buttons_test.dart:375,409`; SegmentedControl `segmented_control_test.dart:229`; SearchField `search_field_test.dart:79` (+`:88-90` height ≥ 48); MuteSoloToggle `mute_solo_toggle_test.dart:123`. StatusPill and RoomPersonRow are excluded by the scope note (`tasks.md:16`). | ✅ PASS (spec deviation documented, not reflected in spec.md text) |
| LAY-12 | at 2.0 / 320 dp, grow in height, no overflow, text not cut | `expectTextNotCut` in the matrix `verify` (`test/helpers/layout_matrix.dart:99-111`) for each component: `buttons_test.dart:375,409`, `nav_pill_test.dart:189`, `segmented_control_test.dart:229`, `search_field_test.dart:79`, `status_pill_test.dart:162`, `mute_solo_toggle_test.dart:123`, `voice_part_badge_test.dart:176` | ✅ PASS |
| LAY-13 | badge letter whole inside the badge at 2.0 | `voice_part_badge_test.dart:168-170`: `badge.contains(letter.topLeft/bottomRight)`, `expectTextNotCut`; growth `:159-160` | ✅ PASS |
| LAY-14 | 4 sizes × 3 scales × 2 themes = 24 | `test/helpers/layout_matrix_test.dart:9-20` (exact lists, 24 unique); `:33` 24 cells run; `:75-76` size and scale applied | ✅ PASS |
| LAY-15 | overflow → fail naming size, scale, theme | `layout_matrix_test.dart:51-55`: `contains('320x640')`, `contains('scale 1.0')`, `contains('light')` | ✅ PASS |
| LAY-16 | check androidTapTarget, iOSTapTarget, labeledTapTarget, textContrast in each cell | `layout_matrix.dart:78-87` (all four in the loop). Self-tests: tap target `layout_matrix_test.dart:155-156` (a 30 dp box fails android and iOS together), contrast `:178` | ❌ GAP (L-038): the iOSTapTarget and labeledTapTarget clauses have no assertion of their own; removing either from the loop keeps all tests green (M10, M11) |
| LAY-17 | scaffold (top, title, body, footer) + LAY-11 components pass the matrix | `cantae_scaffold_test.dart:382-394`; component matrices listed under LAY-11 | ✅ PASS |
| LAY-18 | no title → only the top row, as before | `cantae_scaffold_test.dart:267-270`: `body.top == max(left.bottom, right.bottom)` | ✅ PASS |
| LAY-19 | no footer + keyboard → body ends at the keyboard | `cantae_scaffold_test.dart:182`: `expect(body.bottom, screen.height - keyboard)` | ✅ PASS |
| LAY-20 | scale < 1.0 → title follows, no floor | `cantae_scaffold_test.dart:256`: `textScaler.scale(32) closeTo 25.6` at 0.8 | ✅ PASS |

**Status**: ❌ 1 gap (LAY-16), 2 partial (LAY-02, LAY-04), 1 spec-precision note (LAY-03 "logo acima")

---

## Discrimination Sensor

Run in a temporary `git worktree` at HEAD inside the session scratchpad. The untracked `*.g.dart` files were copied in. The worktree was removed with `--force`. `git status --porcelain` of the real tree was empty before and after (identical).

| # | File | Mutation | Killed? | By |
| - | ---- | -------- | ------- | -- |
| M1 | `lib/presentation/widgets/cantae_scaffold.dart:46` | `resizeToAvoidBottomInset: false` | ✅ | LAY-01/03 test, LAY-19 test |
| M2 | `cantae_scaffold.dart:66` | title clamp `maxScaleFactor: 10` | ✅ | LAY-06, LAY-17 matrix, Library LAY-07/08 |
| M3 | `cantae_scaffold.dart:51` | `maxWidth: double.infinity` | ✅ | LAY-09 test |
| M4 | `cantae_scaffold.dart:65` | add `minScaleFactor: 1.0` (floor) | ✅ | LAY-20 test |
| M5 | `lib/presentation/widgets/buttons.dart:150` | TonalButton `_height = 44` | ✅ | LAY-10 test, buttons matrix |
| M6 | `buttons.dart` `_PillContent` | `minHeight` → fixed `tightFor(height:)` | ✅ | buttons matrix (×2), wrap test |
| M7 | `lib/presentation/widgets/segmented_control.dart:56` | `stacked = false && …` (never stacks) | ✅ | "options stack full width", segmented matrix |
| M8 | `segmented_control.dart:118` | segment `minHeight: 44` | ✅ | segmented matrix |
| M9 | `lib/presentation/widgets/voice_part_badge.dart:108` | `side = size` (no scaling) | ✅ | 3 badge font-scale tests |
| M10 | `test/helpers/layout_matrix.dart:80` | drop `iOSTapTarget` from the loop | ❌ Survived | — |
| M11 | `layout_matrix.dart:81` | drop `labeledTapTarget` from the loop | ❌ Survived | — |
| M12 | `lib/presentation/widgets/search_field.dart:58-60` | drop the inner 48 dp decoration constraint | ✅ | search field matrix |
| M13 | `lib/presentation/widgets/nav_pill.dart:22` | `_height = 44` | ✅ | nav pill matrix |
| M14 | `lib/presentation/widgets/mute_solo_toggle.dart:39-40` | 44×44 | ✅ | mute/solo matrix |
| M15 | `cantae_scaffold.dart:47` | replace `SafeArea` | ✅ | "respects the device safe area" |
| M16 | `cantae_scaffold.dart:46` | `resizeToAvoidBottomInset: false`, only the LAY-02 test run | ❌ Survived | — (LAY-02 test alone does not discriminate) |
| M17 | `cantae_scaffold.dart:84` | footer `bottom: 0` | ✅ | LAY-04 test |
| M18 | `cantae_scaffold.dart:47` | `SafeArea(bottom: false, …)` | ❌ Survived | — (no test with bottom view padding) |

**Sensor depth**: expanded (18 mutants: scaffold, 7 components, helper)
**Result**: 15/18 killed. FAIL ❌ (M10, M11, M16 and M18 survived. M16 targets one test in isolation, and M1 kills the same fault at suite level.)

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ (`_PillContent` replaces 3 copies; `_TopRow` is small) |
| Surgical changes | ✅ (test edits outside the feature only add scroll/ensureVisible; reasons in `tasks.md:98,128`) |
| No scope creep | ✅ |
| Matches patterns | ✅ tokens are used; `flutter analyze`: no issues |
| Spec-anchored outcome check | ⚠️ LAY-02, LAY-04, LAY-16 (see above) |
| Every test maps to a requirement | ✅ (LAY-xx tags in test names) |
| Guidelines followed | `CLAUDE.md` Testing Rules, `AGENTS.md` §7, `UI_GUIDELINES.md` §2.1 ✅ |

Minor: `segmented_control.dart:130` has a literal `Color(0x14000000)` shadow. It predates this diff and moved unchanged. It is outside `theme/` (AGENTS §3).

---

## Edge Cases

- [x] LAY-18 no title: handled and tested
- [x] LAY-19 no footer with keyboard: handled and tested
- [x] LAY-20 scale < 1.0: handled and tested

---

## Gate Check

- **Command**: `flutter test` (full suite) + `flutter analyze`
- **Result**: first run had 3 failures outside the feature: `test/data/transfer/chunked_file_receiver_test.dart`, `test/e2e/visitor_flow_test.dart` and `test/e2e/visitor_handover_flow_test.dart`. They are timing-sensitive and not touched by this diff. Re-run: **2667 passed, 0 failed** (`02:49 +2667: All tests passed!`). `flutter analyze`: No issues found.
- **Test count before feature**: ~2631 (diff adds 38 test declarations and renames 2)
- **Test count after feature**: 2667
- **Skipped**: none

---

## Fix Plans

### Fix 1 (Minor): LAY-16 clauses without their own assertion
- **Root cause**: the self-test uses a 30×30 box that fails `androidTapTarget` first, so the `iOSTapTarget` and `labeledTapTarget` checks are never shown to fail.
- **Fix task**: in `test/helpers/layout_matrix_test.dart`, add a 48×48 tappable without a semantic label and assert that the failure message contains `labeledTapTarget` (kills M11). M10 is close to an equivalent mutant. Any box that fails iOS (44) also fails Android (48), which is checked first, so iOS can never be the reported failure. Either accept it as redundant and record that, or check that the loop's guideline list names all four (e.g. expose the list as a const and assert it).
- **Done when**: M11 is killed, and M10 is either killed or recorded as equivalent.

### Fix 2 (Minor): LAY-04 safe-area clause not exercised
- **Fix task**: in the LAY-04 test, set `tester.view.padding = FakeViewPadding(bottom: 34)` and expect `footer.bottom == screen.height - 34 - safeBottom`.
- **Done when**: M18 is killed.

### Fix 3 (Minor): LAY-02 test does not detect a missing resize
- **Fix task**: in `cantae_scaffold_test.dart:146-150`, add `expect(rect.bottom, lessThanOrEqualTo(screen.height - keyboard))`. Optionally add the spec's Independent Test on Alinhar entradas ("Testar trecho" + "Salvar atrasos").
- **Done when**: M16 is killed.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| LAY-01, 03, 05–15, 17–20 | ✅ Verified |
| LAY-02, LAY-04 | ⚠️ Verified with weak test (Fix 3, Fix 2) |
| LAY-16 | ❌ Needs Fix (Fix 1) |

---

## Summary

**Overall**: ❌ Not Ready (test-strength gaps only; no behavior defect found)
**Spec-anchored check**: 17/20 matched; 1 gap, 2 partial, 1 spec-precision note
**Sensor**: 15/18 killed
**Gate**: 2667 passed; analyze clean
**Next steps**: Fix 1–3 (tests only), then re-verify.
