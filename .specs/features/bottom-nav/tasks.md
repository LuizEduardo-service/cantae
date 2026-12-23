# Bottom navigation Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/bottom-nav/spec.md`
**Design**: `.specs/features/bottom-nav/design.md`
**Branch**: `feature/bottom-nav`
**Status**: Draft (7 tasks, execution inline)

**Rules for every task:** tests first for new behavior (red, then green); each clause of a compound AC gets its own assertion (L-038); a guard test sets up the input the guard filters (L-064); a fixed order is asserted by position (L-065); when a boundary reuses a rule, test each refusal at the boundary (L-067); new UI text goes to `lib/l10n/app_pt.arb`; colors and sizes only from `theme/`; system back in tests is `tester.binding.handlePopRoute()`.

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7, `UI_GUIDELINES.md` §2.2.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Providers (`lib/presentation/providers/`) | unit | NAV-12, NAV-13, the active-room guard | `test/presentation/providers/...` | `flutter test <file>` |
| Screens and widgets | widget | NAV-01..16; `expectLayoutMatrix` for the bar and the Ensaiar tab | `test/presentation/...` | `flutter test <dir>` |
| Router | widget (route) | NAV-02, 03, 05, 07, 17..24: every second-level screen's back | `test/presentation/routing/...`, `test/e2e/...` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task of a phase, and T4 (routes touch every screen) | `dart format --set-exit-if-changed lib test && flutter analyze && python scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Ensaiar tab

```
T1 → T2 → T3
```

### Phase 2: Shell and back

```
T4 → T5 → T6
```

### Phase 3: Closing

```
T7
```

---

## Task Breakdown

### T1: Ensaiar screen, static part [x]

**What**: `RehearseScreen` with the title "Ensaiar", the sentence, the "Salas neste Wi‑Fi" heading and the footer [S] "Entrar com código" (→ `room-join`) and [P] "Criar sala" (→ `room-create`, no song).
**Where**: `lib/presentation/screens/rehearse/rehearse_screen.dart`
**Depends on**: None
**Requirement**: NAV-08 (texts and footer), NAV-09, NAV-10

**Done when**:

- [x] Title, sentence, heading and both buttons show, "Criar sala" the only primary
- [x] "Criar sala" opens room-create with no song; "Entrar com código" opens room-join with no room
- [x] `expectLayoutMatrix` passes

**Tests**: widget
**Gate**: quick

---

### T2: Room list on the Ensaiar tab [x]

**What**: `roomBrowserProvider` (search via `ActiveRoomNotifier.search()`, the same phases as Entrar em sala; never searches while a room is active); `RehearseScreen` lists `RoomTile`s and the states, searching only while `TickerMode` is on.
**Where**: `lib/presentation/providers/room_browser_notifier.dart`
**Depends on**: T1
**Requirement**: NAV-08 (list), NAV-12, NAV-13

**Done when**:

- [x] Rooms found show as tiles (Mestre and song, no code)
- [x] "Procurando…", "Nenhuma sala neste Wi‑Fi" + "Procurar de novo", and "Sem acesso à rede local" + "Abrir ajustes" each have a test
- [x] Tickers off → search stopped; on again → search restarted
- [x] With an active room, the browser does not search (and the room is not closed)

**Tests**: unit + widget
**Gate**: quick

---

### T3: Entrar em sala with a preselected room [x]

**What**: `room-join?room=<id>` opens Entrar em sala with that room selected once found; a tile on the Ensaiar tab opens it.
**Where**: `lib/presentation/providers/join_room_notifier.dart`
**Depends on**: T2
**Requirement**: NAV-11

**Done when**:

- [x] Tapping a tile on Ensaiar opens Entrar em sala with that room selected ("…na tela de <Mestre>.")
- [x] A preselected room that never appears leaves the selection empty

**Tests**: unit + widget
**Gate**: build (end of phase)

---

### T4: Navigation shell and nested routes [x]

