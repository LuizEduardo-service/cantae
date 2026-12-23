# Telas da sala Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/telas-sala/spec.md`
**Design**: none (layout and text source only; the spec, UI_SPEC §6.9/§6.10 and the approved preview are the design)
**Branch**: `feature/telas-sala`
**Status**: In Progress (9 tasks, execution inline by a delegated worker)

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

### T3: Singer room notifier texts to the ARB [ ]

**What**: `SingerRoomState` getters read `l10nPtBr`; `SingerRoomNotifier` toasts read `ref.read(l10nProvider)`; off the `redesign` list.
**Where**: `lib/presentation/providers/singer_room_notifier.dart`
**Depends on**: T2
**Requirement**: SAL-12, SAL-13

**Done when**:

- [ ] No UI literal in the file; the guard test passes without it on the list
- [ ] Existing singer room notifier and screen tests green, unchanged

**Tests**: unit (existing tests + guard)
**Gate**: quick

---

### T4: Sala do Mestre texts to the ARB [ ]

**What**: every text of `master_room_screen.dart` from `context.l10n`; "N pedidos para entrar" as an ARB plural with `=0`; off the `redesign` list. No layout change.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T3
**Requirement**: SAL-12, SAL-13

**Done when**:

- [ ] No UI literal in the file; the guard test passes without it on the list
- [ ] Existing master room screen tests and Visitor tests green, unchanged

**Tests**: widget (existing tests + guard)
**Gate**: quick

---

### T5: Tela do Cantor texts to the ARB [ ]

**What**: every text of `singer_room_screen.dart` from `context.l10n`; off the `redesign` list (the list keeps only the parallel feature's files).
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T4
**Requirement**: SAL-12, SAL-13

**Done when**:

- [ ] No UI literal in the file; the guard test passes without it on the list
- [ ] Existing singer room screen tests green, unchanged

**Tests**: widget (existing tests + guard)
**Gate**: build (end of phase)

---

### T6: Naipe options at least 56 dp tall [ ]

**What**: `SegmentedControl` takes an optional `minSegmentHeight` (default 48, unchanged elsewhere); `NaipeSelector` passes 56, in a row and stacked. COMPONENTS.md `SegmentedControl` and `NaipeSelector` updated.
**Where**: `lib/presentation/widgets/naipe_selector.dart`
**Depends on**: None (phase order)
**Requirement**: SAL-06 (≥ 56 dp)

**Done when**:

- [ ] Every `NaipeSelector` option is ≥ 56 dp tall in a row and when stacked
- [ ] Existing `NaipeSelector` and `SegmentedControl` tests green

**Tests**: widget
**Gate**: quick

---

### T7: Current lyric line kept in view [ ]

**What**: `LyricView` takes `keepCurrentInView` (default off): when the current line changes, it scrolls its scroll view so the line is fully visible, at once (no animation). COMPONENTS.md `LyricView` updated.
**Where**: `lib/presentation/widgets/lyric_view.dart`
**Depends on**: T6
**Requirement**: SAL-09 (current line stays visible)

**Done when**:

- [ ] In a scroll area shorter than the lyrics, each new current line ends fully inside the viewport
- [ ] Off (the default), the scroll position does not move
- [ ] Existing `LyricView` and Modo solo tests green

**Tests**: widget
**Gate**: build (end of phase)

---

### T8: Sala do Mestre layout [ ]

**What**: top line "Encerrar" (destructive tonal) · "Sala 4827"; the requests button full width below it; only the middle scrolls (header, summary, loop bar, "Trocar música", banners, "Pessoas / Letra", list or lyrics, then naipe, mix and metronome row); fixed footer (25-min warning, "Trecho recusado", controls, "Silenciar", reason, primary) that scrolls inside itself, bottom first, when taller than half the screen. UI_SPEC §6.9 updated (DEC-1).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: None (phase order)
**Requirement**: SAL-01, SAL-02, SAL-03, SAL-04, SAL-05, SAL-11, SAL-14, SAL-15

**Done when**:

- [ ] "Encerrar" left and "Sala 4827" right on the top line; not in the footer; the requests button below the top line opens the sheet (SAL-01)
- [ ] Footer order by position: warning + "Manter aberta", "Trecho recusado", controls, "Silenciar", reason, primary (SAL-02)
- [ ] Naipe, mix and the list are in the scrolling area; "Silenciar" and the primary are not (SAL-03)
- [ ] With 8 people, primary and "Silenciar" fully on screen at the four sizes at 100 % and 130 % (SAL-04)
- [ ] "Encerrar" and system back show "Encerrar a sala?" (SAL-05, existing tests)
- [ ] `expectLayoutMatrix` passes (SAL-11); existing master and Visitor tests green (SAL-14, SAL-15)

**Tests**: widget
**Gate**: quick

---

### T9: Tela do Cantor layout [ ]

**What**: top line and header (song, "Mestre: Marina", progress) fixed above; the banners and the lyrics in the only scroll area, the current line kept in view; fixed footer with "Seu naipe", mix, metronome row, "Silenciar", "Reconectar agora" or the rejoin pair, scrolling inside itself when taller than half the screen; below 700 dp smaller gaps; the song title smaller than the current line. UI_SPEC §6.10 updated.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T8
**Requirement**: SAL-06, SAL-07, SAL-08, SAL-09, SAL-10, SAL-11, SAL-14

**Done when**:

- [ ] Footer holds the naipe (options ≥ 56 dp), mix, metronome row when on, "Silenciar"; offline "Reconectar agora"; rejoin failed "Sair" + "Pedir para entrar de novo" (SAL-06)
- [ ] Only the lyrics area scrolls; header and progress stay above it (SAL-07)
- [ ] The current line is the largest text and "Próxima é sua" sits above the line it announces (SAL-08)
- [ ] Below 700 dp, one previous line; the current line stays fully visible as the song advances (SAL-09)
- [ ] Naipe, mix and "Silenciar" fully on screen at the four sizes at 100 % and 130 % (SAL-10)
- [ ] `expectLayoutMatrix` passes (SAL-11); existing singer tests green (SAL-14)

**Tests**: widget
**Gate**: build (end of phase and feature)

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
