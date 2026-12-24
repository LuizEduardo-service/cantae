# Room Low Screens Validation

**Date**: 2026-12-24
**Spec**: `.specs/features/room-low-screens/spec.md`
**Diff range**: `aa2c31f..68a45fa` (T1–T13, branch `feature/room-low-screens`); iteration 2 re-checks `2e52ec1..68a45fa` (T10–T13)
**Verifier**: independent sub-agent (author ≠ verifier), iteration 2 of 3
**Verdict**: PASS

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1 | ✅ Done | cdfc3be |
| T2 | ✅ Done | 85b1bfc; item 4 of #17 did not reproduce, its test is a guard (user-accepted) |
| T3 | ✅ Done | 0143239 |
| T4 | ✅ Done | 7a03336 |
| T5 | ✅ Done | d9cf55b |
| T6 | ✅ Done | 4b45a7b |
| T7 | ✅ Done | be60569; "non-socket error propagates" only by the typed `on SocketException`, no test (user-accepted) |
| T8 | ✅ Done | aba22b6; `stability.log` 10/10 green, 3256 tests each, at be60569 |
| T9 | ✅ Done | 2e52ec1 |
| T10 | ✅ Done | ee4ce65, fed6960; `minFooter: minTouchTarget + space3` on the master `RoomLayout`. 320×640 200 % + warning limit (~33.5 dp footer viewport, 48 dp only asserted at 360) accepted by the user 2026-12-24 |
| T11 | ✅ Done (no code) | 417d76c; argument checked, holds (see RLS-12 below) |
| T12 | ✅ Done | a2a8cc6; singer matrix runs with `settle: true` |
| T13 | ✅ Done | 68a45fa; Done-when claim "`_footerOverflow` never set: scale test fails" holds only through a `pumpAndSettle` timeout (see Gap 1) |

---

## Spec-Anchored Acceptance Criteria

Rows changed in iteration 2 are marked (it2). Others keep iteration-1 evidence (line numbers refreshed where the diff shifted them).

