# Layout Matrix Coverage Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Design**: none (Design skipped: no new component or pattern; reuses `expectLayoutMatrix`)
**Status**: Done (awaiting verification)

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute. Guidelines found: `CLAUDE.md` (Testing Rules), `AGENTS.md` §5 and §7, `docs/design/UI_GUIDELINES.md` §2.1, `test/helpers/layout_matrix.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| --- | --- | --- | --- | --- |
| Presentation screen / sheet | widget (layout matrix) | Every state named by LMX-01..LMX-19 runs the 24-combination matrix; title and footer button labels checked with `expectTextNotCut` (LMX-20); loaded screens use `settle: true` (LMX-24) | `test/presentation/screens/<screen>/<screen>_test.dart` | `flutter test <file>` |
| Layout fix found by the matrix | widget (layout matrix, red first) | The failing matrix case is red before the fix and green after | same file as the screen's matrix test | `flutter test <file>` |
| Dead code removal | none | build gate only (analyze + full suite) | - | build gate |

## Gate Check Commands

> Generated from codebase (`.github/workflows/ci.yml`) - confirm before Execute. Local runs set `TEMP=D:\tmp_cantae_flutter` (drive C: is nearly full).

| Gate Level | When to Use | Command |
| --- | --- | --- |
| Quick | After each screen task | `flutter test test/presentation/screens/<screen>/<file>_test.dart` |
| Full | After the last task of a phase | `flutter test` |
| Build | After T1 and at the end | `dart format --output=none --set-exit-if-changed . && flutter analyze && python scripts/check_layers.py && flutter test` |

---

## Execution Plan

### Phase 1: Remove dead code

```
T1
```

### Phase 2: Library and solo screens

T12 and T13 were added while doing T2 (see their notes).

```
T12 → T13 → T2 → T3 → T4 → T5 → T6
```

### Phase 3: Import, privacy and room screens

```
T7 → T8 → T9 → T10 → T11
```

### Phase 4: ui-reviewer fixes

Added after the ui-reviewer pass on 2026-12-28 (one severity-3 finding, several severity 1).

```
T14 → T15 → T16 → T17 → T18 → T19 → T20
```

---

## Task Breakdown

### T1: Delete ComingSoonScreen

**What**: Remove `ComingSoonScreen`, its test and any l10n key used only by it.
**Where**: `lib/presentation/screens/coming_soon/coming_soon_screen.dart` (delete)
**Depends on**: None
**Reuses**: -
**Requirement**: LMX-22, LMX-23

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `grep -r ComingSoon lib test` finds nothing
- [x] Keys used only by the screen are gone from `app_pt.arb` and the generated files are regenerated
- [x] Gate check passes: build gate
- [x] Test count: 3261 (3264 minus the 3 coming-soon tests), all passing

**Tests**: none
**Gate**: build

**Commit**: `refactor(ui): remove the unused ComingSoonScreen`

---

### T12: prepare hook in the layout matrix

**What**: `expectLayoutMatrix` takes an async `prepare` that reaches the state to check (taps, typing) in every cell before the checks.
**Where**: `test/helpers/layout_matrix.dart`
**Depends on**: None
**Reuses**: -
**Requirement**: LMX-01, LMX-13, LMX-15

Added during T2: onboarding steps 2 and 3, the chosen conflict option and the typed "APAGAR" are private state reached only by taps, and the matrix pumped a fresh widget per cell with no way to tap.

**Tools**:

- MCP: NONE
- Skill: NONE

**Done when**:

- [x] `prepare` runs in all 24 cells, before the checks (helper tests red first)
- [x] Gate check passes: quick (`flutter test test/helpers/layout_matrix_test.dart`)
- [x] Test count: 14 helper tests (12 + 2), all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(layout): reach a tapped state before the matrix checks`

---

### T13: FooterButtonPair component

**What**: Secondary + primary footer buttons side by side at 1:2 while both labels fit, else stacked full width with the primary below.
**Where**: `lib/presentation/widgets/footer_button_pair.dart`
**Depends on**: T12
**Reuses**: `SecondaryButton`, `PrimaryButton`, `CantaeSpacing.space2`
**Requirement**: LMX-01, LMX-20, LMX-21

