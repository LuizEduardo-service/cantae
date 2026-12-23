# TimeCodeField Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/time-code-field/spec.md`
**Design**: inline. One widget `TimeCodeField` in `lib/presentation/widgets/time_code_field.dart` with a `TimeCodeFieldVariant { pill, compact }`, a private digits-only stopwatch `TextInputFormatter`, `onSubmit(String text)`. The pill variant shows the invalid message given by its parent; the compact variant parses with `TimeCode.parse` and reverts itself when the text is refused, calling `onSubmit` only with valid text. No new dependency.
**Branch**: `feature/time-code-field`
**Status**: Closing fixes after Verifier iteration 3 (user: fix now, close with the orchestrator's check, 2026-12-23)

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`lib/domain/studio/time_code.dart`) | unit, failure modes first | TCF-13 each clause | `test/domain/studio/time_code_test.dart` | `flutter test <file>` |
| Shared widget (`time_code_field.dart`) | widget, failure modes first | TCF-01..12, 20, 21 one assertion per clause | `test/presentation/widgets/time_code_field_test.dart` | `flutter test <file>` |
| Rows and screens using it | widget (existing + new) | TCF-14..19 | `test/presentation/widgets/`, `test/presentation/screens/track_align/` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Field and adoption (sequential)

```
T1 → T2 → T3 → T4 → T5 → T6
```

### Phase 2: Fix round 1 (sequential)

```
T7 → T8 → T9 → T10 → T11 → T12
```

### Phase 3: Fix round 2 (sequential)

```
T13 → T14 → T15 → T16
```

---

## Task Breakdown

### T1: `TimeCode.parse` reads 1 or 2 minute digits [x]

**What**: the pattern accepts `\d{1,2}` minutes; seconds above 59 stay `time.format`.
**Where**: `lib/domain/studio/time_code.dart`
**Depends on**: None
**Requirement**: TCF-13

**Done when**:

- [x] `1:05.4` and `01:05.4` parse to 65400; `00:60.0`, `5:00`, `123:00.0` fail with `time.format`

**Tests**: unit
**Gate**: quick

---

### T2: `TimeCodeField` component [x]

**What**: the shared field (number keyboard, digits-only stopwatch mask, select all on focus, unfocus on tap outside, submit once on done or focus loss, resend after refusal, follows an outside value when not focused, `pill` and `compact` looks, Geist Mono, ≥ 44 dp, semantics label). Document it in `COMPONENTS.md`.
**Where**: `lib/presentation/widgets/time_code_field.dart`, `docs/design/COMPONENTS.md`
**Depends on**: T1
**Requirement**: TCF-01..12, TCF-20, TCF-21

**Done when**:

- [x] Failure modes listed in the test file header before the code
- [x] Each AC clause has its own assertion (L-038)

**Tests**: widget
**Gate**: quick

---

### T3: Studio uses `TimeCodeField` [x]

**What**: `SegmentRow` replaces `_TimeField` with the `pill` variant; #1 regression tests stay green.
**Where**: `lib/presentation/widgets/segment_row.dart`
**Depends on**: T2
**Requirement**: TCF-14, TCF-15

**Done when**:

- [x] Existing `segment_row_test.dart` passes; a refused value still shows "Tempo inválido."

**Tests**: widget
**Gate**: quick

---

### T4: Delay field uses `TimeCodeField` [x]

**What**: `TrackAlignRow` uses the `compact` variant with label "Atraso" and screen reader "Atraso de {naipe}" (new ARB keys); calls `onOffsetChanged` once per valid submit; invalid reverts.
**Where**: `lib/presentation/widgets/track_align_row.dart`, `lib/l10n/app_pt.arb`
**Depends on**: T3
**Requirement**: TCF-14, TCF-16, TCF-18

**Done when**:

- [x] Test: typing digits calls nothing; done calls `onOffsetChanged` once; `00:99.9` reverts without a call; shows `00:01.5` for 1500 ms

**Tests**: widget
**Gate**: quick

---

### T5: "Testar trecho" uses `TimeCodeField` [x]

**What**: replace `_LoopField` with the `compact` variant; drop `TrackAlignDuration.parse` if nothing else uses it.
**Where**: `lib/presentation/screens/track_align/track_align_screen.dart`, `lib/presentation/widgets/track_align_row.dart`
**Depends on**: T4
**Requirement**: TCF-14, TCF-17, TCF-18

**Done when**:

- [x] Test: a valid submit sets the loop start/end once; an invalid one reverts without a call

**Tests**: widget
**Gate**: quick

---

### T6: Layout matrix and UI_SPEC [x]

**What**: `expectLayoutMatrix` over Studio and Alinhar entradas with the new fields; `UI_SPEC.md` (Studio and Alinhamento) cites the mask and submit on leave.
**Where**: `test/presentation/screens/`, `docs/design/UI_SPEC.md`
**Depends on**: T5
**Requirement**: TCF-19

**Done when**:

- [x] Matrix green at 320/360/390/600 dp, 1.0/1.3/2.0, both themes

**Tests**: widget
**Gate**: build


**Deviation (T6):** the matrix, measured with real Geist Mono, found the start/end pairs too narrow at 320 dp / 200 %; added `TimeCodeFieldPair` (stacks them) and the `timeFieldWidth` token (100). Geist Mono now loads in `test/helpers/geist_fonts.dart`.

---

### T7: Edits keep the stopwatch: mixed input refused, mid-cursor digit appends [x]