| Req | Spec-defined outcome | `file:line` + assertion | Result |
| --- | -------------------- | ----------------------- | ------ |
| RLS-01 | Top of the current line's words (not only the card) in view while the area fits a line | `test/presentation/screens/room_singer/singer_room_screen_test.dart:832` `expect(top, greaterThanOrEqualTo(area.top - 0.5))`, `:833` `expect(top, lessThan(area.bottom))`, `:834-836` first line whole when `area.height >= firstLine` | ✅ PASS |
| RLS-02 | 320/360×640 at 200 %, with/without network, metronome, naipe: top of the words inside the lyrics area | `singer_room_screen_test.dart:1380` state "no network, the metronome and a naipe"; `:1437` `expectWordsInLyrics(tester, line.text)` | ✅ PASS |
| RLS-03 (it2) | Test checks `find.text` position, includes offline+metronome+naipe at 320×640 200 % | `singer_room_screen_test.dart:826` `find.text(text)`; `:1380` the state; T12: the layout matrix now checks the settled (measured) layout, `:901` `settle: true` | ✅ PASS |
| RLS-04 | No naipe, compact: every option whole; UI_SPEC §6.10 records the exception | iteration-1 evidence (`expectFullyVisible(... find.text(name))`); `docs/design/UI_SPEC.md:211` | ✅ PASS |
| RLS-05 (it2) | 390×844, 115 % and 130 %, offline, no naipe: "Silenciar" and "Reconectar agora" whole without scrolling | `singer_room_screen_test.dart:1471` `expectFullyVisible(tester, find.text('Silenciar'), tall)`, `:1472` same for 'Reconectar agora'; scale change while open: `:1586` `liveScale.value = 1.3` then `:1589-1590` same assertions, `:1594` `expect(tester.getRect(find.text('Silenciar')), regular)` after going back to 1.0 | ✅ PASS (outcome met; these tests are guards for the measured compact, see Gap 1) |
| RLS-06 (it2) | 390×844, 130 %, offline, metronome, naipe: "Trocar" whole without scrolling | `singer_room_screen_test.dart:1564` `expect(find.text('Trocar'), findsOneWidget)` (unconditional), `:1565` `expectFullyVisible(tester, find.text('Trocar'), tall)`, divided-naipe song (options collapse to chosen + "Trocar") | ✅ PASS (iteration-1 spec-precision gap closed) |
| RLS-07 | SAL-09/SAL-10 across the matrix, both themes | singer matrix, now on the settled layout (`:901`), green in the build gate | ✅ PASS |
| RLS-08 | Primary and "Silenciar" whole, no scrolling, whole matrix, worst case | `test/presentation/screens/room_master/master_room_screen_test.dart:1593` `expectFullyVisible(tester, find.byType(PrimaryButton), size)`; T10 kept it green | ✅ PASS |
| RLS-09 (it2) | Fixed priority: primary/Silenciar > warning+"Manter aberta" > "Trecho recusado" > requests; lower items fixed again when the warning goes away | `master_room_screen_test.dart:1681-1682` `expect(tester.getRect(requests).top, greaterThan(tester.getRect(warning).top))`; edge case: `:1712` precondition requests out of view, `:1717` `expect(find.text('A sala fecha em 5 min sem atividade'), findsNothing)`, `:1718` `expectFullyVisible(tester, requests, size)` | ✅ PASS |
| RLS-10 (it2) | Items 2–4 that do not fit move to the scrolling area, whole, never cut | `master_room_screen_test.dart:1685` `expectFullyVisible(tester, requests, size)` after `ensureVisible`; T10 footer: `:1614` test, `:1639` `shown.height greaterThanOrEqualTo(minTouchTarget - 0.5)` at 360×640 2.0; `:1643` `viewport.height greaterThanOrEqualTo(33)` and `:1645` `shown.height closeTo(viewport.height, 0.5)` at 320×640 2.0 | ✅ PASS with accepted deviation: at 640 dp 200 % a control (~150 dp) cannot be whole in the footer; "reachable, one touch target" replaces "whole" (user decision 2026-12-24, UI_SPEC §6.9) |
| RLS-11 | Warning + request at 640 dp, 200 %: warning and "Manter aberta" whole, no scrolling | `master_room_screen_test.dart:1673-1675` `expectFullyVisible` on the warning and 'Manter aberta' | ✅ PASS |
| RLS-12 (it2) | After a refused loop end, "Trecho recusado" whole at 320/360×640 130 % and 390×844 200 % | `master_room_screen_test.dart:1758` `expectFullyVisible(tester, find.text('Trecho recusado'), size)`. T11 argument verified in code: `lib/presentation/providers/master_room_notifier.dart:325-329` every `loopAction` sets `loopRefused` to "this action was `room.loop-invalid`"; that code comes only from `markLoopEnd` (`lib/data/rehearsal_room/rehearsal_host.dart:580-595`), which drops the pending start either way, so a second refusal needs a `markLoopStart` through `loopAction` first, which clears `loopRefused` and unmounts `_RefusedBanner`; the next refusal mounts it again and its `initState` scroll runs (`master_room_screen.dart:1140-1151`). `loopAction` is the only caller of both marks in `lib/`. Pinned by `test/presentation/providers/master_room_notifier_test.dart:544-545` | ✅ PASS |
| RLS-13 | SAL-01..04 stay green | master tests green in the build gate | ✅ PASS |
| RLS-14 | Peer reset during send: no unhandled error; room as a normal "Sair" | iteration-1 evidence: `test/infrastructure/network/tcp_session_transport_test.dart:165-170`; room-state clause via real-room tests 10× in `stability.log` | ✅ PASS (room-state clause indirect, unchanged) |
| RLS-15 | Regression test red before, green after | `tcp_session_transport_test.dart:146`; iteration-1 M6 | ✅ PASS |
| RLS-16 | Full suite 10× green | `.specs/features/room-low-screens/stability.log:3-12` | ✅ PASS |
| RLS-17 | Visitante tests unchanged and green | build gate | ✅ PASS |
| RLS-18 | NavPill width = content (+padding), touch ≥ 48 dp | `test/presentation/widgets/nav_pill_test.dart:204-223` (untouched since iteration 1) | ✅ PASS |
| RLS-19 | No `IntrinsicWidth` around NavPill in Mestre/Cantor | `lib/presentation/screens/room_singer/singer_room_screen.dart` `topLeft: NavPill(` unwrapped (untouched) | ✅ PASS |
| RLS-20 | Screens using NavPill pass the layout matrix | build gate; singer matrix now settled (T12) | ✅ PASS |
| RLS-21 | COMPONENTS.md describes NavPill width | `docs/design/COMPONENTS.md:30` | ✅ PASS |

**Status**: ✅ All ACs covered; RLS-06 spec-precision gap from iteration 1 closed; RLS-10 carries a user-accepted deviation at 640 dp 200 %.

---

## Discrimination Sensor (iteration 2)

