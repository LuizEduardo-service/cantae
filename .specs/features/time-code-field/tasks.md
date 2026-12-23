# TimeCodeField Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/time-code-field/spec.md`
**Design**: inline. One widget `TimeCodeField` in `lib/presentation/widgets/time_code_field.dart` with a `TimeCodeFieldVariant { pill, compact }`, a private digits-only stopwatch `TextInputFormatter`, `onSubmit(String text)`. The pill variant shows the invalid message given by its parent; the compact variant parses with `TimeCode.parse` and reverts itself when the text is refused, calling `onSubmit` only with valid text. No new dependency.
**Branch**: `feature/time-code-field`
**Status**: Done (awaiting verification)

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
