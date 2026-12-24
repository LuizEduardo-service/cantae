# Room Low Screens Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/room-low-screens/spec.md`
**Design**: `.specs/features/room-low-screens/design.md`
**Branch**: `feature/room-low-screens`
**Status**: Done (all phases, fix tasks included)

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec. Guidelines found: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5, §7, `.specs/STATE.md` AD-005; confirmed lessons L-038/L-060 (one assertion per AC clause).

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Widget (`lyric_view.dart`, `nav_pill.dart`) | widget, failure modes first | RLS-01, RLS-18; one assertion per clause | `test/presentation/widgets/` | `flutter test <file>` |
| Screen (`singer_room_screen.dart`, `master_room_screen.dart`) | widget, Geist, layout matrix | RLS-02..13, RLS-19, RLS-20; the exact sizes/scales/states the ACs name | `test/presentation/screens/room_singer/`, `test/presentation/screens/room_master/` | `flutter test <dir>` |
| Infrastructure (`tcp_session_transport.dart`) | unit with real sockets, red-first regression | RLS-14, RLS-15 | `test/infrastructure/network/` | `flutter test <file>` |
| Whole suite stability | full suite × 10, log artifact | RLS-16 | `.specs/features/room-low-screens/stability.log` | full gate command, 10 times |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task of a phase | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`. Set `TEMP`/`TMP` to `D:\tmp_cantae_flutter` (drive C: is low on space).

---

## Execution Plan

### Phase 1: Tela do Cantor (sequential)

```
T1 → T2 → T3
```

### Phase 2: Sala do Mestre (sequential)

```
T4 → T5 → T6
```

### Phase 3: Rede (sequential)

```
T7 → T8
```

### Phase 4: NavPill (sequential)

```
T9
```

---

## Task Breakdown

### T1: Current line words stay in view [x]

**What**: `_ActiveLine` also keeps the line text in view after the card (design). `expectLineInLyrics` checks the text's top, not the card's; new matrix case "sem rede + metrônomo + naipe" at 320×640, 200%.
**Where**: `lib/presentation/widgets/lyric_view.dart`
**Depends on**: None
**Requirement**: RLS-01, RLS-02, RLS-03

**Done when**:

- [x] Failure modes listed in the test before the code
- [x] New case fails before the change and passes after

**Tests**: widget
**Gate**: quick

---

### T2: Cantor turns compact when the regular footer would scroll [x]

**What**: measured `_footerOverflow` flag (design); every compact decision on the screen uses the combined value. Tests: 390×844 at 115% and 130%, offline, no naipe → "Silenciar" and "Reconectar agora" whole without scrolling; 390×844 at 130%, offline, metronome, naipe → "Trocar" whole without scrolling; the flag stays stable over several frames.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T1
**Requirement**: RLS-05, RLS-06, RLS-07

**Done when**:

- [x] Failure modes listed in the test before the code
- [x] Both new cases fail before the change and pass after (item 5 reproduced with the long-line lyrics; item 4 did not reproduce on `08d89fc`+, its test stays as a guard)
- [x] Existing Cantor matrix and SAL tests stay green

**Tests**: widget
**Gate**: quick

---

### T3: Document the no-naipe exception [x]

**What**: UI_SPEC §6.10: before a naipe is chosen, in compact mode, the options win and the lyrics area may have no line; at 640 dp and 200 % the lyrics area may be shorter than one line, and then only the top of the words is guaranteed (RLS-02, user decision 2026-12-24). Screen test: 360×640 and 320×640 at 200%, no naipe → every option whole on screen.
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: T2
**Requirement**: RLS-04

**Done when**:

- [x] Test asserts every naipe option is whole in view
- [x] Build gate passes (end of phase)

**Tests**: widget
**Gate**: build

---

### T4: Mestre primary and "Silenciar" in the fixed rows [x]

**What**: split `_Footer` into scrolling part and fixed part; the fixed part goes to `RoomLayout.footerFixed` (design). Test: every matrix cell, worst case (25-min warning + 1 request + "Trecho recusado" + song) → primary and "Silenciar" whole without scrolling.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: None (Phase 1 done)
**Requirement**: RLS-08, RLS-13

**Done when**:

- [x] Failure modes listed in the test before the code
- [x] Worst-case test fails before the change at 320×640 200% and passes after
- [x] Existing Mestre tests (SAL-01..04) stay green

**Tests**: widget
**Gate**: quick

---

### T5: Warning before requests in the top block [x]

**What**: `_TopBlock` renders the 25-min warning and "Manter aberta" first, the requests button last. Tests: 640 dp height at 200% with warning + request → warning and "Manter aberta" whole without scrolling; the requests button is whole inside the block's scroll (reachable by scrolling, never clipped).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T4
**Requirement**: RLS-09, RLS-10, RLS-11

**Done when**:

- [x] Failure modes listed in the test before the code
- [x] Each clause has its own assertion (L-038)

**Tests**: widget
**Gate**: quick

---

### T6: "Trecho recusado" scrolled into view; UI_SPEC §6.9 [x]

**What**: when the refused banner appears, it is brought into view inside the scrolling footer. Tests: after a refused "Marcar fim do loop" at 320×640 and 360×640 (130%) and 390×844 (200%) the banner is whole in view. UI_SPEC §6.9 records the priority order (design mapping).
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`, `docs/design/UI_SPEC.md`
**Depends on**: T5
**Requirement**: RLS-12, RLS-09

