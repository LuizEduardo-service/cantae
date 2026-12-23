# TimeCodeField Validation

**Result:** PASS

> Closed by the orchestrator's check after T15–T16 (user decision 2026-12-23: "corrige agora e fecha com a sua checagem"), see "Closing check" at the end. Iteration 3 verdict below: failed on one gap, now fixed.

**Date**: 2026-12-23
**Spec**: `.specs/features/time-code-field/spec.md` (TCF-01..27)
**Diff range**: `develop..HEAD` (593da8c..feb8081, T1–T14; fix round 2 = cb14dfb..feb8081, T13–T14)
**Verifier**: independent sub-agent, iteration 3 of 3 (author ≠ verifier). The loop limit is reached: the remaining gap goes to the user.

Both survivors from iteration 2 are now killed (M03b by `W:218`, M29 by `W:364`), the four T14 mutants are killed, and the build gate is green (3171 passed). One behavior gap remains, found by a Verifier probe:

1. **False "Tempo inválido." when the cap leaves the value unchanged** (TCF-18 / TCF-23, T14). T14 decides "refused" by `widget.ms != before` (`lib/presentation/widgets/time_code_field.dart:126`). When the loop end already sits at the song end and the person types a later end, `setLoopEnd` caps it to the song end (`lib/presentation/providers/track_align_notifier.dart:219-223`). The state does not change, so the field takes this as a refusal: it reverts (the number is right), shows "Tempo inválido." and announces it to the screen reader. TCF-23 says the end "SHALL virar o fim da música". That is an acceptance, so TCF-18's trigger ("a tela o recusa") is not met. COMPONENTS.md and T14's own goal say a capped value is accepted without a warning. `W:465` only covers a cap that changes the value (1500 → 5000).

Probe (scratch only): compact field, `ms: 5000`, parent caps at 5000, type `00:09.0`, done. Text is `00:05.0` as expected, but `find.text('Tempo inválido.')` finds one widget where none is expected. The probe fails on the real code at HEAD.

Earlier iterations, for the record: iteration 1 failed on M03, which T7 fixed. Iteration 2 failed on M03b and M29, which T13 fixed. T14 came from the ui-reviewer round 2.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | 593da8c |
| T2 | ✅ Done | a303d77; M29 now killed (`W:364`) |
| T3 | ✅ Done | 9aee54f |
| T4 | ✅ Done | 40e603b |
| T5 | ✅ Done | bbf2b57 |
| T6 | ✅ Done | 234319a |
| T7 | ✅ Done | 30d6083; M03b now killed (`W:218`) |
| T8 | ✅ Done | e73dcd5 |
| T9 | ✅ Done | b2bc103 |
| T10 | ✅ Done | 304be49 |
| T11 | ✅ Done | 30c31d5 |
| T12 | ✅ Done | cb14dfb |
| T13 | ✅ Done | 6852b26 |
| T14 | ⚠️ Partial | feb8081; a cap that leaves the value unchanged still warns (probe) |

---

## Spec-Anchored Acceptance Criteria

