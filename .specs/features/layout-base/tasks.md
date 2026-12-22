# Layout Base Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/layout-base/spec.md`
**Design**: inline (no new pattern: `Scaffold` in place of `Material`, `minHeight` in place of fixed height)
**Branch**: `feature/layout-base`
**Status**: Done. Verifier limit (3) reached; the user accepted T16 with the author re-check (2026-12-22)

**Scope note (Tasks phase):** `RoomPersonRow` has no tap target of its own (its actions are `TonalButton`s passed in), and `StatusPill` is never tappable. Both stay out of LAY-11; `StatusPill` is still covered by LAY-12 (grows with the font).

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec. Guidelines found: `CLAUDE.md` (Testing Rules), `AGENTS.md` §5 and §7, `docs/design/UI_GUIDELINES.md` §2.1 and §11, skill `flutter-ui-ux`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Shared widget (`lib/presentation/widgets/`) | widget | Every AC the task touches; size/scale/theme matrix + `meetsGuideline` for touch and contrast | `test/presentation/widgets/<name>_test.dart` | `flutter test <file>` |
| Screen (`lib/presentation/screens/`) | widget | The ACs of the task for that screen, at the sizes and scales the AC names | `test/presentation/screens/<screen>/<screen>_test.dart` | `flutter test <file>` |
| Test helper (`test/helpers/`) | widget (self-test) | Pass on a valid widget; fail naming size, scale and theme on an overflow | `test/helpers/<name>_test.dart` | `flutter test <file>` |
| Theme tokens | none | build gate only (value is read by the widget tests) | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with widget tests | `flutter test <task test files>` |
| Build | Last task of a phase, or a task with no tests | `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Foundation

```
T1 → T2
```

### Phase 2: Scaffold

```
T3 → T4
```

### Phase 3: Shared components

```
T5 → T6 → T7 → T8 → T9 → T10 → T11
```

### Phase 4: Verifier iteration 1 fixes

```
T12 → T13 → T14
```

### Phase 5: Verifier iteration 2 fix

```
T15
```

### Phase 6: Verifier iteration 3 fix

```
T16
```

---

## Task Breakdown

### T1: Size, scale and theme matrix helper [x]

**What**: A test helper that pumps a widget in 320×640, 360×640, 390×844, 600×960 × scales 1.0, 1.3, 2.0 × light/dark, fails naming the combination on a layout exception, and checks `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget`, `textContrast`.
**Where**: `test/helpers/layout_matrix.dart` (+ `test/helpers/layout_matrix_test.dart`)
**Depends on**: None
**Reuses**: `AppTheme.light` / `AppTheme.dark`
**Requirement**: LAY-14, LAY-15, LAY-16

**Done when**:

- [x] Helper runs 24 combinations
- [x] Self-test: a valid widget passes; a widget wider than 320 dp fails with "320x640", the scale and the theme in the message
- [x] Gate passes

**Tests**: widget
**Gate**: quick

---

### T2: Touch target 48 and max content width tokens [x]

**What**: `minTouchTarget` = 48, new `maxContentWidth` = 600, both recorded in `DESIGN_SYSTEM.md`.
**Where**: `lib/presentation/theme/cantae_spacing.dart`
**Depends on**: T1
**Reuses**: existing `CantaeSpacing`
**Requirement**: LAY-10

**Done when**:

- [x] Token values changed and documented in `docs/design/DESIGN_SYSTEM.md`
- [x] Build gate passes (existing tests that read `minTouchTarget` still pass)

**Scope change (during T2):** raising the token turned 9 existing tests red: they already require `TonalButton` ≥ `minTouchTarget`, and `TonalButton` fixed its own 44. To keep the gate green, `TonalButton` reads the token in this task (`lib/presentation/widgets/buttons.dart`). Two test fixtures that hard-coded 44 for the token now read it (`profile_avatar_test.dart`, `waveform_view_test.dart`); what they check is unchanged. T5 still covers the other buttons and the matrix. The same token also turned three more tests red only because taller rows moved content: `MuteSoloToggle` reads the token (its 44 was literal; T10 adds the matrix), `buttons_test` now pins 48 for `TonalButton` (LAY-10), and the Perfil and Alinhar entradas tests scroll to an item that is now below the fold before checking it.

**Found, not fixed here:** in Alinhar entradas the "Não foi possível salvar" banner is at the end of the scrolling list, so after "Salvar atrasos" fails it can be off screen. Handle it with the alignment issues (#3, #4, #7, stage 6).

**Tests**: none
**Gate**: build

---

### T3: CantaeScaffold follows the keyboard, has a title slot and a max width [x]

**What**: `Scaffold` with `resizeToAvoidBottomInset` in place of `Material`; optional `title` on its own line below the top row, `titlePage`, clamped to 44 px; content, top, title and footer centered with `maxContentWidth` from 600 dp.
**Where**: `lib/presentation/widgets/cantae_scaffold.dart` (+ `docs/design/COMPONENTS.md`)
**Depends on**: None (Phase 1 complete)
**Reuses**: `CantaeTypography.titlePage`, `MediaQuery.withClampedTextScaling`, T1 helper
**Requirement**: LAY-01, LAY-02, LAY-03, LAY-04, LAY-05, LAY-06, LAY-09, LAY-17 (scaffold), LAY-18, LAY-19, LAY-20

**Done when**:

- [x] With a 300 dp keyboard inset: footer bottom ≤ screen height − 300; a focused field in a `ListView` body is fully between top and footer; with the keyboard closed the footer is back
- [x] Without footer, the body ends at the keyboard edge
- [x] `title` renders below the top row with full content width; font ≤ 44 px at scale 2.0; follows scale 0.8 without floor; no `title` → only the top row
- [x] At 600×960+ the content is ≤ 600 dp wide and centered
- [x] Scaffold passes the T1 matrix
- [x] Quick gate passes

**Scope change (during T3):**
- `title` is a `String`, not a widget, so the scaffold owns its style, the 44 px ceiling and the header semantics.
- The top row was split in thirds (`Flexible` + `Spacer` + `Flexible`), the #8 cause of the cut avatar. With content capped at 600 dp it overflowed the Library in the end-to-end tests, so the row is now a `Wrap`: left and right keep their natural width at each end, and the right side moves to its own line when both do not fit (UI_GUIDELINES §2.1). Tests: `cantae_scaffold_test.dart`, group "top row at 320 dp (LAY-08)".
- `NavPill` and `StatusPill` read `minTouchTarget`: the old row stretched them, the new one shows their own 44. T6 and T9 still add the matrix and docs.
- Song detail and lyrics editor tests call `ensureVisible` after `scrollUntilVisible`: with a narrower body, the target was built under the footer. `status_pill_test.dart` pins 48.

**Tests**: widget
**Gate**: quick

---

### T4: Library title on its own line [x]

**What**: The Library passes "Biblioteca" through `title` instead of `topLeft`.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T3
**Reuses**: T3 `title` slot
**Requirement**: LAY-07, LAY-08

**Done when**:

- [x] At 320×640, scale 2.0: "Biblioteca" on one line; "Importar" and the avatar fully inside the screen width
- [x] Build gate passes

**Note (during T4):** widget tests draw text with square glyphs, so "one line" could not be measured. `test/helpers/geist_fonts.dart` loads the real Geist files; the Library test loads them in `setUpAll`. Verified red without the fix (140 px, 2 lines) and green with it (70 px).

**Tests**: widget
**Gate**: build

---

### T5: Buttons reach 48 dp and grow with the font [x]

**What**: `PrimaryButton`, `SecondaryButton`, `TonalButton` use a minimum height ≥ `minTouchTarget` instead of a fixed height.
**Where**: `lib/presentation/widgets/buttons.dart`
**Depends on**: None (Phase 2 complete)
**Requirement**: LAY-11, LAY-12, LAY-17

**Done when**:

- [x] Each button passes the T1 matrix with a long label
- [x] `COMPONENTS.md` heights updated
- [x] Quick gate passes

**Note (during T5):** a fixed-height button clips a wrapped label without any layout error, so the matrix alone passed. `expectLayoutMatrix` gained a `verify` hook and `expectTextNotCut` (needed height vs given height, longest word vs width); both have self-tests in `layout_matrix_test.dart` (the side check only from T16, found by Verifier iteration 3).

**Tests**: widget
**Gate**: quick

---

### T6: NavPill reaches 48 dp and grows with the font [x]

**Where**: `lib/presentation/widgets/nav_pill.dart`
**What**: Minimum height `minTouchTarget` instead of 44 fixed.
**Depends on**: T5
**Requirement**: LAY-11, LAY-12, LAY-17

**Done when**:

- [x] Every variant passes the T1 matrix; `COMPONENTS.md` updated
- [x] Quick gate passes

**Note (during T6):** the height change itself landed in T3; this task adds the matrix test (red with a 44 dp pill: `androidTapTarget`) and the docs.

**Tests**: widget
**Gate**: quick

---

### T7: SegmentedControl segments reach 48 dp and grow with the font [x]

**Where**: `lib/presentation/widgets/segmented_control.dart`
**What**: Each segment ≥ 48 × 48 dp; control height grows with the text instead of 42 fixed.
**Depends on**: T6
**Requirement**: LAY-11, LAY-12, LAY-17

**Done when**:

- [x] Two- and three-option controls pass the T1 matrix; `COMPONENTS.md` updated
- [x] Quick gate passes

**Decision (during T7):** at 320 dp and 200 % "Recebidas" is wider than a third of the row, and Flutter would break the word. When any label does not fit its share, the options stack full width (UI_GUIDELINES §2.1; the #14 preview also wraps the filters). Tests: "the options stack full width" / "share one row".

**Flaky, not caused here:** `singer_room_notifier_test.dart` "Sair leaves… (REH-56)" failed once under the full suite, passed 3/3 alone and in the next full run.

**Tests**: widget
**Gate**: quick

---

### T8: SearchField reaches 48 dp and grows with the font [x]

**Where**: `lib/presentation/widgets/search_field.dart`
**What**: Minimum height `minTouchTarget` instead of 44 fixed.
**Depends on**: T7
**Requirement**: LAY-11, LAY-12, LAY-17

**Done when**:

- [x] Passes the T1 matrix; `COMPONENTS.md` updated
- [x] Quick gate passes

**Note (during T8):** the box alone was not enough: the inner `TextField` was a 32 dp tap target, so the field's decoration also gets the 48 dp minimum; the placeholder wraps (up to 3 lines) instead of being cut at 200 %.

**Tests**: widget
**Gate**: quick

---

### T9: StatusPill grows with the font [x]

**Where**: `lib/presentation/widgets/status_pill.dart`
**What**: Minimum height instead of 44 fixed (not tappable, so no 48 dp rule).
**Depends on**: T8
**Requirement**: LAY-12

**Done when**:

- [x] Passes the T1 matrix with a long status; `COMPONENTS.md` updated
- [x] Quick gate passes

**Note (during T9):** the minimum height landed in T3; this task adds the matrix test (red with a fixed height: "text cut at the bottom") and the docs.

**Tests**: widget
**Gate**: quick

---

### T10: MuteSoloToggle reaches 48 dp [x]

**Where**: `lib/presentation/widgets/mute_solo_toggle.dart`
**What**: Each toggle ≥ 48 × 48 dp.
**Depends on**: T9
**Requirement**: LAY-11, LAY-12, LAY-17

**Done when**:

- [x] Passes the T1 matrix; `COMPONENTS.md` updated
- [x] Quick gate passes

**Note (during T10):** the size landed in T2. A single letter fits 48 dp at 200 %, so the fixed square stays; the matrix test is red with a 44 dp toggle (`androidTapTarget`).

**Tests**: widget
**Gate**: quick

---

### T11: VoicePartBadge scales with the font [x]

**Where**: `lib/presentation/widgets/voice_part_badge.dart`
**What**: Badge size follows the system text scale so the letter stays inside it.
**Depends on**: T10
**Requirement**: LAY-12, LAY-13

**Done when**:

- [x] At scale 2.0 the badge is ≥ 2× its 1.0 size and the letter's box is inside the badge; passes the T1 matrix
- [x] Build gate passes

**Tests**: widget
**Gate**: build

---

## Verifier iteration 1 fix tasks

Verifier iteration 1 (`validation.md`): FAIL, no product bug; 4 of 18 mutants survived (M10, M11, M16, M18).

### T12: Self-test that the matrix names labeledTapTarget [x]

**What**: a 48×48 tappable without a label makes `expectLayoutMatrix` fail naming `labeledTapTarget` (kills M11). M10 (dropping `iOSTapTarget`) is recorded as redundant: a target under 44 dp always fails the 48 dp Android check first.
**Where**: `test/helpers/layout_matrix_test.dart`
**Depends on**: None (Phase 3 complete)
**Requirement**: LAY-16

**Done when**:

- [x] Test fails with `labeledTapTarget` removed from the helper, passes with it

**Tests**: widget
**Gate**: quick

---

### T13: Scaffold tests pin the safe area, the keyboard edge and the title ceiling at 1.3 [x]
**What**: LAY-04 with a 34 dp bottom safe area (kills M18); LAY-02 asserts the field ends above the keyboard (kills M16 alone); LAY-03 asserts the footer sits right above the keyboard; LAY-06 also at 1.3.
**Where**: `test/presentation/widgets/cantae_scaffold_test.dart`
**Depends on**: T12
**Requirement**: LAY-02, LAY-03, LAY-04, LAY-06

**Done when**:

- [x] Each strengthened test fails on its mutant and passes on the real code
- [x] Quick gate passes

**Tests**: widget
**Gate**: quick

---

### T14: Spec LAY-11 matches the tappable components [x]

**What**: remove `StatusPill` and `RoomPersonRow` from LAY-11 (neither is tappable; T-phase scope note), keep `StatusPill` in LAY-12.
**Where**: `.specs/features/layout-base/spec.md`
**Depends on**: T13
**Requirement**: LAY-11

**Done when**:

- [x] `validate_spec.py` passes

**Tests**: none
**Gate**: build

---

## Verifier iteration 2 fix task

Verifier iteration 2 (`validation.md`): FAIL, no product bug; M11, M16, M18 killed, M10 accepted as equivalent. Survivor F1: dropping `androidTapTarget` from the helper passes, because the only tap self-test (30×30) also fails iOS 44 dp; with F1, a 44 dp `NavPill` or `MuteSoloToggle` goes unnoticed.

### T15: Self-test that the matrix names androidTapTarget [x]

**What**: a labeled 46×46 tappable (passes iOS 44, fails Android 48) makes `expectLayoutMatrix` fail naming `androidTapTarget` (kills F1, F1b).
**Where**: `test/helpers/layout_matrix_test.dart`
**Depends on**: None (Phase 4 complete)
**Requirement**: LAY-16, LAY-11

**Done when**:

- [x] Test fails with `androidTapTarget` removed from the helper, passes with it

**Tests**: widget
**Gate**: quick

---

## Verifier iteration 3 fix task

Verifier iteration 3 (`validation.md`): FAIL, no product bug; F1/F1b killed. Survivor G3: deleting the "cut at the side" check in `expectTextNotCut` kept all tests green. Iteration limit reached: escalated to the user.

### T16: Self-test that expectTextNotCut catches a word broken mid-word [x]

**What**: `Text('Contralto')` in a 40 dp box must make `expectTextNotCut` fail with "cut at the side" (kills G3).
**Where**: `test/helpers/layout_matrix_test.dart`
**Depends on**: None (Phase 5 complete)
**Requirement**: LAY-12

**Done when**:

- [x] Test fails with the side check removed, passes with it

**Tests**: widget
**Gate**: quick

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | None (phase order) | start of Phase 2 | ✅ |
| T4 | T3 | T3 → T4 | ✅ |
| T5 | None (phase order) | start of Phase 3 | ✅ |
| T6 | T5 | T5 → T6 | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | T8 | T8 → T9 | ✅ |
| T10 | T9 | T9 → T10 | ✅ |
| T11 | T10 | T10 → T11 | ✅ |
| T12 | None (phase order) | start of Phase 4 | ✅ |
| T13 | T12 | T12 → T13 | ✅ |
| T14 | T13 | T13 → T14 | ✅ |
| T15 | None (phase order) | start of Phase 5 | ✅ |
| T16 | None (phase order) | start of Phase 6 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | Test helper | widget | widget | ✅ |
| T2 | Theme tokens | none | none | ✅ |
| T3 | Shared widget | widget | widget | ✅ |
| T4 | Screen | widget | widget | ✅ |
| T5–T11 | Shared widget | widget | widget | ✅ |
