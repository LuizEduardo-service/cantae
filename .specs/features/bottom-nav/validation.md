# Validation: bottom-nav

**Verdict:** PASS
**Result:** PASS

Independent Verifier (author != verifier). Evidence only: every claim below was checked against the code and by running the tests in an isolated worktree.

- **Diff range:** `5c4ddfd..HEAD` (2fc4480 → 85160c1, 8 commits, 42 files, +1802/−381)
- **Full suite at HEAD (isolated worktree):** `flutter test` → `+2882: All tests passed!`
- **Feature-relevant files (routing, nav bar, rehearse, room browser, join notifier, library, profile, lyrics, track align, room join, e2e):** `+262: All tests passed!`
- **Discrimination sensor:** 12 mutants, 10 killed, 2 survived (83 %)

## Per-requirement evidence

| Req | Expected outcome (spec) | Test that asserts it (file:line) | Verdict |
| --- | --- | --- | --- |
| NAV-01 | 3 destinations in order Biblioteca, Ensaiar, Perfil, with icon and label always shown | test/presentation/widgets/cantae_nav_bar_test.dart:25 (x order of labels); :37 (icons) | Pass |
| NAV-02 | Tap → that tab's root | test/presentation/routing/app_router_test.dart:272 (screen type + selectedIndex 2/1/0) | Pass |
| NAV-03 | Tab keeps state (search text) | app_router_test.dart:288 (controller text `'ave'` after Perfil → Biblioteca) | Pass |
| NAV-04 | Active tab = filled icon + indicator; read as selected | cantae_nav_bar_test.dart:37 (filled/outlined), :48 (isSelected true/false) | Pass (indicator itself not asserted; Material default) |
| NAV-05 | No bar on onboarding, second-level, room-create/join, room, Studio | app_router_test.dart:307-325 (song-detail, room-create, room-join, studio, profile-edit), :327 (room-host), :336 (onboarding) | Pass (partial list, see gap 4) |
| NAV-06 | 200 % / 320 dp: labels uncut, each destination ≥ 48 dp | cantae_nav_bar_test.dart:95 (layout matrix incl. 320 dp, 2.0); :75 (scale follows font) | Pass on labels; 48 dp not asserted (gap 3) |
| NAV-07 | Saved name → Biblioteca tab | app_router_test.dart:264 (LibraryScreen + selectedIndex 0) | Pass |
| NAV-08 | Title, sentence, "Salas neste Wi‑Fi", RoomTile (Mestre + song, no code), footer [S] Entrar com código / [P] Criar sala | test/presentation/screens/rehearse/rehearse_screen_test.dart:69, :84, :133 (no `\d{4}`) | Pass |
| NAV-09 | Criar sala, no song | rehearse_screen_test.dart:99 (`route:room-create:null`) | Pass |
| NAV-10 | Entrar em sala, no room | rehearse_screen_test.dart:109 (`route:room-join:null`) | Pass |
| NAV-11 | RoomTile → Entrar em sala with that room | rehearse_screen_test.dart:148 (`route:room-join:marina`); test/presentation/screens/room_join/room_join_screen_test.dart:203; test/presentation/providers/join_room_notifier_test.dart:169 | Pass |
| NAV-12 | Procurando… / Nenhuma sala + Procurar de novo / Sem acesso + Abrir ajustes | rehearse_screen_test.dart:162, :175, :189; test/presentation/providers/room_browser_notifier_test.dart:62, :76 | Pass |
| NAV-13 | Discovery stopped while Ensaiar is not visible | rehearse_screen_test.dart:208 (hand-built `TickerMode`); room_browser_notifier_test.dart:84, :99 | Weak: not tested through the real shell (gap 1, M3 survived) |
| NAV-14 | Library: no avatar, no room footer, Importar at top | test/presentation/screens/library/library_screen_test.dart:421 | Pass |
| NAV-15 | Empty card "Entrar em sala" → Ensaiar tab | library_screen_test.dart:436 (`route:rehearse`) | Pass |
| NAV-16 | Perfil root has no "‹" | test/presentation/screens/profile/profile_screen_test.dart:131 | Pass |
| NAV-17 | System back → opener, for all 13 second-level routes + Criar sala from Detalhe | app_router_test.dart:199-224 (table of 13), :241 (Detalhe → Criar sala → back → Detalhe) | Pass |
| NAV-18 | Back at Ensaiar/Perfil root → Biblioteca tab | app_router_test.dart:354, :366 | Pass |
| NAV-19 | Back at Biblioteca root leaves | app_router_test.dart:378 (`SystemNavigator.pop` called) | Pass |
| NAV-20 | "‹" goes where system back goes | app_router_test.dart:226 (room-create, room-join only) | Pass, narrow (gap 2, gap 5) |
| NAV-21 | Back still asks when a screen asks before leaving | test/presentation/screens/lyrics_editor/lyrics_editor_screen_test.dart:499; test/presentation/screens/track_align/track_align_screen_test.dart:505; studio_screen_test.dart:524; room_create_screen_test.dart:338; master_room_screen_test.dart:657; singer_room_screen_test.dart:473 | Pass (visitor room and song editor not covered, gap 6) |
| NAV-22 | No name → onboarding, no bar; after → Biblioteca tab | app_router_test.dart:336 | Pass |
| NAV-23 | Room ends → Biblioteca tab with toast | test/e2e/room_entry_flow_test.dart:176-184 (toast text + selectedIndex 0) | Pass for "Mestre closes" only (gap 7) |
| NAV-24 | Deep-linked second-level route → back to parent | app_router_test.dart:199-224 (each opened with `goNamed` directly) | Pass |