**What**: the formatter diffs old and new text: an insertion with any char outside `[0-9:.]` is refused whole; a pure insertion appends its digits on the right wherever the cursor is; a pure deletion removes the last digit; a replacement (whole selection, paste over a range) takes the new text's digits. Closes Verifier gap M03.
**Where**: `lib/presentation/widgets/time_code_field.dart`
**Depends on**: None (after Phase 1)
**Requirement**: TCF-06, TCF-24

**Done when**:

- [x] Red first: `1a2` pasted over a selected `00:01.5` stays `00:01.5`; `9` typed with the cursor after the `1` of `00:15.2` gives `01:52.9`

**Tests**: widget
**Gate**: quick

---

### T8: The delay drops below a name that would break [x]

**What**: `TrackAlignRow` keeps the delay inline only when the naipe name fits on one line beside it (measured with the body style and the system font).
**Where**: `lib/presentation/widgets/track_align_row.dart`
**Depends on**: T7
**Requirement**: TCF-26

**Done when**:

- [x] Red first, with real Geist: at 360 dp, font 1.0, every standard naipe name is one line

**Tests**: widget
**Gate**: quick

---

### T9: Compact border visible in both themes [x]

**What**: the compact border uses `text3` (≥ 3:1 against `surface` in both themes); COMPONENTS.md says so.
**Where**: `lib/presentation/widgets/time_code_field.dart`
**Depends on**: T8
**Requirement**: TCF-27

**Done when**:

- [x] Red first: the compact border's contrast against `surface` is ≥ 3:1 in light and dark

**Tests**: widget
**Gate**: quick

---

### T10: System back sends the field being edited [x]

**What**: `TrackAlignScreen` blocks the pop while a field has focus; on a blocked pop it drops the focus (sending the value) and then asks if there is an unsaved change, else leaves.
**Where**: `lib/presentation/screens/track_align/track_align_screen.dart`
**Depends on**: T9
**Requirement**: TCF-25

**Done when**:

- [x] Red first: type a delay without done, system back → "Descartar alterações?"

**Tests**: widget
**Gate**: quick

---

### T11: Compact shows "Tempo inválido." on a refusal [x]

**What**: a compact field that reverts (bad format or refused by the screen) shows "Tempo inválido." below it until the next edit.
**Where**: `lib/presentation/widgets/time_code_field.dart`
**Depends on**: T10
**Requirement**: TCF-18

**Done when**:

- [x] Red first: `00:99.9` in the delay reverts and shows "Tempo inválido."; typing again hides it

**Tests**: widget
**Gate**: quick

---

### T12: A start past the end pushes the end [x]

**What**: `setLoopStart` past the end moves the end along keeping the length, capped at the song end; `setLoopEnd` past the song end becomes the song end; UI_SPEC §6.5 says so.
**Where**: `lib/presentation/providers/track_align_notifier.dart`, `docs/design/UI_SPEC.md`
**Depends on**: T11
**Requirement**: TCF-22, TCF-23

**Done when**:

- [x] Red first: loop 0–2 s, start 30 s → 30–32 s; with a 31 s song → 30–31 s; end 99 s on a 31 s song → end 31 s

**Tests**: unit + widget
**Gate**: build

---

### T13: Tests for the two surviving mutants [x]

**What**: typed digits mixed with a letter at the cursor are refused (M03b); an invalid pill field resends its current value on done (M29). Test only.
**Where**: `test/presentation/widgets/time_code_field_test.dart`
**Depends on**: None (after Phase 2)
**Requirement**: TCF-06, TCF-10

**Done when**:

- [x] Both pass on the real code; the Verifier probed that each fails under its mutant

**Tests**: widget
**Gate**: quick

---

### T14: The "Tempo inválido." warning tells the truth [x]

**What**: a compact field treats a submit as refused only when the parent left the value unchanged (a capped end is accepted, TCF-23); an outside change hides the warning; a refusal is announced to the screen reader.
**Where**: `lib/presentation/widgets/time_code_field.dart`
**Depends on**: T13
**Requirement**: TCF-18

**Done when**:

- [x] Red first: a capped value shows no warning; the warning goes on an outside change; the refusal is announced

**Tests**: widget
**Gate**: build

---

### T15: The screen says whether it took the value [x]

**What**: the compact `onSubmit` returns `bool`; `setLoopStart`/`setLoopEnd` return false only when they refuse; the field reverts only on false and otherwise shows the value the screen kept (a cap to the current value is not a refusal). Closes Verifier iteration 3 gap (L-083).
**Where**: `lib/presentation/widgets/time_code_field.dart`, `lib/presentation/providers/track_align_notifier.dart`
**Depends on**: T14
**Requirement**: TCF-18, TCF-23

**Done when**:

- [x] Red first: an end past the song end, twice, shows `00:10.0` and no warning

**Tests**: widget + unit
**Gate**: quick

---

### T16: A focused, untouched field follows an outside change [x]

**What**: when the value changes from outside while the field has focus but its text is still the old value, the field shows the new value selected; leaving it without typing sends nothing (ui-reviewer round 3, #2).
**Where**: `lib/presentation/widgets/time_code_field.dart`
**Depends on**: T15
**Requirement**: TCF-12, TCF-22

**Done when**:

- [x] Red first: start pushes the end while the end is focused untouched → it shows the new end; leaving shows no warning

**Tests**: widget
**Gate**: build