Added during T2: at 320 dp and 200 % "Voltar" needs 82 dp and gets 67; an even split cuts "Continuar". User decision (2026-12-28): stack, primary below.

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux`

**Done when**:

- [x] Failure modes listed first, then the widget, then its tests (red first)
- [x] `COMPONENTS.md` documents it
- [x] Gate check passes: quick (`flutter test test/presentation/widgets/footer_button_pair_test.dart`)
- [x] Test count: 5 tests, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `feat(widgets): add FooterButtonPair, stacked when a label would be cut`

---

### T2: Matrix for the Primeiro uso

**What**: Matrix test for onboarding steps 1, 2 and 3.
**Where**: `test/presentation/screens/onboarding/onboarding_screen_test.dart`
**Depends on**: T13
**Reuses**: `expectLayoutMatrix`, `expectTextNotCut`, the file's fakes
**Requirement**: LMX-01, LMX-20, LMX-25

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

Found by the matrix, fixed red first: the footer cut "Voltar" at 320 dp and 200 % (now `FooterButtonPair`, T13); step 3 opened at step 2's scroll, its title above the screen (each step now has its own scroll view).

**Done when**:

- [x] Three matrix tests (one per step) pass; any fix made red first (LMX-21 if behavior would change)
- [x] Gate check passes: quick
- [x] Test count: 15 in the file (12 + 3), all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(onboarding): check every step in the layout matrix`

---

### T3: Matrix for the Detalhe da música

**What**: Matrix tests for the complete song (custom naipe + pending-cut banner) and the incomplete song.
**Where**: `test/presentation/screens/song_detail/song_detail_screen_test.dart`
**Depends on**: T2
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-02, LMX-03, LMX-20, LMX-24

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

No layout fault found. The helper now names the cell when a check in `prepare` fails (one helper test, red first); the custom naipe row is reached by scrolling, since the list builds it lazily at 130 % and up.

**Done when**:

- [x] Two matrix tests pass; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 2, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(song-detail): check complete and incomplete songs in the layout matrix`

---

### T4: Matrix for the Editor de letra

**What**: Matrix tests for editing with marked lines, empty, the save-error banner and marking while playing (LMX-26, added: it swaps the footer).
**Where**: `test/presentation/screens/lyrics_editor/lyrics_editor_screen_test.dart`
**Depends on**: T3
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-04, LMX-05, LMX-06, LMX-26, LMX-20, LMX-24

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

No layout fault found.

**Done when**:

- [x] Four matrix tests pass; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 4, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(lyrics): check the editor states in the layout matrix`

---

### T5: Matrix for the Modo solo

**What**: Matrix tests for ready (tracks + lyrics) and the read error.
**Where**: `test/presentation/screens/solo_player/solo_player_screen_test.dart`
**Depends on**: T4
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-07, LMX-08, LMX-20, LMX-24, LMX-25

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

Found by the matrix, fixed red first: "Metrônomo" cut at 320 dp and 200 % in the loop · metronome row. `FooterButtonPair` gained `secondFlex` (1 for two equal buttons; params renamed `first`/`second`) and the row now stacks like the onboarding footer (user rule of T13). Gap 12 → 8, the pair's.

**Done when**:

