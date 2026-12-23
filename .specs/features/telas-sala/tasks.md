# Telas da sala Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/telas-sala/spec.md`
**Design**: none (layout and text source only; the spec, UI_SPEC §6.9/§6.10 and the approved preview are the design)
**Branch**: `feature/telas-sala`
**Status**: Done (fix round 3 after Verifier iteration 2 FAIL and ui-reviewer round 2 REJECTED: T15–T20; T21 user decision 2026-12-23, the controls win at 640 dp and 200 %; fix round 4 after ui-reviewer round 3 REJECTED and Verifier iteration 3 FAIL: T22–T25)

**Rules for every task:** tests assert spec outcomes, not code; a text moved to the ARB keeps its words (SAL-13), so the existing tests that read it stay unchanged; new ARB keys are prefixed `masterRoom…`, `singerRoom…`, `roomLoop…` and sit beside the room keys, not at the end of the file (the parallel feature appends there); colors and sizes only from `theme/`; every bug found gets a red regression test in the fix commit.

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7, `UI_GUIDELINES.md` §2.1, `test/helpers/layout_matrix.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Providers (texts only) | unit (existing) | SAL-12, SAL-13: existing notifier tests green with the same words; guard test passes with the file off the `redesign` list | `test/presentation/providers/...`, `test/presentation/l10n/ui_literal_guard_test.dart` | `flutter test <files>` |
| Room widgets | widget | the AC the widget carries (SAL-06 ≥ 56 dp, SAL-09 current line in view) | `test/presentation/widgets/...` | `flutter test <file>` |
| Room screens | widget | SAL-01..11, SAL-14 (existing tests green), SAL-15 (Visitor tests green); `expectLayoutMatrix` at 4 sizes × 3 scales × 2 themes | `test/presentation/screens/room_*/...` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task of a phase | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Texts to the ARB

```
T1 → T2 → T3 → T4 → T5
```

### Phase 2: Room widgets

```
T6 → T7
```

### Phase 3: Room layouts

```
T8 → T9
```

### Phase 4: Fix round (Verifier gaps 1–4, ui-reviewer findings)

```
T10 → T11 → T12 → T13 → T14
```

### Phase 5: Fix round 3 (ui-reviewer round 2, Verifier iteration 2)

```
T14 → T15 → T16 → T17 → T18 → T19 → T20 → T21
```

### Phase 6: Fix round 4 (ui-reviewer round 3, Verifier iteration 3)

```
T21 → T22 → T23 → T24 → T25 → T26
```

---

## Task Breakdown

### T1: Loop control texts to the ARB [x]

**What**: `MasterLoopControl` reads its labels, reason and caption from the ARB (`l10nPtBr`, a plain class); off the guard's `redesign` list.
**Where**: `lib/presentation/providers/master_loop_control.dart`
**Depends on**: None
**Requirement**: SAL-12, SAL-13

**Done when**:

- [x] No UI literal in the file; the guard test passes without it on the list
- [x] Existing master room notifier and screen tests green, unchanged

**Tests**: unit (existing tests + guard)
**Gate**: quick

---

### T2: Master room notifier texts to the ARB [x]

**What**: `MasterRoomState` getters read `l10nPtBr`; `MasterRoomNotifier` toasts read `ref.read(l10nProvider)`; off the `redesign` list.
**Where**: `lib/presentation/providers/master_room_notifier.dart`
**Depends on**: T1
**Requirement**: SAL-12, SAL-13

**Done when**:

- [x] No UI literal in the file; the guard test passes without it on the list
- [x] Existing master room notifier and screen tests green, unchanged

**Tests**: unit (existing tests + guard)
**Gate**: quick

---

### T3: Singer room notifier texts to the ARB [x]

**What**: `SingerRoomState` getters read `l10nPtBr`; `SingerRoomNotifier` toasts read `ref.read(l10nProvider)`; off the `redesign` list.
**Where**: `lib/presentation/providers/singer_room_notifier.dart`
**Depends on**: T2
**Requirement**: SAL-12, SAL-13

**Done when**:

- [x] No UI literal in the file; the guard test passes without it on the list
- [x] Existing singer room notifier and screen tests green, unchanged

**Tests**: unit (existing tests + guard)
**Gate**: quick

---

### T4: Sala do Mestre texts to the ARB [x]

**What**: every text of `master_room_screen.dart` from `context.l10n`; "N pedidos para entrar" as an ARB plural with `=0`; off the `redesign` list. No layout change.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T3
**Requirement**: SAL-12, SAL-13

**Done when**:

- [x] No UI literal in the file; the guard test passes without it on the list
- [x] Existing master room screen tests and Visitor tests green, unchanged

**Tests**: widget (existing tests + guard)
**Gate**: quick

---

### T5: Tela do Cantor texts to the ARB [x]

**What**: every text of `singer_room_screen.dart` from `context.l10n`; off the `redesign` list (the list keeps only the parallel feature's files).
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T4
**Requirement**: SAL-12, SAL-13

**Done when**:

- [x] No UI literal in the file; the guard test passes without it on the list
- [x] Existing singer room screen tests green, unchanged

**Tests**: widget (existing tests + guard)
**Gate**: build (end of phase)

---

### T6: Naipe options at least 56 dp tall [x]

**What**: `SegmentedControl` takes an optional `minSegmentHeight` (default 48, unchanged elsewhere); `NaipeSelector` passes 56, in a row and stacked. COMPONENTS.md `SegmentedControl` and `NaipeSelector` updated.
**Where**: `lib/presentation/widgets/naipe_selector.dart`
**Depends on**: None (phase order)
**Requirement**: SAL-06 (≥ 56 dp)

**Done when**:

- [x] Every `NaipeSelector` option is ≥ 56 dp tall in a row and when stacked
- [x] Existing `NaipeSelector` and `SegmentedControl` tests green

**Tests**: widget
**Gate**: quick

---

### T7: Current lyric line kept in view [x]

**What**: `LyricView` takes `keepCurrentInView` (default off): when the current line changes, it scrolls its scroll view so the line is fully visible, at once (no animation). COMPONENTS.md `LyricView` updated.
**Where**: `lib/presentation/widgets/lyric_view.dart`
**Depends on**: T6
**Requirement**: SAL-09 (current line stays visible)

**Done when**:

- [x] In a scroll area shorter than the lyrics, each new current line ends fully inside the viewport
- [x] Off (the default), the scroll position does not move
- [x] Existing `LyricView` and Modo solo tests green

**Tests**: widget
**Gate**: build (end of phase)

---

### T8: Sala do Mestre layout [x]

**What**: top line "Encerrar" (destructive tonal) · "Sala 4827"; the requests button full width below it; only the middle scrolls (header, summary, loop bar, "Trocar música", banners, "Pessoas / Letra", list or lyrics, then naipe, mix and metronome row); fixed footer (25-min warning, "Trecho recusado", controls, "Silenciar", reason, primary) that scrolls inside itself, bottom first, when taller than half the screen. UI_SPEC §6.9 updated (DEC-1).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: None (phase order)
**Requirement**: SAL-01, SAL-02, SAL-03, SAL-04, SAL-05, SAL-11, SAL-14, SAL-15

**Done when**:

- [x] "Encerrar" left and "Sala 4827" right on the top line; not in the footer; the requests button below the top line opens the sheet (SAL-01)
- [x] Footer order by position: warning + "Manter aberta", "Trecho recusado", controls, "Silenciar", reason, primary (SAL-02)
- [x] Naipe, mix and the list are in the scrolling area; "Silenciar" and the primary are not (SAL-03)
- [x] With 8 people, primary and "Silenciar" fully on screen at the four sizes at 100 % and 130 % (SAL-04)
- [x] "Encerrar" and system back show "Encerrar a sala?" (SAL-05, existing tests)
- [x] `expectLayoutMatrix` passes (SAL-11); existing master and Visitor tests green (SAL-14, SAL-15)

**Tests**: widget
**Gate**: quick

---

### T9: Tela do Cantor layout [x]

**What**: top line and header (song, "Mestre: Marina", progress) fixed above; the banners and the lyrics in the only scroll area, the current line kept in view; fixed footer with "Seu naipe", mix, metronome row, "Silenciar", "Reconectar agora" or the rejoin pair, scrolling inside itself when taller than half the screen; below 700 dp smaller gaps; the song title smaller than the current line. UI_SPEC §6.10 updated.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T8
**Requirement**: SAL-06, SAL-07, SAL-08, SAL-09, SAL-10, SAL-11, SAL-14

**Done when**:

- [x] Footer holds the naipe (options ≥ 56 dp), mix, metronome row when on, "Silenciar"; offline "Reconectar agora"; rejoin failed "Sair" + "Pedir para entrar de novo" (SAL-06)
- [x] Only the lyrics area scrolls; header and progress stay above it (SAL-07)
- [x] The current line is the largest text and "Próxima é sua" sits above the line it announces (SAL-08)
- [x] Below 700 dp, one previous line; the current line stays fully visible as the song advances (SAL-09)
- [x] Naipe, mix and "Silenciar" fully on screen at the four sizes at 100 % and 130 % (SAL-10)
- [x] `expectLayoutMatrix` passes (SAL-11); existing singer tests green (SAL-14)

**Tests**: widget
**Gate**: build (end of phase and feature)

---

### T10: Room size tokens [x]

**What**: `CantaeSpacing.roomOptionHeight` (56), `roomActionHeight` (56), `buttonIcon` (20) and `compactScreenHeight` (700) replace the literals in `naipe_selector.dart` and `singer_room_screen.dart`; DESIGN_SYSTEM.md §4 lists them.
**Where**: `lib/presentation/theme/cantae_spacing.dart`
**Depends on**: None (phase order)
**Requirement**: AGENTS §3 (no literal sizes), ui-reviewer severity 1

**Done when**:

- [x] The tokens exist with their documented values; no 56 or 700 literal left in the two files

**Tests**: unit
**Gate**: quick

---

### T11: Button icon and room height [x]

**What**: `PrimaryButton` and `TonalButton` take an optional `icon` (before the label, out of semantics) and an optional `minHeight`; COMPONENTS.md updated.
**Where**: `lib/presentation/widgets/buttons.dart`
**Depends on**: T10
**Requirement**: UI_SPEC §6.9 "com ícone", COMPONENTS room footer 56 dp

**Done when**:

- [x] The icon shows before the label and the screen reader reads only the label
- [x] `minHeight` raises the button's minimum height

**Tests**: widget
**Gate**: quick

---

### T12: Naipe option with letter and name [x]

**What**: each `NaipeSelector` option shows the letter on top and the full name below in caption, wrapping, inside the 56 dp option; when the names' words do not fit one row, the options go to a 2 x 2 grid or stack (none chosen) or collapse to the choice + "Trocar". `SegmentedOption.sublabel` and the even-split grid in `SegmentedControl`. The singer screen's SAL-10 loop measures with the real Geist font (a nested group, so the fake-font SAL-11 matrices stay strict). COMPONENTS.md and UI_SPEC §6.10 updated.
**Where**: `lib/presentation/widgets/naipe_selector.dart`, `lib/presentation/widgets/segmented_control.dart`
**Depends on**: T11
**Requirement**: SAL-06, UI_SPEC "Naipe sempre com cor, letra e nome"

**Done when**:

- [x] At 320, 360 and 390 dp at 100 % the four SATB options show letter and name
- [x] No name breaks mid-word; when a word does not fit, the options form a grid, stack or collapse
- [x] A name that does not fit, with a choice, shows the choice and "Trocar"

**Tests**: widget
**Gate**: quick

---

### T13: Master room footer fits with 8 people [x]

**What**: a shared `RoomLayout` (top block, middle, footer) sizes the footer to the room left after the top block and a minimum middle, instead of a fixed share; the requests button is a live region; the primary (play / pause icon) and "Silenciar" (speaker icon) are 56 dp; below 700 dp "Silenciar" sits beside the primary. SAL-04 extended to `MasterRoomControls` and measured with the real Geist font (with the fake test font the two disabled reasons alone take 8 lines at 320 dp 130 %; the fake-font SAL-11 matrix still checks overflow and tap targets).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T12
**Requirement**: SAL-02, SAL-04, SAL-11

**Done when**:

- [x] With 8 people, `MasterRoomControls`, "Silenciar" and the primary are whole at the 4 sizes at 100 % and 130 %
- [x] The requests button is a live region
- [x] Primary and "Silenciar" are ≥ 56 dp with their icons
- [x] Layout matrix passes

**Tests**: widget
**Gate**: quick

---

### T14: Cantor lyrics never crushed [x]

**What**: the Cantor uses `RoomLayout` with a minimum lyrics height that holds a whole two-line current line at the current scale (one line above 130 %); the footer gives way first and scrolls inside itself. Below 700 dp the compact mode collapses the naipe to the choice + "Trocar" (`NaipeSelector.collapsed`), hides "Seu naipe", puts "Silenciar" on the metronome row's line (up to 130 %) or beside "Reconectar agora", tightens the current-line card (`LyricView.compact`), uses `listTitle` for the song name and puts the progress times on the bar's line (`PlaybackProgress.compact`, up to 130 %). `LyricView.currentLineHeight` measures the minimum. "Reconectar agora" and "Silenciar" 56 dp with icons. Bug found: "Sair" (`NavPill`) filled the top line, so the status always took a second line; the screen wraps it in `IntrinsicWidth` (regression test). SAL-09 reworded, SAL-10 extended. Committed together with T13: both move the room screens onto the shared `RoomLayout` and `RoomSilenceButton`, and either alone leaves the other screen's tests red.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`, `lib/presentation/widgets/lyric_view.dart`, `lib/presentation/widgets/playback_progress.dart`, `lib/presentation/widgets/naipe_selector.dart`
**Depends on**: T13
**Requirement**: SAL-06, SAL-09, SAL-10, SAL-11