Scratch: `git worktree add --detach D:\tmp_cantae_flutter\verify2 HEAD` (68a45fa), gitignored `lib/infrastructure/database/app_database.g.dart` copied in, `flutter pub get`. Baseline: master + singer screen test files 297/297 green before mutating. Each mutant applied alone, run with one `--plain-name`, then `git checkout -- lib`.

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| N1 | `lib/presentation/screens/room_master/master_room_screen.dart:202` | `minFooter:` argument removed (T10 fix) | "be scrolled to and tapped" | ✅ Killed (2/2; 360: `Actual: <9.0>` vs `>= 47.5`) |
| N2 | `lib/presentation/screens/room_singer/singer_room_screen.dart:96` | `_footerOverflow = false` reset on shape change removed | "re-measures the footer" | ✅ Killed (rect after 1.3 → 1.0 differs) |
| N3 | `master_room_screen.dart` `_TopBlock` | warning slot kept as 400 dp blank space once the warning is gone (requests > 0) | "brings the requests button back into view" | ✅ Killed (`expectFullyVisible` on requests) |
| N3b | `master_room_screen.dart:176` | top block dropped when the warning goes away | same | ✅ Killed |
| N4 | `master_room_screen.dart:1143-1150` | `_RefusedBanner` `ensureVisible` calls removed | "(RLS-12)" (6 tests) | ✅ Killed (3 fail: the with-warning variants, as in iteration 1) |
| N5 | `singer_room_screen.dart:110` | `_footerOverflow = true` → `false` | "divided naipes" | ⚠️ Killed only by `pumpAndSettle timed out` (the mutant re-posts `setState` every frame), not by an assertion |
| N5b | `singer_room_screen.dart:105` | measured compact never turns on (`maxScrollExtent <= 0 \|\| true`) | "divided naipes"; "(RLS-06)"; "(RLS-05)" | ✅ Killed by "divided naipes" (`expectFullyVisible` on "Trocar") and the SATB RLS-06 case; ❌ **survives all 5 RLS-05 tests**, scale test included |

Skipped by instruction: `settle: true` removal (test-only change).

**Sensor depth**: lightweight+ (7 mutants on T10–T13 code)
**Result**: PASS ✅ - every changed behavior has a killing test; N5b surviving the RLS-05 tests is a test-precision finding (Gap 1), not an uncovered behavior — the measured compact is killed by RLS-06.
**Isolation**: real-tree `git status --porcelain` empty before and after; worktree removed.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code | ✅ (T10 is one argument + doc comment; T11 no code) |
| Surgical changes | ✅ |
| No scope creep | ✅ |
| Matches patterns | ✅ (`minFooter` already used by the Cantor) |
| Spec-anchored outcome check | ✅ (RLS-06 now unconditional) |
| Every test maps to a requirement | ✅ (names carry RLS ids) |
| Guidelines: `CLAUDE.md` Testing Rules, `AGENTS.md` §3/§7 | ✅ failure modes listed in each new test block; UI_SPEC §6.9 updated with the T10 limit |

---

## Edge Cases

- [x] Visitante unchanged (RLS-17): build gate green.
- [x] Warning goes away in the worst case → requests button back in view: `master_room_screen_test.dart:1694-1718` (N3, N3b killed).
- [x] Font scale change with the room open → re-measure: reset direction pinned by `singer_room_screen_test.dart:1594` (N2 killed). The "turns on at the new scale" direction is not pinned by that test (Gap 1); the measurement itself runs after every build, and RLS-06 kills it when disabled.

---

## Gate Check

- **Gate command**: `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` (clean worktree at 68a45fa)
- **Result**: format 0 changed, analyze "No issues found!", layers OK, `+3264: All tests passed!`, 0 failed, 0 skipped
- **Test count**: 3259 at 2e52ec1 → 3264 (+5: T10 ×2, T13 ×3) at 68a45fa

---

## Gaps (non-blocking)

1. **RLS-05 tests are guards for the measured compact** - `singer_room_screen_test.dart:1471-1472` and `:1589-1590`. With the measured compact disabled (N5b) all four RLS-05 cases and the 1.0 → 1.3 step of the scale test still pass: at 390×844 130 % offline with no naipe "Silenciar" and "Reconectar agora" are whole even in the regular layout. Iteration 1's M2 "4 fail at 130 %" and T13's Done-when "`_footerOverflow` never set: scale test fails" were `pumpAndSettle` timeouts from the infinite `setState` loop the `= false` mutant causes (N5). Spec outcome is met, so not a requirement gap. Proposed fix: run the scale-change test in the RLS-06 divided-naipe state (metronome + naipe), asserting `find.text('Trocar')` whole at 1.3 — then it pins "re-measured at the new scale"; or note in tasks.md T13 that the 1.3 step is a guard.
2. **RLS-10 deviation at 320×640 200 % with the warning** - `master_room_screen_test.dart:1643-1645` asserts a ~33.5 dp footer viewport, below the 48 dp target. User-accepted 2026-12-24; recorded in UI_SPEC §6.9 and tasks.md T10. No action.
3. **RLS-14 room-state clause indirect** - unchanged from iteration 1.

---

## Requirement Traceability Update

RLS-01..21: ✅ Verified. RLS-10 with the accepted 640 dp 200 % deviation.

---

## Summary

**Overall**: ✅ Ready
**Spec-anchored check**: 21/21 covered; 0 open spec-precision gaps
**Sensor**: 7 mutants on T10–T13; all behaviors killed by at least one assertion; N5b survives the RLS-05 tests (guards)
**Gate**: `+3264: All tests passed!`, 0 failed, 0 skipped