- [x] Two matrix tests pass; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 2, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(solo): check ready and error states in the layout matrix`

---

### T6: Matrix for the Histórico de ensaios

**What**: Matrix tests for the list, empty and read-error states.
**Where**: `test/presentation/screens/history/rehearsal_history_screen_test.dart`
**Depends on**: T5
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-09, LMX-10, LMX-11, LMX-20, LMX-24

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

Found by the matrix, fixed red first: the empty state's title cut "registrado" at 320 dp and 200 %. User decision (2026-12-28): the `EmptyState` title stops at 1.6× (UI_SPEC "títulos até 1,6×"), registered in DESIGN_SYSTEM §3. Full gate at the end of phase 2: 3286 tests, analyze clean.

**Done when**:

- [x] Three matrix tests pass; any fix made red first
- [x] Gate check passes: quick, then full (end of phase 2)
- [x] Test count: file count + 3, all passing

**Tests**: widget
**Gate**: full

**Commit**: `test(history): check list, empty and error states in the layout matrix`

---

### T7: Matrix for Importar .cantae

**What**: Matrix test for the invalid-package state.
**Where**: `test/presentation/screens/package_import/package_import_screen_test.dart`
**Depends on**: None
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-12, LMX-20, LMX-24

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

Found by the matrix, fixed red first: at 320 dp and 200 % the `EmptyState` actions had a fixed 54 height and cut the wrapped "Escolher outro pacote"; they are now `PrimaryButton`/`SecondaryButton`, which grow. The taller block then overflowed the import body, which does not scroll; it now sits in a `SliverFillRemaining`, as the Biblioteca does (a `LayoutBuilder` inside `EmptyState` broke the Biblioteca's intrinsic sizing, so the scroll stays per screen).

**Done when**:

- [x] One matrix test passes; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 1, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(import): check the invalid package state in the layout matrix`

---

### T8: Matrix for the folha de conflito

**What**: Matrix test with "Substituir a minha" chosen and its warning visible.
**Where**: `test/presentation/screens/package_import/package_conflict_sheet_test.dart`
**Depends on**: T7
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-13, LMX-20

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

No layout fault found; the choice is a constructor value, so no `prepare` was needed.

**Done when**:

- [x] One matrix test passes; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 1, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(import): check the conflict sheet in the layout matrix`

---

### T9: Matrix for Seus dados

**What**: Matrix tests for the computed storage and the second delete step with "APAGAR" typed.
**Where**: `test/presentation/screens/privacy/your_data_screen_test.dart`
**Depends on**: T8
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-14, LMX-15, LMX-20, LMX-24

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

Found by the matrix, fixed red first: the `ConfirmSheet` title cut "confirmação" at 320 dp and 200 %. Same rule as the `EmptyState` decision (UI_SPEC "títulos até 1,6×"): the title stops at 1.6×, registered in DESIGN_SYSTEM §3. The list builds the actions lazily at large font, so `prepare` scrolls to them.

**Done when**:

- [x] Two matrix tests pass; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 2, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(privacy): check storage and the final delete step in the layout matrix`

---

### T10: Matrix for the Tela do Visitante

**What**: Matrix tests for audio released and playing with lyrics, no song, and the load-failure banner.
**Where**: `test/presentation/screens/room_visitor/visitor_room_screen_test.dart`
**Depends on**: T9
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-16, LMX-17, LMX-18, LMX-20, LMX-25

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

No layout fault found.

**Done when**:

- [x] Three matrix tests pass; any fix made red first
- [x] Gate check passes: quick
- [x] Test count: file count + 3, all passing

**Tests**: widget
**Gate**: quick

**Commit**: `test(visitor): check the visitor states in the layout matrix`

---

### T11: Matrix for the folha do nome na sala

**What**: Matrix test with the name empty and the hint visible.
**Where**: `test/presentation/screens/room/display_name_sheet_test.dart`
**Depends on**: T10
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-19, LMX-20

**Tools**:

- MCP: NONE
- Skill: `flutter-ui-ux` (only if a fix is needed)

No layout fault found. Build gate: the full run caught `studio_screen_test` asserting "no `PrimaryButton`" on the empty Studio, broken by `EmptyState` now using `PrimaryButton`; the assertion now names the one primary action (separate commit).

**Done when**:

- [x] One matrix test passes; any fix made red first
- [x] Gate check passes: quick, then build (end of feature)
- [x] Test count: file count + 1, all passing

**Tests**: widget
**Gate**: build

**Commit**: `test(room): check the name sheet in the layout matrix`

---

### T14: Solo error banners move into the scroll area

**What**: Move "Trecho recusado" and "Metrônomo desligado" from the fixed footer to the body, under the title; matrix test with both banners shown.
**Where**: `lib/presentation/screens/solo_player/solo_player_screen.dart`, its test, `docs/design/UI_SPEC.md` §6.12
**Depends on**: None
**Reuses**: `expectLayoutMatrix` (`prepare`), the file's fakes
**Requirement**: LMX-27