**What**: `StatefulShellRoute.indexedStack` with Biblioteca, Ensaiar, Perfil; `AppShell` with the `NavigationBar` (icon + label, filled when active) and `PopScope` sending back to the Biblioteca tab; second-level routes as root-navigator children of their parent (design route table); tests that used old paths updated.
**Where**: `lib/presentation/routing/app_router.dart`
**Depends on**: None (phase order)
**Requirement**: NAV-01..07, NAV-18, NAV-19, NAV-22

**Done when**:

- [x] Bar shows Biblioteca, Ensaiar, Perfil in that order (by position), labels visible; active one selected for the screen reader
- [x] Tapping each destination shows its root; the Biblioteca search survives a trip to Perfil and back
- [x] No bar on onboarding, Detalhe, Criar sala, a room screen, Studio
- [x] Bar passes `expectLayoutMatrix` (320 dp / 200 %, 48 dp)
- [x] With a name, the app opens on the Biblioteca tab; without, onboarding then Biblioteca
- [x] Back at Ensaiar / Perfil root → Biblioteca; back at Biblioteca root → the app pops (route test)

**Tests**: widget (route)
**Gate**: build

---

### T5: Back on every second-level screen [ ]

**What**: route tests for system back and "‹" on each second-level screen; "Ensaiar em grupo" in the Detalhe pushes Criar sala; fix any pill whose target differs from back; a room ending lands on the Biblioteca tab.
**Where**: `test/presentation/routing/app_router_test.dart`
**Depends on**: T4
**Requirement**: NAV-17, NAV-20, NAV-21, NAV-23, NAV-24

**Done when**:

- [ ] For each pair in NAV-17, system back from the child shows the parent (one assertion per pair)
- [ ] "‹" goes where system back goes, for each screen that has one
- [ ] A screen with unsaved changes still asks on system back
- [ ] Opening a nested route directly then back shows its parent
- [ ] Closing a room lands on the Biblioteca tab with its toast

**Tests**: widget (route)
**Gate**: quick

---

### T6: Biblioteca and Perfil as tabs [ ]

**What**: Biblioteca without the avatar and the room footer, "Importar" at the top; the empty card's "Entrar em sala" opens the Ensaiar tab; Perfil root without a back pill.
**Where**: `lib/presentation/screens/library/library_screen.dart`
**Depends on**: T5
**Requirement**: NAV-14, NAV-15, NAV-16

**Done when**:

- [ ] Biblioteca with songs: no avatar, no "Entrar em sala" / "Criar sala"; "Importar" present
- [ ] Empty Biblioteca "Entrar em sala" → Ensaiar tab selected
- [ ] Perfil root has no "‹"
- [ ] Biblioteca still passes its layout matrix

**Tests**: widget
**Gate**: build (end of phase)

---

### T7: Docs [ ]

**What**: `docs/prd-cantae-ux-telas.md` §5 (map and the hub rule → three tabs); `UI_SPEC.md` (§6.2c tile → `room-join?room=`, §6.13 tab); `COMPONENTS.md` (`AppShell` bottom bar); AD-026 in `.specs/STATE.md` (shell + nested child routes, extends AD-012).
**Where**: `docs/`, `.specs/STATE.md`
**Depends on**: None (phase order)
**Requirement**: NAV-01 (documentation)

**Done when**:

- [ ] Docs describe the tabs and the back rule; build gate green

**Tests**: none (docs only)
**Gate**: build

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| ---- | ---------------------- | ------------- | ------ |
| T1 | None | start of Phase 1 | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | None (phase order) | start of Phase 2 | ✅ |
| T5 | T4 | T4 → T5 | ✅ |
| T6 | T5 | T5 → T6 | ✅ |
| T7 | None (phase order) | start of Phase 3 | ✅ |

## Test Co-location Validation

| Task | Code Layer | Matrix Requires | Task Says | Status |
| ---- | ---------- | --------------- | --------- | ------ |
| T1 | Screen | widget | widget | ✅ |
| T2 | Provider + screen | unit + widget | unit + widget | ✅ |
| T3 | Provider + screen | unit + widget | unit + widget | ✅ |
| T4 | Router | widget (route) | widget (route) | ✅ |
| T5 | Router | widget (route) | widget (route) | ✅ |
| T6 | Screens | widget | widget | ✅ |
| T7 | Docs | none | none | ✅ |