**Done when**:

- [x] With real two-line lyrics, the current line is whole in the lyrics area at the 4 sizes at 100 % and 130 %, with the metronome on, offline, and with a chosen naipe
- [x] Naipe, mix and "Silenciar" are whole on screen in the same states (metronome on included)
- [x] Compact mode below 700 dp is tested against a 844 dp screen (Verifier M15)
- [x] Layout matrix passes; full gate green

**Tests**: widget
**Gate**: build (end of feature)

---

### T15: Naipe change stays one tap while the options fit [x]

**What**: Drop the height-based collapse (sev 3, FUNDAMENTOS M1): after a choice the options stay on one line; the choice + "Trocar" only when they do not fit one line or, measured after layout, open they make the Cantor's fixed footer scroll. UI_SPEC §6.10, COMPONENTS and SAL-09 updated; item 7 user decision recorded in the spec.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T14
**Requirement**: SAL-09, SAL-10

**Done when**:

- [x] At 320×640 and 360×640, 100 %, four naipes with one chosen: all options on one line, no "Trocar"
- [x] SAL-10 loops still green (the measured collapse keeps the controls whole)

**Tests**: widget
**Gate**: quick

---

### T16: Primary widest; "Silenciar" beside it below 700 dp tested [x]

**What**: In compact mode the primary takes `flex: 2` beside "Silenciar" on the Mestre and beside "Reconectar agora" on the Cantor (sev 1); tests for both arrangements (Verifier gaps 1 and 2).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T15
**Requirement**: SAL-04, SAL-06