`W` = `test/presentation/widgets/time_code_field_test.dart`, `R` = `test/presentation/widgets/track_align_row_test.dart`, `A` = `test/presentation/screens/track_align/track_align_screen_test.dart`, `N` = `test/presentation/providers/track_align_notifier_test.dart`, `G` = `test/presentation/widgets/segment_row_test.dart`. Fix round 2 changed only `W`. Line numbers for the other files are re-confirmed from iteration 2 (no diff since cb14dfb).

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| TCF-01 | `TextInputType.number`; digits only | `test/presentation/widgets/time_code_field_test.dart:125` `keyboardType == TextInputType.number`; digits only via the TCF-06 rows | ✅ PASS |
| TCF-02 | Focus selects all | `W:133` `'01:05.4'`, `W:134` `(0, 7)` | ✅ PASS |
| TCF-03 | `00:00.1`, `00:01.5`, `00:15.2`, `01:52.3`, `15:23.5` | `W:146` exact list | ✅ PASS |
| TCF-04 | Erasing `15:23.5` gives `01:52.3` | `W:157` | ✅ PASS |
| TCF-05 | `15:23.5` + `6` gives `52:35.6` | `W:166` | ✅ PASS |
| TCF-06 | An edit with any char other than a digit, `:` or `.` is refused whole | Collapsed cursor `W:175`, `W:177`, `W:182`; selection `W:190` `'00:01.5'`; typed `1a2` at the cursor `W:218` `'00:01.5'` (kills M03b) | ✅ PASS |
| TCF-07 | Geist Mono; ≥ 44 dp; text field with a label | Pill `W:243`, `W:249`, `W:251`; compact `W:261`, `W:262`, `W:268`, `W:270` | ✅ PASS |
| TCF-08 | One send on done or focus loss; none while typing | `W:309` empty, `W:314` `['00:01.5']`; compact `W:404` empty, `W:407` `[1500]` | ✅ PASS |
| TCF-09 | A tap outside drops the focus and sends | `W:333` focus false, `W:339` `['00:00.7']` | ✅ PASS |
| TCF-10 | Same value and not invalid: no send | `W:348` `isEmpty` (valid); `W:364` `['00:01.5']` with `invalid: true` (kills M29) | ✅ PASS |
| TCF-11 | A refused text can be sent again | `W:379` `['00:00.9', '00:00.9']`; `G:175` | ✅ PASS |
| TCF-12 | An outside change shows when unfocused; typing is kept when focused | `W:388` `'00:03.0'`, `W:394` `'00:00.4'` | ✅ PASS |
| TCF-13 | `1:05.4` and `01:05.4` parse to 65 400; seconds > 59 give `time.format` | `test/domain/studio/time_code_test.dart:30`, `:31`, `:48` | ✅ PASS |
| TCF-14 | All three fields show `TimeCode.format` | `R:38` `'00:01.5'`; `A:429` `'00:02.0'`; `G:189` `'00:07.2'` | ✅ PASS |
| TCF-15 | Studio pill; a refused value shows "Tempo inválido." | `G:91`, `G:92`; sent `G:161` | ✅ PASS |
| TCF-16 | Compact delay; "Atraso"; reader says "Atraso de {naipe}"; one `onOffsetChanged` | `R:39`, `R:87`, `R:62` empty, `R:66` `[1500]` | ✅ PASS |
| TCF-17 | Compact loop; `setLoopStart`/`setLoopEnd` called once | `A:435` `loopStartMs == 1000`, `A:438` `loopEndMs == 1500` | ✅ PASS |
| TCF-18 | Invalid or refused: revert + "Tempo inválido." until the next edit; not when accepted | Invalid `W:420`–`W:422`, cleared on edit `W:427`; refused `W:438`–`W:440`; capped and changed: no warning `W:465`, `W:466`; outside change clears it `W:483`, `W:484`; announced `W:497`. Row `R:78`–`R:80`; screen `A:448`, `A:449`, `A:454`, `A:457`. **A cap that leaves the value unchanged still warns** (probe; `lib/presentation/widgets/time_code_field.dart:126`) | ❌ GAP |
| TCF-19 | Layout matrix on both screens | `test/presentation/screens/studio/studio_screen_test.dart:622`, `:673`; `A:681`, `A:728` | ✅ PASS |
| TCF-20 | Empty gives `00:00.0` | `W:225`, `W:229` | ✅ PASS |
| TCF-21 | > 99:59.9 is not cut | `W:235` `'100:00.0'` | ✅ PASS |
| TCF-22 | A start ≥ end pushes the end, same length, capped at the song end | `N:346`; `N:361`; `A:464` `(5000, 7000)` | ✅ PASS |
| TCF-23 | An end past the song end becomes the song end | Value: `N:329` `loopEndMs == 5000`. Field: `W:465` (value changes). When the end is already at the song end, the field reports a refusal (see TCF-18) | ⚠️ Value PASS; field response wrong in that case |
| TCF-24 | A digit mid-text enters on the right; erasing removes the last digit | `W:201` `'01:52.9'`, `W:207` `'00:15.2'` | ✅ PASS |
| TCF-25 | System back sends the typed value first, then asks if there are unsaved changes | `A:594`, `A:595`; `A:621`, `A:622` | ✅ PASS |
| TCF-26 | The delay moves below a name that would break (360 dp) | `R:238` | ✅ PASS |
| TCF-27 | Compact border ≥ 3:1 against the surface, both themes | `W:296` | ✅ PASS |

**Status**: ❌ 26/27 ACs hold and are discriminated; TCF-18 (with TCF-23) fails one case.

---

## Discrimination Sensor

Scratch: `git worktree add ../_mut-tcf3 HEAD` + copied `app_database.g.dart`. A script applied each mutant to `lib/presentation/widgets/time_code_field.dart`, ran `W`, `R`, `A` and `G` with a 400 s timeout, and restored the file. The worktree was removed with `git worktree remove --force` + `git worktree prune`. Real-tree porcelain was the same before and after: ` M .specs/LESSONS.md`, ` M .specs/features/time-code-field/validation.md`, ` M .specs/lessons.json`.

`F` = `lib/presentation/widgets/time_code_field.dart`.

| Mutation | File:line | Description | Killed? |
| -------- | --------- | ----------- | ------- |
| M03b | `lib/presentation/widgets/time_code_field.dart:287` | Non-digit guard on the typed path removed | ✅ Killed (`W:218`) |
| M29 | `F:112` | `&& !widget.invalid` dropped | ✅ Killed (`W:364`) |
| M30 | `F:126` | Refusal check back to `widget.ms == ms` | ✅ Killed (`W:466`) |
| M31 | `F:104` | `_refused = false` on an outside change removed | ✅ Killed (`W:484`) |
| M32 | `F:75` | Announcement removed | ✅ Killed (`W:497`) |
| M33 | `F:76` | Announcement text changed to `'Tempo'` | ✅ Killed (`W:497`) |