## Discrimination sensor

Isolated `git worktree` at `%TEMP%/cantae-verify-nav` from HEAD; one fault at a time, file restored after each run; worktree removed afterwards; `git status --porcelain` in the repo matched the (empty) baseline.

| # | Fault injected | Tests run | Result | Killed by |
| --- | --- | --- | --- | --- |
| M1 | `AppShell` PopScope `canPop: true` | app_router_test | Killed | NAV-18 Ensaiar/Perfil back tests |
| M2 | `goBranch(index)` without `initialLocation` | app_router_test, test/e2e | **Survived** | — (likely equivalent: the bar only shows at tab roots, so re-tapping the active tab is already at its root) |
| M3 | `AppShell` `TickerMode(enabled: true)` | app_router_test, rehearse, test/e2e | **Survived** | — (Overlay already disables tickers of covered routes once the transition ends; the shell's own `TickerMode` has no integration test) |
| M4 | `package-import` route without `parentNavigatorKey` | app_router_test, test/e2e | Killed | e2e song_package_flow / song_package_conflict (not by a NAV-05 test) |
| M5 | Criar sala `_leave` → `goNamed('library')` | app_router_test, room_create, e2e | Killed | NAV-17 room-create, NAV-20 pill, Detalhe → Criar sala |
| M6 | Lyrics PopScope `canPop: true` | lyrics_editor | Killed | NAV-21 lyrics test |
| M7 | `CantaeNavBar` without label-scale ceiling | cantae_nav_bar_test | Killed | NAV-06 layout matrix |
| M8 | Perfil icons swapped (outlined ↔ filled) | cantae_nav_bar_test, app_router_test | Killed | filled-icon test |
| M9 | `RoomBrowserNotifier.stop()` calls `_rooms.close()` | room_browser_notifier_test | Killed | "stop() does not close the discovery…", "with a room open…" |
| M10 | Empty Library "Entrar em sala" → `room-join` | library | Killed | NAV-15 |
| M11 | RoomTile tap drops `room` query param | rehearse | Killed | NAV-11 |
| M12 | Detalhe "Ensaiar em grupo" `goNamed` instead of `pushNamed` | app_router_test, song_detail | Killed | "Criar sala opened from the Detalhe goes back to it" |

## Gaps (ranked)

1. **NAV-13 not verified through the real shell.** lib/presentation/routing/app_shell.dart:209-210 sets `TickerMode(enabled: ModalRoute.isCurrentOf(context) ?? true)`, but the only test (test/presentation/screens/rehearse/rehearse_screen_test.dart:208) wraps `RehearseScreen` in a hand-built `TickerMode`. No test asserts that switching to another tab, or opening Entrar em sala over Ensaiar, stops the browser's search inside the `StatefulShellRoute`. M3 survived. Side effect not covered: a sheet or dialog over a tab root also makes `isCurrentOf` false and stops the search.
2. **"‹" on Entrar em sala says "Biblioteca" but goes to Ensaiar or the Detalhe.** lib/presentation/screens/room_join/room_join_screen.dart:94 (`label: 'Biblioteca'`, a hardcoded literal) with `onTap: () => context.pop()` at :95. The destination is right (NAV-20), but the label names the wrong screen.
3. **NAV-06 "each destination at least 48 dp tall" is never asserted.** test/presentation/widgets/cantae_nav_bar_test.dart:95-107 only checks labels are not cut. The height comes from the Material default.
4. **NAV-05 covers 6 of ~15 covered routes.** test/presentation/routing/app_router_test.dart:307-334 skips track-upload, track-align, lyrics, history, solo, song-create, package-import, your-data, room-member. M4 (import without root key) was killed only by the package e2e tests, not by a bar-hidden test.
5. **NAV-20 pill parity tested for 2 screens only** (app_router_test.dart:226-239). Other pills navigate with `goNamed` to the parent (e.g. song_detail_screen.dart:117, profile_edit_screen.dart:76, your_data_screen.dart:96). That reaches the same screen, but it is not tested against system back.
6. **NAV-21 not covered for the Visitante room or the song editor.** Both have a `PopScope` (visitor_room_screen.dart, song_editor_screen.dart), but no `handlePopRoute` test.
7. **NAV-23 asserts the tab only for "Mestre closes"** (test/e2e/room_entry_flow_test.dart:180). The 30-min idle and failed-return paths check the toast, not `selectedIndex == 0`.
8. **Spec and doc precision.** spec.md:155 still says "Coverage: 24 total, 0 mapped to tasks" while the table maps all 24. The app_shell.dart:186 comment ties "tapping the active tab returns it to its root" to NAV-04, which is about the active marker, and the behavior is deferred in Out of Scope (M2 is therefore equivalent).

None of these breaks a stated acceptance criterion. Gaps 1 and 2 are worth a follow-up task.

## validate_state.py

`py -3 C:/Users/Luize/.claude/skills/tlc-spec-driven/scripts/validate_state.py bottom-nav --root .`

```
validate_state: 0 error(s) across [bottom-nav]
exit=0
```

The script reads the verdict from the `# Validation` heading or a `**Result:**` line, so the `**Result:** PASS` line sits next to the Verdict line.
