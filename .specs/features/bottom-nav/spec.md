# Bottom navigation (barra inferior) Specification

Issues #9 (barra inferior com ícones) and #10 (voltar do sistema fecha o app). Stage 4 of epic #16.

## Problem Statement

The Biblioteca is the only hub: the profile is an avatar at the top, and the room actions sit in the Library footer. Every route is a sibling of `/` opened with `goNamed`, so the stack holds one page and the Android system back on Detalhe, Perfil or Importar closes the app instead of going back (#10, severity 3). The design docs (UI_SPEC §6.2, §6.2c, §6.13; UI_GUIDELINES §2.2) already describe three tabs (Biblioteca, Ensaiar, Perfil) that the code does not have.

## Goals

- [ ] Three tabs in a bottom bar, as the docs describe, each keeping its own state.
- [ ] System back and the "‹" pill return to the screen that opened the current one, on every second-level screen.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| A general "Histórico" tab | Needs a new screen; history stays per song (`/song-history/:id`). |
| Scroll to top when the active tab is tapped | The bar shows only at tab roots (DEC-1), so a tab is already at its start. Deferred. |
| Final place of "Nova música" | Issue #14 (stage 5). |
| Visual redesign of the screens | Stage 5 (#8 rest, #14). |
| Backup and package export screens | §6.14/§6.15 are not built yet. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| DEC-1: bar on second-level screens (Detalhe, Faixas, Alinhar, Letra, Histórico, Modo solo, Importar, Editar perfil, Privacidade) | Hidden: these screens cover the bar; back returns to the tab | UI_GUIDELINES §2.2 ("telas de primeiro nível"); the Detalhe footer keeps its room | y (user, 2026-12-22) |
| DEC-2: system back at the root of Ensaiar or Perfil | Opens the Biblioteca tab; back at the Biblioteca root leaves the app | Material 3 home-tab pattern | y (user, 2026-12-22) |
| Tabs, order, labels and contents | Biblioteca, Ensaiar, Perfil, as UI_SPEC §6.2, §6.2c and §6.13 already say | Decided with the docs in stage 2 (layout-base) | y |
| Icons | Material outlined icons, filled when active: library (`library_music`), rehearse (`groups`), profile (`person`) | Icon + label + filled shape = active state not by color alone | n (agent default) |
| Where the rooms open | Criar sala, Entrar em sala and the room screens cover the bar, like second-level screens; leaving a room still lands on the Biblioteca (UI_SPEC §6.10 "Saída") | Rooms are closed flows (UI_GUIDELINES §2.2) | n (agent default) |
| Room discovery on the Ensaiar tab | Runs only while the Ensaiar tab is the visible screen | The indexed stack keeps the tab alive; scanning the network in the background wastes battery | n (agent default) |
| Back from Criar sala / Entrar em sala | Returns to the screen that opened it (Ensaiar, or the Detalhe for "Ensaiar em grupo") | Same rule as every second-level screen | n (agent default) |
| Deep links and the onboarding redirect | Keep working: no name → onboarding; after onboarding → Biblioteca tab | PRF-01/02 must not regress | n (agent default) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Bottom bar ⭐ MVP

**User Story**: As a singer, I want the main places of the app in a bar at the bottom so that I reach them with my thumb in one tap.

**Why P1**: Issue #9; the docs already assume the tabs.

**Acceptance Criteria**:

1. NAV-01: The app SHALL show, at the bottom of each tab root, a bar with three destinations in this order: "Biblioteca", "Ensaiar", "Perfil", each with an icon and a label that is always visible.
2. NAV-02: WHEN a destination is tapped THEN the app SHALL show that tab's root screen.
3. NAV-03: WHEN the person leaves a tab and comes back THEN the tab SHALL keep its state (the Biblioteca search text and filter as they were).
4. NAV-04: The active destination SHALL be marked by its filled icon and indicator besides its color, and the screen reader SHALL read it as the selected tab.
5. NAV-05: WHILE the onboarding, a second-level screen (DEC-1), Criar sala, Entrar em sala, a room screen or the Studio is showing, the bar SHALL NOT show.
6. NAV-06: WHILE the system font is at 200 % on a 320 dp screen, the bar SHALL show every label uncut, with each destination at least 48 dp tall.
7. NAV-07: WHEN the app opens with a saved name THEN it SHALL open on the Biblioteca tab.

**Independent Test**: widget/route test: tap "Perfil" → Perfil root with the bar, "Perfil" selected; tap "Biblioteca" → the search typed before is still there.

---

### P1: Ensaiar tab ⭐ MVP

**User Story**: As a singer, I want one place to create or join a room so that the Biblioteca shows only my songs.

**Why P1**: The room actions leave the Biblioteca (UI_SPEC §6.2, §6.2c).

**Acceptance Criteria**:

1. NAV-08: The Ensaiar tab SHALL show the title "Ensaiar", the sentence "Ensaie com o grupo no mesmo Wi‑Fi. Cada um ouve o próprio naipe no fone.", the section "Salas neste Wi‑Fi" with one `RoomTile` per room found (Mestre and song, no code), and a footer with [S] "Entrar com código" and [P] "Criar sala".
2. NAV-09: WHEN "Criar sala" is tapped THEN the app SHALL open Criar sala with no song chosen.
3. NAV-10: WHEN "Entrar com código" is tapped THEN the app SHALL open Entrar em sala with no room chosen.
4. NAV-11: WHEN a `RoomTile` is tapped THEN the app SHALL open Entrar em sala with that room chosen.
5. NAV-12: WHILE no room has been found the tab SHALL show the same states as Entrar em sala: "Procurando…", "Nenhuma sala neste Wi‑Fi" with "Procurar de novo", and "Sem acesso à rede local" with "Abrir ajustes".
6. NAV-13: WHILE the Ensaiar tab is not the visible screen, room discovery SHALL be stopped.

**Independent Test**: tap "Ensaiar" → title, sentence and both buttons; tap "Criar sala" → Criar sala; back → Ensaiar.

---

### P1: Biblioteca and Perfil as tabs ⭐ MVP

**User Story**: As a singer, I want the Biblioteca to hold only my songs and the Perfil to be its own tab so that each screen has one job.

**Why P1**: The avatar and the room footer move to the tabs (UI_SPEC §6.2, §6.13).

**Acceptance Criteria**:

1. NAV-14: The Biblioteca SHALL have no avatar and no "Entrar em sala" / "Criar sala" footer; "Importar" SHALL stay at the top.
2. NAV-15: WHEN "Entrar em sala" is tapped on the empty Biblioteca card THEN the app SHALL show the Ensaiar tab.
3. NAV-16: The Perfil tab root SHALL have no "‹" back pill.

**Independent Test**: Biblioteca with songs has no avatar and no room footer; empty Biblioteca → "Entrar em sala" → Ensaiar tab.

---

### P1: System back goes back (#10) ⭐ MVP

**User Story**: As an Android user, I want the system back to return to the previous screen so that the app does not close by surprise.

**Why P1**: Severity 3 (F6, user control and freedom).

**Acceptance Criteria**:

1. NAV-17: WHEN system back is pressed on a second-level screen THEN the app SHALL show the screen that opened it (Detalhe → Biblioteca; Faixas, Alinhar, Letra, Histórico, Modo solo, Studio → Detalhe; Importar → Biblioteca; Editar perfil, Privacidade → Perfil; Criar sala, Entrar em sala → Ensaiar or the Detalhe that opened them).
2. NAV-18: WHEN system back is pressed at the root of the Ensaiar or Perfil tab THEN the app SHALL show the Biblioteca tab (DEC-2).
3. NAV-19: WHEN system back is pressed at the root of the Biblioteca THEN the app SHALL leave (the system closes it).
4. NAV-20: The "‹" pill of a second-level screen SHALL go to the same screen as system back.
5. NAV-21: WHILE a screen asks before leaving (unsaved changes, Studio draft, leaving a room), system back SHALL keep asking first.

**Independent Test**: route test: Biblioteca → Detalhe → system back → Biblioteca; Perfil → system back → Biblioteca.

---

## Edge Cases

- NAV-22: IF the app starts without a saved name THEN it SHALL open the onboarding without the bar, and after "Começar" the Biblioteca tab.
- NAV-23: WHEN a room ends (the Mestre closes it, 30 min idle, the return fails) THEN the app SHALL land on the Biblioteca tab with the toast UI_SPEC §6.10 already names.
- NAV-24: IF a second-level route is opened directly (deep link, test) THEN system back SHALL go to its parent screen, not leave the app.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| NAV-01 | P1: Bar | T4 | Implemented |
| NAV-02 | P1: Bar | T4 | Implemented |
| NAV-03 | P1: Bar | T4 | Implemented |
| NAV-04 | P1: Bar | T4 | Implemented |
| NAV-05 | P1: Bar | T4 | Implemented |
| NAV-06 | P1: Bar | T4 | Implemented |
| NAV-07 | P1: Bar | T4 | Implemented |
| NAV-08 | P1: Ensaiar | T1, T2 | Implemented |
| NAV-09 | P1: Ensaiar | T1 | Implemented |
| NAV-10 | P1: Ensaiar | T1 | Implemented |
| NAV-11 | P1: Ensaiar | T3 | Implemented |
| NAV-12 | P1: Ensaiar | T2 | Implemented |
| NAV-13 | P1: Ensaiar | T2 | Implemented |
| NAV-14 | P1: Tabs | T6 | Implemented |
| NAV-15 | P1: Tabs | T6 | Implemented |
| NAV-16 | P1: Tabs | T6 | Implemented |
| NAV-17 | P1: Back | T5 | Implemented |
| NAV-18 | P1: Back | T4 | Implemented |
| NAV-19 | P1: Back | T4 | Implemented |
| NAV-20 | P1: Back | T5 | Implemented |
| NAV-21 | P1: Back | T5 | Implemented |
| NAV-22 | Edge | T4 | Implemented |
| NAV-23 | Edge | T5 | Implemented |
| NAV-24 | Edge | T5 | Implemented |

**Coverage:** 24 total, 24 mapped to tasks.

Implicit dimensions: state-transition integrity → NAV-03, NAV-17..21; external dependency (local network) → NAV-12, NAV-13; input validation, idempotency, auth, rate limits, data lifecycle, observability, concurrency N/A because the feature only changes navigation between existing screens.

---

## Success Criteria

- [ ] On Android, system back never closes the app from a second-level screen (manual check on a device).
- [ ] Every tab reachable in one tap from any tab root.