M13–M28 were killed in iteration 2; their code is unchanged except `F:126`, which M30 covers.

**Sensor depth**: expanded (6 mutants over fix round 2 and the iteration-2 survivors).
**Sensor verdict**: 6/6 killed, PASS. The sensor passes; the FAIL comes from the probe above.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ |
| Surgical changes | ✅ |
| No scope creep | ✅ (T14 comes from the ui-reviewer, within TCF-18) |
| Matches patterns | ✅ |
| Spec-anchored outcome check | ⚠️ The asserted values match the spec; the unchanged-cap case is not tested and is wrong |
| Per-layer coverage | ✅ |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §7 | ✅ |

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (in the scratch worktree at feb8081)
- **Result**: format OK; analyze "No issues found!"; check_layers OK; 3171 passed, 0 failed, 0 skipped
- **Test count at iteration 2**: 3166
- **Test count now**: 3171 (+5: 2 from T13, 3 from T14)

---

## Fix Plans

### Fix 1: Tell a cap from a refusal when the value does not change

- **Root cause**: the field infers a refusal from "the parent left `ms` unchanged". A cap to the current song end also leaves `ms` unchanged, so it looks like a refusal.
- **Fix task**: have the parent say whether it accepted the value. One option: `setLoopEnd`/`setLoopStart` return `bool`, and the compact `onSubmit` returns `bool` (`false` = refused). Another: the screen passes a refused flag. Add a test in `W`: `ms: 5000`, the parent caps at 5000, type `00:09.0`, done; expect `00:05.0` and no "Tempo inválido.". Add a screen case in `A` with the loop end at the song end.
- **Priority**: Minor (the number shown is correct; the warning and the screen-reader announcement are wrong in a rare case)
- **Decision needed from the user** (loop limit reached): fix now, or accept and record it as a known limit.

---

## Summary

**Overall**: ❌ Not Ready (one minor behavior gap)

**Spec-anchored check**: 26/27 ACs hold; TCF-18 fails when the cap leaves the end unchanged
**Sensor**: 6/6 killed this round (iteration-2 survivors M03b and M29 now killed)
**Gate**: 3171 passed

**Next steps**: escalate to the user. Fix 1 (one fix task plus a red test), or accept it as a known limit.

---

## Closing check (after T16, 86e4a74)

The Verifier's loop limit (3) was reached with one gap. The user chose to fix it and close with the orchestrator's own check (same procedure as telas-sala).

**Fixes**
- T15 (`2968fe0`): the compact `onSubmit` returns `bool`; `setLoopStart`/`setLoopEnd` return false only when they refuse (`lib/presentation/providers/track_align_notifier.dart:206-230`); the field reverts only on false and otherwise shows the value the screen kept (`lib/presentation/widgets/time_code_field.dart:133-139`). Closes the iteration-3 gap (L-083).
- T16 (`86e4a74`): a focused field with untouched text follows an outside change, selected; leaving sends nothing (`time_code_field.dart:111-119`). Closes ui-reviewer round 3 finding #2. TCF-12 amended in the spec.

**Regression tests (red first)**
- `test/presentation/screens/track_align/track_align_screen_test.dart`: "an end past the song end, twice, shows no warning (TCF-23)"; "a pushed end that has focus shows the new end (TCF-22)".
- `test/presentation/widgets/time_code_field_test.dart`: "compact: a value capped to the current one is accepted, no warning"; "a focused, untouched field follows an outside change and sends nothing on leaving (TCF-12)".

**Sensor (scratch worktree `../_mut-close` at 86e4a74, removed after; real tree unchanged)**

| Mutant | Result | Killed by |
| ------ | ------ | --------- |
| C1 field ignores the refusal (`onMs(ms)` without revert) | Killed | "compact: a time the parent refuses reverts (TCF-18)" |
| C2 a cap reported as a refusal | Killed | "an end past the song end, twice, shows no warning (TCF-23)" |
| C3 no resync of the shown value after accept | Killed | "compact: a value capped to the current one is accepted" |
| C4 a focused untouched field does not follow | Killed | "a focused, untouched field follows an outside change" |
| C5 the followed value is not selected | Killed | same test (selection assertion) |
| C6 follows even after the person typed | Killed | "an outside change shows when not focused, and keeps the typed text while focused (TCF-12)" |

6/6 killed.

**Gate at 86e4a74**: format OK; `flutter analyze` "No issues found!"; check_layers OK; `flutter test` 3175 passed, 0 failed.

**ui-reviewer, final check**: approved, no finding of severity ≥ 2; both round-3 findings confirmed resolved.

**Not checked**: a real device (number keyboard, TalkBack/VoiceOver announcing "Tempo inválido.", dragging in the Studio with the keyboard open). Severity-1 items left (layout jump when the warning appears, literal border width in `track_align_row.dart`, error state outside the layout matrix, no iOS "OK" bar) are not blocking.