**Done when**:

- [x] Below 700 dp "Silenciar" sits on the primary's line on both screens, the primary wider
- [x] At 844 dp "Silenciar" sits above the primary

**Tests**: widget
**Gate**: quick

---

### T17: Closing warning fixed above the Mestre footer [x]

**What**: The 25-min warning and "Manter sala aberta" leave the footer scroll for a fixed strip in the top block (sev 2).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T16
**Requirement**: SAL-02, SAL-11

**Done when**:

- [x] Warning and "Manter sala aberta" whole at every size and scale, also with a request and a refused loop

**Tests**: widget
**Gate**: quick

---

### T18: Footer scroll cue and options in view [x]

**What**: A visible scrollbar while a room footer scrolls; "Trocar" brings the options into view; with no naipe chosen the options show first, offline too (sev 2).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T17
**Requirement**: SAL-06, SAL-10

**Done when**:

- [x] A scrollbar thumb shows when the footer scrolls
- [x] After "Trocar" every option is whole at 320×640 130 %
- [x] Offline with no naipe the options are whole at 320/360×640 100 %

**Tests**: widget
**Gate**: quick

---

### T19: Current line whole at 200 % [x]

**What**: The lyrics minimum is the measured height of the real current line at the lyrics width; on short phones above 130 % the title and master line scroll with the lyrics and the footer keeps only the naipe choice and "Silenciar" fixed; measured limits reported where the screen cannot hold them (sev 3, Verifier gap 3).
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T18
**Requirement**: SAL-09, SAL-10

