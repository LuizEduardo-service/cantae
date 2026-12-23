# Bottom navigation Design

**Spec**: `.specs/features/bottom-nav/spec.md`
**Status**: Draft

---

## Architecture Overview

One `StatefulShellRoute.indexedStack` with three branches (Biblioteca `/`, Ensaiar `/rehearse`, Perfil `/profile`) draws the tab roots inside `AppShell`, which owns the `NavigationBar`. Every second-level screen is a **child route** of the screen that opens it, placed on the **root navigator** (`parentNavigatorKey: rootNavigatorKey`), so it covers the bar (DEC-1) and `goNamed` builds the whole stack: system back pops to the parent (#10, NAV-17, NAV-24). Onboarding and the room screens stay top-level routes outside the shell.

```mermaid
graph TD
    R[GoRouter root navigator] --> O[/onboarding/]
    R --> S[StatefulShellRoute.indexedStack + AppShell bar]
    S --> B0["/ Biblioteca"]
    S --> B1["/rehearse Ensaiar"]
    S --> B2["/profile Perfil"]
    B0 --> D["songs/:id Detalhe (root nav)"]
    D --> D1["tracks, align, lyrics, studio, history, solo"]
    B0 --> I["import, new-song (root nav)"]
    B1 --> C["create, join (root nav)"]
    B2 --> P["edit, data (root nav)"]
    R --> RM["/room/host, /room/member (top level)"]
```

**Approach chosen** (of two):

1. **Nested child routes, keep `goNamed` (recommended).** Route names do not change, so the ~60 `goNamed` calls and the screen tests' own routers keep working; paths move under their parent (`/songs/:id/align`). `go` to a nested route stacks its parents, so back works even from a deep link.
2. Keep flat routes and switch screens to `pushNamed`/`pop`. Touches every screen, and a deep link would still open a one-page stack (NAV-24 fails).

---

## Code Reuse Analysis

| Component | Location | How to Use |
| --------- | -------- | ---------- |
| `routerProvider`, `redirectFor` | `lib/presentation/routing/app_router.dart` | Restructure routes; redirect unchanged (`/` is still the Biblioteca) |
| `CantaeScaffold` | `lib/presentation/widgets/cantae_scaffold.dart` | Ensaiar root; footer stays above the bar |
| `JoinRoomNotifier` phases, `RoomTile`, banners | `providers/join_room_notifier.dart`, room_join widgets | Ensaiar reuses the phases and texts (NAV-12) |
| `ActiveRoomNotifier.search()` | `providers/active_room_notifier.dart:352` | Discovery for the Ensaiar list |
| `layout_matrix.dart` | `test/helpers/` | Bar at 320 dp / 200 % (NAV-06) |
| `app_router_test.dart` | `test/presentation/routing/` | Route and back tests (`tester.binding.handlePopRoute()` = system back) |

---

## Components

### AppShell (new)

- **Purpose**: tab roots plus the `NavigationBar` (Biblioteca, Ensaiar, Perfil).
- **Location**: `lib/presentation/routing/app_shell.dart`
- **Interfaces**: `AppShell({required StatefulNavigationShell shell})`; tap → `shell.goBranch(i, initialLocation: i == shell.currentIndex)`.
- **Back (DEC-2)**: `PopScope(canPop: shell.currentIndex == 0, onPopInvokedWithResult: → goBranch(0))`.
- **Reuses**: Material 3 `NavigationBar` themed from `CantaeColors` / `CantaeTypography` tokens; labels always shown; filled icon when selected.

### RehearseScreen (new, Ensaiar tab)

- **Purpose**: UI_SPEC §6.2c: title, sentence, "Salas neste Wi‑Fi" list, [S] Entrar com código, [P] Criar sala.
- **Location**: `lib/presentation/screens/rehearse/rehearse_screen.dart`
- **Discovery (NAV-13)**: a small `roomBrowserProvider` (autoDispose) that calls `ActiveRoomNotifier.search()` and exposes the same phases as Entrar em sala. The screen starts it while `TickerMode.of(context)` is on (the indexed stack turns tickers off for hidden branches and covered routes) and stops it when it goes off.
- **Tile tap (NAV-11)**: `goNamed('room-join', queryParameters: {'room': id})`.

### Entrar em sala gains a preselected room

- `RoomJoinScreen(initialRoom)` from `?room=`; `JoinRoomNotifier.start(displayName, select: id)` selects it once discovery finds it.

### Library and Profile edits

- Library: drop `_AvatarButton` and the room footer (NAV-14); empty card "Entrar em sala" → `goNamed('rehearse')` (NAV-15).
- Profile: no back pill (NAV-16).
- "‹" pills that go up one level keep `goNamed(<parent>)` (same target as back, NAV-20).

---

## Route table (names unchanged)

| Name | New path | Navigator |
| ---- | -------- | --------- |
| library | `/` | branch 0 |
| song-detail | `/songs/:id` | root |
| track-upload | `/songs/:id/tracks` | root |
| track-align | `/songs/:id/align` | root |
| lyrics-editor | `/songs/:id/lyrics` | root |
| studio | `/songs/:id/studio` | root |
| song-history | `/songs/:id/history` | root |
| solo-player | `/songs/:id/solo` | root |
| song-create | `/new-song` | root |
| package-import | `/import` | root |
| rehearse (new) | `/rehearse` | branch 1 |
| room-create | `/rehearse/create` | root |
| room-join | `/rehearse/join` | root |
| profile | `/profile` | branch 2 |
| profile-edit | `/profile/edit` | root |
| your-data | `/profile/data` | root |
| onboarding, room-host, room-member | unchanged | root |

"Ensaiar em grupo" in the Detalhe opens Criar sala with `pushNamed` so back returns to the Detalhe (NAV-17).

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| -------------- | -------- | ----------- |
| Discovery fails / permission denied | Same phases as Entrar em sala | "Nenhuma sala neste Wi‑Fi" / "Sem acesso à rede local" |
| Preselected room gone before it is found | Selection stays empty | The list shows the rooms found; the person picks again |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| ------- | -------------------- | ------ | ---------- |
| `ActiveRoomNotifier.search()` calls `close()` first, which leaves an active room | `active_room_notifier.dart:352-353` | The Ensaiar tab could drop a live room if it searched while one is open | `roomBrowserProvider` never searches while `activeRoomProvider` has a room; covered by a test |
| Paths change | screen tests with `location:` strings, e2e tests | Tests that navigate by path break | Update those tests in the routing task; names stay, so `goNamed` callers do not change |
| "‹" and back could differ (NAV-20) | the "‹" pills of the song screens already go to `song-detail` (`track_align_screen.dart`, `lyrics_editor_screen.dart`, `studio_screen.dart`); `library` is only the "Música não encontrada" exit | Low | The routing task's back tests check each pill against system back |

---

## Tech Decisions

| Decision | Choice | Rationale |
| -------- | ------ | --------- |
| Navigation shell | `StatefulShellRoute.indexedStack` + root-navigator child routes | Per-tab state (NAV-03), bar hidden on covered screens (DEC-1), back by stack (#10) |
| Discovery gate | `TickerMode` of the tab | The indexed stack already turns it off for hidden tabs and covered routes; no extra visibility plumbing |

Project-level: AD-026 (navigation shell and nested child routes) goes to `.specs/STATE.md`, extending AD-012.