**Done when**:

- [x] The three cases fail before the change and pass after
- [x] Build gate passes (end of phase)

**Tests**: widget
**Gate**: build

---

### T7: Peer reset during send ends the connection quietly [x]

**What**: systematic debugging first: reproduce the 10054 in a transport test (peer `destroy()` while a large send is in flight). If confirmed, `send` treats a `SocketException` on the live socket as peer closed (design); other errors propagate. If the reproduction shows another cause, STOP and report before changing code.
**Where**: `lib/infrastructure/network/tcp_session_transport.dart`
**Depends on**: None (Phase 2 done)
**Requirement**: RLS-14, RLS-15

**Done when**:

- [x] Regression test red before the fix, green after (red: `SocketException: Write failed ... errno = 10054`)
- [x] `closedConnections` emits the id exactly once
- [x] A non-socket error still propagates: by the typed `on SocketException` clause only; the transport has no seam to make a real socket throw anything else, so no test

**Tests**: unit
**Gate**: quick

---

### T8: Ten consecutive green full suites [x]

**What**: run the full test suite 10 times in a row; record each run's pass/fail and test count in `stability.log`. Any failure → back to T7 with the failing test's log.
**Where**: `.specs/features/room-low-screens/stability.log`
**Depends on**: T7
**Requirement**: RLS-16, RLS-17

**Done when**:

- [x] 10/10 runs green, log committed (3256 tests each, commit be60569)

**Tests**: none
**Gate**: build

---

### T9: NavPill hugs its label [x]

**What**: `NavPill` sizes to its content (min 48×48); remove the `IntrinsicWidth` around the Cantor's `NavPill`; COMPONENTS.md describes the width. Widget test: inside a 360 dp parent the pill is narrower than the parent and ≥ 48×48.
**Where**: `lib/presentation/widgets/nav_pill.dart`
**Depends on**: None (Phase 3 done)
**Requirement**: RLS-18, RLS-19, RLS-20, RLS-21

**Done when**:

- [x] Failure modes listed in the test before the code
- [x] Every screen matrix stays green (build gate)

**Tests**: widget
**Gate**: build

---

## Phase 5: Fixes from validation and ui-reviewer (sequential)

```
T10 → T11 → T12 → T13
```

### T10: Master scrolling footer keeps a minimum height [x]