**Done when**:

- [x] Real-font SAL-09 loop at 2.0 passes at the 4 sizes; SAL-10 at 2.0 passes at 844 and 960 dp; the 640 dp limit is measured and documented
- [x] `RoomLayout` ignoring `minMiddle` fails a test

**Tests**: widget
**Gate**: quick

---

### T20: Validation round 3 gate [x]

**What**: Full gate, docs and traceability for T15–T19.
**Where**: `.specs/features/telas-sala/`
**Depends on**: T19
**Requirement**: SAL-01..15

**Done when**:

- [x] Full gate green

**Tests**: widget
**Gate**: build

---

### T21: The controls win at 640 dp and 200 % [x]

**What**: User decision 2026-12-23. On the Cantor, when the space is short, the naipe choice and "Silenciar" (and "Reconectar agora") sit in a fixed footer slot that gets its height first (`RoomLayout.footerFixed`, `RoomPanelPart`); the mix scrolls above them; the progress keeps only the bar (`PlaybackProgress.showTimes`, times in its semantics, ARB `songPositionOf`), measured after layout; the lyrics take the rest, scroll inside and keep the top of the current line in view.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`, `lib/presentation/screens/room_master/master_room_screen.dart`, `lib/presentation/widgets/playback_progress.dart`
**Depends on**: T20
**Requirement**: SAL-09, SAL-10

**Done when**:

- [x] Real-font tests at 320×640 and 360×640 at 200 %: naipe and "Silenciar" whole, no times on the progress but its semantics carry them, top of the current line inside the lyrics area (written red first)
- [x] The 844/960 dp and 100/130 % tests pass unchanged; full gate green

**Tests**: widget
**Gate**: build

---

### T22: The mix is reachable: one whole mix before the lyrics [x]

**What**: ui-reviewer round 3 sev 4: with `footerFixed`, `RoomLayout` reserved `minMiddle` before the scrolling footer, so the mix got a 0 dp scroll area at 640 dp (200 %, and 130 % with no naipe, the metronome on or offline). Now the scrolling footer gets `minFooter` (one whole measured `MixSlider`) before `minMiddle`; if even that does not fit, the mix joins the fixed rows (`RoomListeningPanel.mixFixed`). Real-font reachability tests over the 4 sizes, 100/130/200 % and 4 states (no naipe, naipe chosen, metronome on, offline), with a long last line.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`, `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T21
**Requirement**: SAL-10

**Done when**:

- [x] The reachability tests fail before the change (14 red) and pass after
- [x] The existing room tests pass unchanged

**Tests**: widget
**Gate**: quick

---

### T23: Naipe change in one tap wherever the options fit [x]

**What**: ui-reviewer round 3 sev 3: in split mode the naipe collapsed whenever the mix's scrolling part scrolled. Now it collapses only when the options stack (`NaipeSelector` on its own) or the fixed rows themselves scroll (`RoomLayout.fixedController`).
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T22
**Requirement**: SAL-10

**Done when**:

- [x] The reachability tests assert one tap where the options fit one line, red before the change

**Tests**: widget
**Gate**: quick

---

### T24: Verifier gaps M10 and M19 [x]

**What**: Tests: at 200 % "Mestre: Marina" scrolls inside the lyrics area and the progress does not, at 130 % the opposite (M10, SAL-09); the controls-win loop covers the no-naipe state with the `NaipeSelector` and "Silenciar" whole (M19, SAL-10).
**Where**: `test/presentation/screens/room_singer/singer_room_screen_test.dart`
**Depends on**: T23
**Requirement**: SAL-09, SAL-10

**Done when**:

- [x] Both tests pass

**Tests**: widget
**Gate**: quick

---

### T25: Validation round 4 gate [x]

**What**: Full gate, docs and traceability for T22–T24.
**Where**: `.specs/features/telas-sala/`
**Depends on**: T24
**Requirement**: SAL-09, SAL-10

**Done when**:

- [x] Full gate green

**Tests**: widget
**Gate**: build

---

### T26: Whole lines on tall screens in the reachability loop [x]

**What**: Verifier iteration 4 mutants N9 (lyrics minimum from one line, not the tallest) and N10 (`RoomLayout` ignores `minMiddle`) survived after round 4 exempted 390×844 / 200 %. The reachability loop now steps through every `longAve` line at heights of 700 dp or more and up to 130 %, and expects each card whole in the lyrics area. Test only.
**Where**: `test/presentation/screens/room_singer/singer_room_screen_test.dart`
**Depends on**: T25
**Requirement**: SAL-09

**Done when**:

- [x] The assertion passes on the real code and fails with N9 and with N10 (checked on scratch copies)

**Tests**: widget
**Gate**: quick

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | T3 | T3 → T4 | ✅ |
| T5 | T4 | T4 → T5 | ✅ |
| T6 | None (phase order) | start of Phase 2 | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | None (phase order) | start of Phase 3 | ✅ |
| T9 | T8 | T8 → T9 | ✅ |
| T10 | None (phase order) | start of Phase 4 | ✅ |
| T11 | T10 | T10 → T11 | ✅ |
| T12 | T11 | T11 → T12 | ✅ |
| T13 | T12 | T12 → T13 | ✅ |
| T14 | T13 | T13 → T14 | ✅ |
| T15 | T14 | T14 → T15 | ✅ |
| T16 | T15 | T15 → T16 | ✅ |
| T17 | T16 | T16 → T17 | ✅ |
| T18 | T17 | T17 → T18 | ✅ |
| T19 | T18 | T18 → T19 | ✅ |
| T20 | T19 | T19 → T20 | ✅ |
| T21 | T20 | T20 → T21 | ✅ |
| T22 | T21 | T21 → T22 | ✅ |
| T23 | T22 | T22 → T23 | ✅ |
| T24 | T23 | T23 → T24 | ✅ |
| T25 | T24 | T24 → T25 | ✅ |
| T26 | T25 | T25 → T26 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | Provider (texts) | unit (existing) | unit (existing + guard) | ✅ |
| T2 | Provider (texts) | unit (existing) | unit (existing + guard) | ✅ |
| T3 | Provider (texts) | unit (existing) | unit (existing + guard) | ✅ |
| T4 | Screen (texts) | widget | widget (existing + guard) | ✅ |
| T5 | Screen (texts) | widget | widget (existing + guard) | ✅ |
| T6 | Room widget | widget | widget | ✅ |
| T7 | Room widget | widget | widget | ✅ |
| T8 | Room screen | widget | widget | ✅ |
| T9 | Room screen | widget | widget | ✅ |
| T10 | Theme tokens | unit | unit | ✅ |
| T11 | Shared widget | widget | widget | ✅ |
| T12 | Room widget | widget | widget | ✅ |
| T13 | Room screen | widget | widget | ✅ |
| T14 | Room screen | widget | widget | ✅ |
| T15 | Room screen | widget | widget | ✅ |
| T16 | Room screen | widget | widget | ✅ |
| T17 | Room screen | widget | widget | ✅ |
| T18 | Room screen | widget | widget | ✅ |
| T19 | Room screen | widget | widget | ✅ |
| T20 | Room screen | widget | widget | ✅ |
| T21 | Room screen | widget | widget | ✅ |
| T22 | Room screen | widget | widget | ✅ |
| T23 | Room screen | widget | widget | ✅ |
| T24 | Room screen | widget | widget | ✅ |
| T25 | Room screen | widget | widget | ✅ |
| T26 | Room screen | widget | widget | ✅ |