Red first: with the banners in the footer, 320×640 at 200 % overflows by 73 px. The loop is marked at 0:00: at 0:41 the thin "4" and "1" of the Geist Mono time read 2.19:1 in `textContrast` at pixel ratio 1 (antialiasing, the color is `colors.text`).

**Done when**:

- [x] Matrix test red before the move, green after
- [x] UI_SPEC §6.12 places the banners in the content
- [x] Gate check passes: quick

**Tests**: widget
**Gate**: quick

**Commit**: `fix(solo): move the error banners out of the footer`

---

### T15: FooterButtonPair gives both buttons the same height

**What**: Side by side, both children are laid out at the taller child's height.
**Where**: `lib/presentation/widgets/footer_button_pair.dart`, its test
**Depends on**: T14
**Reuses**: none
**Requirement**: LMX-29

**Done when**:

Red first: side by side at 360 dp and 130 %, "Marcar início do loop" wraps and "Metrônomo" sat 4 dp lower and shorter.

- [x] Failure-mode test red first, green after
- [x] Gate check passes: quick

**Tests**: widget
**Gate**: quick

**Commit**: `fix(widgets): give both footer buttons the same height`

---

### T16: Matrix for the Studio empty and missing-source states

**What**: Full matrix for the empty Studio and the "fonte sumiu" state.
**Where**: `test/presentation/screens/studio/studio_screen_test.dart`
**Depends on**: T15
**Reuses**: `expectLayoutMatrix`, the file's fakes
**Requirement**: LMX-28

**Done when**:

No layout fault found: both states pass all 24 combinations ("Áudio indisponível" fits under the 1.6× title cap at 320 dp).

- [x] Two matrix tests pass; any fix made red first
- [x] Gate check passes: quick

**Tests**: widget
**Gate**: quick

**Commit**: `test(studio): check the empty and missing-source states in the layout matrix`

---

### T17: Docs for the title caps and stacking order

**What**: UI_GUIDELINES §2.1 points to the DESIGN_SYSTEM §3 ceilings list instead of "exceção única"; COMPONENTS records the stacking order of `ConfirmSheet` (safe action below, in the thumb zone) and `EmptyState` (in the body, primary first); the 1.6 title cap becomes one theme constant.
**Where**: `docs/design/UI_GUIDELINES.md`, `docs/design/COMPONENTS.md`, `docs/design/DESIGN_SYSTEM.md`, `lib/presentation/theme/`, `empty_state.dart`, `confirm_sheet.dart`
**Depends on**: T16
**Reuses**: none
**Requirement**: LMX-20

**Done when**:

The constant also replaced a third copy found in the "Escolher música" sheet, which is now listed in DESIGN_SYSTEM §3.

- [x] Docs updated; no literal 1.6 left in widgets
- [x] Gate check passes: build (end of feature)

**Tests**: none
**Gate**: build

**Commit**: `docs(design): record the title caps and stacking order`

---

### T18: A new solo error scrolls its banner into view

**What**: The ui-reviewer re-review (sev. 2) found the banner out of view when the list is scrolled down: the footer tap seemed to do nothing. A new error jumps the lazy list to the top and brings the banner into view. Not a toast: `Toast` always shows a check icon.
**Where**: `lib/presentation/screens/solo_player/solo_player_screen.dart`, its test
**Depends on**: T17
**Reuses**: `Scrollable.ensureVisible`
**Requirement**: LMX-30

Red first: at 360×640, scrolled to the bottom, "Metrônomo desligado" was not hit-testable. A non-lazy body was tried and dropped: rows behind the footer then failed `textContrast`.

- [x] Test red first, green after
- [x] Gate check passes: quick

**Tests**: widget
**Gate**: quick

**Commit**: `fix(solo): scroll a new error banner into view`

---

### T19: Page title cap constant and LMX-29 strength