**What**: ui-reviewer #1 (sev 2, regression from T4): with the 25-min warning at 640 dp height and 200%, the scrolling part of the master footer shrinks to 0 dp (320) / 41 dp (360), so loop, metronome and "Trecho recusado" cannot be reached. Give the scrolling footer a minimum (`minFooter`, about one control row) so the people list (`minMiddle`) gives way first. Test red first: worst case + warning at 320×640 and 360×640 200%, `MasterRoomControls` brought into view by scrolling is whole.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: None (Phase 4 done)
**Requirement**: RLS-10

**Done when**:

- [x] Test fails before the change and passes after (red: footer viewport 0 dp at 320, 9 dp at 360)
- [x] RLS-08 worst case still green
- Deviation: a control is ~150 dp tall at 200 %, so "whole" was replaced by "one touch target shown once scrolled to" at 360. At 320×640 200 % with the warning only ~45 dp remain for list + footer (top block 257, fixed rows 212): the footer gets all of it (33.5 dp viewport). Accepted by the user 2026-12-24. The ui-reviewer (round 2) showed the list gives way more widely: with the warning at 200 %, on 320 dp wide screens up to ~760 dp tall and at 360×640 (57 dp, under two rows) the people list and "Seu naipe" are out of reach until "Manter aberta". Accepted by the user 2026-12-24; UI_SPEC §6.9 says so.

**Tests**: widget
**Gate**: quick

---

### T11: A second refusal brings "Trecho recusado" back into view [x]

**What**: ui-reviewer #3 (sev 1): `_RefusedBanner` scrolls only on first build. A new refusal while the banner is still shown, after the Mestre scrolled away, must bring it back. Test red first.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T10
**Requirement**: RLS-12

**Done when**:

- [x] No change needed: the case cannot happen. After a refusal the loop button is back to "Marcar início do loop" and the next loop action clears `loopRefused` (`test/presentation/providers/master_room_notifier_test.dart:544-545`); a new refusal needs a new start first, so the banner always mounts again and its `initState` scrolls it into view (RLS-12 tests). The reviewer's second point (the banner pushes the loop button out at 320×640 130 %) has no room to fix: the viewport ends at y 515 and the controls start at y 539.

**Tests**: widget
**Gate**: quick

---

### T12: Singer layout matrix checks the settled layout [x]

**What**: ui-reviewer #2 (sev 1): the Cantor's `expectLayoutMatrix` checks the first frame, before the measured compact mode turns on. Run it on the settled layout.
**Where**: `test/presentation/screens/room_singer/singer_room_screen_test.dart`
**Depends on**: T11
**Requirement**: RLS-03, RLS-20

**Done when**:

- [x] The matrix runs after the post-frame measurement and stays green (`settle: true`; 3 states × 24 cells, green)

**Tests**: widget
**Gate**: quick

---

### T13: Close the verifier's coverage gaps [x]

**What**: validation gaps 1 and 3: RLS-06 asserts "Trocar" unconditionally in a state that renders it (L-089); the warning going away puts the requests button back in view; a font-scale change while in the room (1.0 → 1.3 at 390×844) re-measures the compact mode.
**Where**: `test/presentation/screens/room_singer/singer_room_screen_test.dart`, `test/presentation/screens/room_master/master_room_screen_test.dart`
**Depends on**: T12
**Requirement**: RLS-06, RLS-09, RLS-10

**Done when**:

- [x] Each new assertion fails against a mutant of the code it guards (measured compact never turning on: the "Trocar" and scale tests fail by assertion; no reset on shape change: the 1.3 -> 1.0 step fails; the warning never going away: the requests test fails). Correction after validation iteration 2: the first scale test used a state the regular layout already fit and the "never set" mutant only timed out `pumpAndSettle`; the scale test now runs in the divided-naipe state and checks "Trocar" at 1.3 (L-090)
- [x] Build gate passes

**Tests**: widget
**Gate**: build
