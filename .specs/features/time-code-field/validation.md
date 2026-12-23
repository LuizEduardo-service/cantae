# TimeCodeField Validation

**Result:** FAIL

**Date**: 2026-12-23
**Spec**: `.specs/features/time-code-field/spec.md`
**Diff range**: `develop..HEAD` (593da8c..234319a, T1–T6)
**Verifier**: independent sub-agent, iteration 1 (author ≠ verifier)

The product code meets every TCF AC and the build gate is green. One mutant survives: removing the formatter's non-digit guard (TCF-06) goes unnoticed, because every test input that contains a non-digit also leaves the digit sequence unchanged once the letters are stripped. A paste such as `1a2` is refused by the real code and accepted as `00:01.2` by the mutant. The fix is one test, no product code; a verifier probe (below) passes on the real code and kills the mutant. Three minor spec-precision notes do not block.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | 593da8c |
| T2 | ⚠️ Partial | a303d77; TCF-06 not discriminated (M03 survives) |
| T3 | ✅ Done | 9aee54f |
| T4 | ✅ Done | 40e603b |
| T5 | ✅ Done | bbf2b57 |
| T6 | ✅ Done | 234319a |

---

## Spec-Anchored Acceptance Criteria

`W` = `test/presentation/widgets/time_code_field_test.dart`, `R` = `test/presentation/widgets/track_align_row_test.dart`, `A` = `test/presentation/screens/track_align/track_align_screen_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| TCF-01 | `TextInputType.number`; digits only | `test/presentation/widgets/time_code_field_test.dart:124` `keyboardType == TextInputType.number`; digits-only clause: `W:174`, `W:176`, `W:181` | ⚠️ Keyboard ✅; digits-only shares TCF-06's gap |
| TCF-02 | Focus selects all | `W:133` `(selection.start, end) == (0, 7)` | ✅ PASS |
| TCF-03 | `00:00.1`, `00:01.5`, `00:15.2`, `01:52.3`, `15:23.5` in order | `W:145` exact list | ✅ PASS |
| TCF-04 | Backspace `15:23.5` → `01:52.3` | `W:156` | ✅ PASS |
| TCF-05 | `15:23.5` + `6` → `52:35.6` | `W:165` | ✅ PASS |
| TCF-06 | Non-digit typed or pasted leaves text as it was | `W:174`, `W:176`, `W:181` `== '00:00.1'` — but every input strips to the same digits, so the guard is not discriminated (M03 survives) | ❌ GAP |
| TCF-07 | Geist Mono; ≥ 44 dp; text field with the given label | Pill: `W:206` fontFamily, `W:212` height ≥ 44, `W:214` `isSemantics(label: 'Início', isTextField: true)`. Compact: `W:225`, `W:231`, `W:233` `bySemanticsLabel('Atraso de Soprano')` (isTextField not asserted for compact) | ✅ PASS (note 2) |
| TCF-08 | Send once on done or focus loss; nothing while typing | `W:247` empty while typing, `W:252` `['00:01.5']` after done + unfocus; `W:261` focus loss; compact `W:326`, `W:329` `[1500]` | ✅ PASS |
| TCF-09 | Tap outside drops focus and sends | `W:271` `hasFocus isFalse`, `W:277` `['00:00.7']` | ✅ PASS |
| TCF-10 | Unchanged valid text not sent | `W:286` `isEmpty` | ✅ PASS |
| TCF-11 | Refused text can be sent again | `W:301` `['00:00.9', '00:00.9']`; `test/presentation/widgets/segment_row_test.dart:175` | ✅ PASS |
| TCF-12 | Outside change shows when unfocused; typed text kept when focused | `W:310` `'00:03.0'`, `W:316` `'00:00.4'` | ✅ PASS |
| TCF-13 | `1:05.4`, `01:05.4` → 65 400; seconds > 59 → `time.format` | `test/domain/studio/time_code_test.dart:30`, `:31`; `:48` `_code(text) == 'time.format'` over `05:60.0`, `00:60.0` | ✅ PASS |
| TCF-14 | Three fields show `TimeCode.format` (`00:01.5` for 1 500 ms) | Delay `R:33` `'00:01.5'`; loop `A:429` `'00:02.0'`, `A:449` `'00:00.0'`; Studio `test/presentation/widgets/segment_row_test.dart:189` `'00:07.2'` | ✅ PASS |
| TCF-15 | `SegmentRow` pill Início/Fim; refused shows "Tempo inválido." | `test/presentation/widgets/segment_row_test.dart:91` `errorText == 'Tempo inválido.'`, `:92`; text sent `:161` | ✅ PASS (note 3) |
| TCF-16 | Compact delay; visible "Atraso"; reader "Atraso de {naipe}"; valid submit calls `onOffsetChanged` once | `R:34` `find.text('Atraso')`, `R:81` `bySemanticsLabel('Atraso de Soprano')`, `R:57` empty while typing, `R:61` `[1500]` | ✅ PASS |
| TCF-17 | Compact loop fields; valid submit calls `setLoopStart`/`setLoopEnd` once | `A:432` start 0 while typing, `A:435` `loopStartMs == 1000`, `A:438` `loopEndMs == 1500` ("once" asserted at widget level, `W:329`) | ✅ PASS (note 3) |
| TCF-18 | Invalid delay/loop reverts without callback | `R:73` `isEmpty`, `R:74` `'00:01.5'`; `A:448`, `A:449` invalid; `A:453`, `A:454` refused; widget `W:342`, `W:343`, `W:354`, `W:355` | ✅ PASS |
| TCF-19 | Layout matrix on both screens with the new fields | `test/presentation/screens/studio/studio_screen_test.dart:622` `expectLayoutMatrix` + `:673` `_expectTimesFit`; `A:624`, `A:671` | ✅ PASS |
| TCF-20 | Empty shows `00:00.0` | `W:188`, `W:192` | ✅ PASS |
| TCF-21 | > 99:59.9 shown uncut | `W:198` `'100:00.0'` | ✅ PASS |

**Status**: ❌ One gap (TCF-06 not discriminated).

Notes (non-blocking):
1. TCF-06's spec wording ("algo que não é dígito") does not say whether a paste mixing digits and non-digits is refused whole or filtered. The code refuses it whole; the fix test should pin that.
2. TCF-07 compact: the screen-reader label is asserted but not `isTextField`. The pill test covers the same `TextField`, so low risk.
3. TCF-15..17 name the `pill`/`compact` variant; no test asserts the visual (fill, 1 dp border, `radiusMd`). The variant is fixed at compile time by the callback type (`String` vs `int`), so only the styling is unpinned.

---

## Discrimination Sensor

Scratch: `git worktree add ../_mut-tcf HEAD` + copied `app_database.g.dart`; removed with `git worktree remove --force`. Real-tree `git status --porcelain` empty before and after.

`F` = `lib/presentation/widgets/time_code_field.dart`.

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| M01 | `lib/presentation/widgets/time_code_field.dart:75` | Focus collapses the cursor at the end instead of selecting all | ✅ Killed |
| M02 | `F:217` | Formatter keeps the first 5 digits, not the last 5 | ✅ Killed |
| M03 | `F:215` | Non-digit guard removed (letters silently stripped) | ❌ Survived |
| M04 | `F:146` | `onTapOutside` unfocus removed | ✅ Killed |
| M05 | `F:86` | `_sent` not reset when `invalid` flips | ✅ Killed |
| M06 | `F:102` | Compact: no revert on parse failure | ✅ Killed |
| M07 | `F:109` | Compact: no revert when the parent refuses | ✅ Killed |
| M08 | `F:189` | `TimeCodeFieldPair` always a `Row` | ✅ Killed |
| M09 | `F:87` | `!_focus.hasFocus` dropped: outside value overwrites typing | ✅ Killed |
| M10 | `lib/domain/studio/time_code.dart:6` | Minutes back to `\d{2}` | ✅ Killed |
| M11 | `F:143` | `TextInputType.text` | ✅ Killed |
| M12 | `lib/presentation/widgets/track_align_row.dart:82` | Delay `semanticLabel` removed | ✅ Killed |
| M13 | `F:145` | Also sends on every change (`onChanged: _submit`) | ✅ Killed |
| M14 | `F:94` | Unchanged-value guard removed | ✅ Killed |
| M15 | `F:95` | `_sent = text` removed (done + blur send twice) | ✅ Killed |
| M16 | `lib/domain/studio/time_code.dart:6` | Seconds `[0-5]\d` → `\d{2}` | ✅ Killed |
| M17 | `F:161` | `errorText` always null | ✅ Killed |
| M18 | `F:134` | `semanticsLabel` dropped from the label | ✅ Killed |
| M19 | `F:104` | Compact sends `ms + 100` | ✅ Killed |
| M20 | `F:78` | Focus loss does not submit | ✅ Killed |

**Sensor depth**: lightweight, expanded to 20 mutants (shared widget on two screens).
**Result**: 19/20 killed - FAIL (M03).

Verifier probe (scratch only, discarded): with the whole text selected, `updateEditingValue('1a2')` then `expect(_text(tester), '00:01.5')` passes on the real code and fails under M03.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ (three hand-rolled fields replaced by one component; net −) |
| No scope creep | ✅ |
| Matches patterns | ✅ tokens only, l10n strings, `expectLayoutMatrix` |
| Spec-anchored outcome check | ⚠️ TCF-06 |
| Per-layer coverage (domain 1:1; widget per clause) | ✅ |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `AGENTS.md`, `CLAUDE.md`, `docs/design/COMPONENTS.md` | ✅ |

---

## Edge Cases

- [x] TCF-20 empty field shows `00:00.0` (`W:188`, `W:192`)
- [x] TCF-21 value over 99:59.9 shown uncut (`W:198`)

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (run in the scratch worktree at 234319a)
- **Result**: format OK, analyze "No issues found!", check_layers OK, 3155 passed, 0 failed, 0 skipped
- **Failures**: none

---

## Fix Plans

### Fix 1: TCF-06 guard not discriminated (M03)

- **Root cause**: `W:172`–`W:181` only send non-digit input whose digits equal the current ones, so stripping and refusing give the same text.
- **Fix task**: In `test/presentation/widgets/time_code_field_test.dart`, TCF-06 test: with the whole text selected (`ms: 1500`), paste `1a2` via `updateEditingValue` and assert the text stays `00:01.5`. No product change.
- **Priority**: Minor (test only)

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| TCF-01..05, 07..21 | Done | ✅ Verified |
| TCF-06 | Done | ❌ Needs Fix (test) |

---

## Summary

**Overall**: ⚠️ Issues — one test to add.

**Spec-anchored check**: 20/21 ACs matched; TCF-06 not discriminated; 3 non-blocking precision notes.
**Sensor**: 19/20 mutations killed (M03 survived).
**Gate**: 3155 passed.
**Next steps**: Fix 1, then re-verify (iteration 2).