**What**: The 1.375 page-title cap becomes `CantaeTypography.pageTitleMaxScale` (CantaeScaffold, Entrar em sala; the latter listed in DESIGN_SYSTEM §3); fix the profile comment that says 1.6×; the LMX-29 test also checks the wrapped label is not cut.
**Where**: `lib/presentation/theme/cantae_typography.dart`, `cantae_scaffold.dart`, `room_join_screen.dart`, `profile_screen.dart`, `footer_button_pair_test.dart`, `docs/design/DESIGN_SYSTEM.md`
**Depends on**: T18
**Reuses**: none
**Requirement**: LMX-29

- [x] No literal 1.375 left in widgets; LMX-29 test checks the label
- [x] Gate check passes: build (end of feature)

**Tests**: widget
**Gate**: build

**Commit**: `refactor(theme): one constant for the page title cap`

---

### T20: LMX-30 covers both sources and 200 % font

**What**: Verifier iteration 3 (FAIL, LMX-30): mutants M9 (loop half of the trigger dropped) and M10 (`ensureVisible` dropped) survived. The test now runs both errors at 360×640 / 1.0 and 320×640 / 2.0 with Geist. M9 is killed. M10 still survives at 320/200 %: the jump to the top alone shows the banner, so the `ensureVisible` step and its key were removed. Approved by the user as a fourth iteration on 2026-12-28.
**Where**: `test/presentation/screens/solo_player/solo_player_screen_test.dart`, `lib/presentation/screens/solo_player/solo_player_screen.dart`
**Depends on**: T19
**Reuses**: none
**Requirement**: LMX-30

Not changed: the ui-reviewer's "same kind, new text" case cannot happen (one message per kind). A repeated loop refusal while its banner is already open and scrolled away does not jump, since the state does not change; left as is.

- [x] Both sources and both scales tested; M9 killed
- [x] Gate check passes: build (end of feature)

**Tests**: widget
**Gate**: build

**Commit**: `test(solo): cover both error sources and 200 % font in LMX-30`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3 → Phase 4

Phase 1:  T1
Phase 2:  T12 → T13 → T2 → T3 → T4 → T5 → T6
Phase 3:  T7 → T8 → T9 → T10 → T11
Phase 4:  T14 → T15 → T16 → T17 → T18 → T19 → T20
```

## Task Granularity Check

| Task | Scope | Status |
| --- | --- | --- |
| T1 | 1 screen removed | ✅ Granular |
| T2–T11 | 1 test file (+ the screen it covers, if a fix is needed) | ✅ Granular |
| T14–T16 | 1 screen or widget + its test | ✅ Granular |
| T17 | docs + one constant | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| --- | --- | --- | --- |
| T1 | None | none | ✅ Match |
| T12 | None | none | ✅ Match |
| T13 | T12 | T12 → T13 | ✅ Match |
| T2 | T13 | T13 → T2 | ✅ Match |
| T3 | T2 | T2 → T3 | ✅ Match |
| T4 | T3 | T3 → T4 | ✅ Match |
| T5 | T4 | T4 → T5 | ✅ Match |
| T6 | T5 | T5 → T6 | ✅ Match |
| T7 | None | none | ✅ Match |
| T8 | T7 | T7 → T8 | ✅ Match |
| T9 | T8 | T8 → T9 | ✅ Match |
| T10 | T9 | T9 → T10 | ✅ Match |
| T11 | T10 | T10 → T11 | ✅ Match |
| T14 | None | none | ✅ Match |
| T15 | T14 | T14 → T15 | ✅ Match |
| T16 | T15 | T15 → T16 | ✅ Match |
| T17 | T16 | T16 → T17 | ✅ Match |
| T18 | T17 | T17 → T18 | ✅ Match |
| T19 | T18 | T18 → T19 | ✅ Match |
| T20 | T19 | T19 → T20 | ✅ Match |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| --- | --- | --- | --- | --- |
| T1 | Dead code removal | none | none | ✅ OK |
| T12 | Test helper | widget | widget | ✅ OK |
| T13 | Shared widget | widget | widget | ✅ OK |
| T2–T11 | Presentation screen test (+ layout fix) | widget | widget | ✅ OK |
| T14–T16 | Presentation screen / shared widget | widget | widget | ✅ OK |
| T17 | Docs + theme constant | none | none | ✅ OK |
