# Telas da sala Validation

**Result:** FAIL

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-sala/spec.md`
**Diff range**: `develop..HEAD` (28928be..35dc979, 18 commits; fix round 718a390..35dc979)
**Verifier**: independent sub-agent, iteration 2 (author ≠ verifier)

Three surviving mutants block the feature. The code works, but three rules the spec states explicitly have no test: "Silenciar" beside the primary below 700 dp (Mestre, SAL-04), "Silenciar" beside "Reconectar agora" in compact mode (Cantor, SAL-09), and a whole current line at 200 % (SAL-09). All four gaps from iteration 1 are closed. The gate is green. The fix is three small widget tests and no product code.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1-T9 | ✅ Done | Verified in iteration 1; T9's compact gap is now covered by T14 |
| T10 | ✅ Done | `CantaeSpacing.roomOptionHeight`, `roomActionHeight`, `buttonIcon`, `compactScreenHeight` |
| T11 | ✅ Done | `icon` and `minHeight` on `PrimaryButton`/`TonalButton` |
| T12 | ✅ Done | Letter and full name per naipe option; `SegmentedOption.sublabel` |
| T13 | ⚠️ Partial | `RoomLayout`, live region, icons and 56 dp are done; "Silenciar" beside the primary below 700 dp has no test (mutant A) |
| T14 | ⚠️ Partial | The compact mode is tested; "Silenciar" beside "Reconectar agora" has no test (mutant D), and 200 % is untested (mutant F) |

---

## Spec-Anchored Acceptance Criteria

Test paths: `M` = `test/presentation/screens/room_master/master_room_screen_test.dart`, `S` = `test/presentation/screens/room_singer/singer_room_screen_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| SAL-01 | "Encerrar" on the left and "Sala 4827" on the right. A full-width requests button sits below and opens the sheet. The footer has no "Encerrar". | `test/presentation/screens/room_master/master_room_screen_test.dart:1356` `expect(end.left, lessThan(code.left))`; `M:1372` `expect(button.width, 390 - 2 * CantaeSpacing.space5)`; `M:1376` `find.text('Pedidos para entrar'), findsOneWidget`; `M:1432` `DestructiveButton` not in the body | ✅ PASS |
| SAL-02 | Footer order: warning, "Manter aberta", "Trecho recusado", controls, "Silenciar", reason, primary | `M:1404` `expect(top, greaterThanOrEqualTo(previous))` over the 7 items, at 800×2000 | ✅ PASS |
| SAL-03 | Only the middle scrolls. Header, list, naipe and mix are inside it; "Silenciar", the primary and the controls are outside it. | `M:1423` `findsWidgets` (inside); `M:1432` `findsNothing` (outside) | ✅ PASS |
| SAL-04 | With 8 people, `MasterRoomControls`, the primary and "Silenciar" are whole at 4 sizes × 100/130 % with the real font. Both buttons are ≥ 56 dp. Below 700 dp, "Silenciar" sits beside the primary. | `M:1537` `expectFullyVisible(...MasterRoomControls...)` and the same check for the primary and "Silenciar"; `M:1544` `greaterThanOrEqualTo(CantaeSpacing.roomActionHeight)`; "beside below 700 dp": **no assertion** | ❌ GAP (mutant A) |
| SAL-05 | "Encerrar" and system back show "Encerrar a sala?" | `M:640`, `M:664` `expect(find.text('Encerrar a sala?'), findsOneWidget)` | ✅ PASS |
| SAL-06 | The footer holds "Seu naipe" (options ≥ 56 dp), the mix, the metronome row and "Silenciar". Offline: "Reconectar agora". Rejoin failed: "Sair" and "Pedir para entrar de novo". | `test/presentation/screens/room_singer/singer_room_screen_test.dart:875` `greaterThanOrEqualTo(lyricsBottom)` for the 5 items; `S:881` `greaterThanOrEqualTo(56)`; `S:907` rejoin pair below the lyrics; letter + name: `test/presentation/widgets/naipe_selector_test.dart:397-398` | ✅ PASS |
| SAL-07 | Only the lyrics scroll; the title, "Mestre: Marina" and the progress stay above them | `S:928` `lessThanOrEqualTo(lyricsTop)` | ✅ PASS |
| SAL-08 | The current line is the largest text; "Próxima é sua" sits above its line | `S:949` `fontSize == lyricActive.fontSize`; `S:952` every other Text smaller; `S:956` label bottom ≤ line top | ✅ PASS |
| SAL-09 | The current line is whole at every size and scale of the matrix (two lines ≤ 130 %, one line past it). Compact mode: one previous line, a tighter card, `listTitle`, times on the bar's line, no "Seu naipe", choice + "Trocar", "Silenciar" on the metronome row's line or beside "Reconectar agora". | `S:1061` `_contains(tester.getRect(card))` at 4 sizes × 1.0/1.3 × 3 states; `S:982` one previous line; `S:1142` "Trocar"; `S:1149` "Silenciar" on the metronome row's line; `S:1161` tighter padding; `test/presentation/widgets/lyric_view_test.dart:298` `currentLineHeight` matches the card. **Not tested:** 200 % (mutant F), "Silenciar" beside "Reconectar agora" (mutant D). | ❌ GAP (mutants D, F) |
| SAL-10 | With a chosen naipe, the metronome on, or no network: naipe, mix, "Silenciar", metronome row and "Reconectar agora" are whole at 4 sizes × 100/130 %. With no naipe: the options are whole; at ≥ 700 dp, the mix and "Silenciar" too. | `S:1072-1079` `expectFullyVisible(...)` per state; `S:1095-1096` the no-naipe case | ✅ PASS |
| SAL-11 | `expectLayoutMatrix` on both screens | `M:1496` (8 people and a request); `S:831` (3 states) | ✅ PASS |
| SAL-12 | 5 files have no UI literal and are off the guard list | `test/presentation/l10n/ui_literal_guard_test.dart:122` `expect(offenders, isEmpty)` | ✅ PASS (unchanged since iteration 1) |
| SAL-13 | Texts are word for word; notifiers read `l10nProvider` | Iteration 1 evidence still holds; the fix round adds no text | ✅ PASS |
| SAL-14 | Every §6.9 and §6.10 state still renders | Full suite green (2989) | ✅ PASS |
| SAL-15 | The Visitante screen keeps working | `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:197` group green; the Visitante uses only `RoomLyrics`, with `compact` off by default | ✅ PASS |

**Status**: ❌ Gaps present (SAL-04 one clause; SAL-09 two clauses). Lesson L-038 applies: every clause of a compound AC needs its own assertion.

### Iteration-1 gaps

| Gap | Status | Evidence |
| --- | ------ | -------- |
| M15: `_isCompact` untested | ✅ Closed | `S:1118-1161`: renders at 640 and 844 dp and asserts values that differ. Mutants N and O are killed. |
| `MasterRoomControls` scrolled out of the footer | ✅ Closed | SAL-04 extended; `M:1537` |
| SAL-09 precision | ✅ Closed in the wording (two lines ≤ 130 %, one line past it). Coverage is still missing at 200 %. | Gap 3 below |
| SAL-10 without the metronome row | ✅ Closed | `S:1076` `MixTrackRow` whole |

### Author decisions judged

| Decision | Judgment |
| -------- | -------- |
| Real Geist font for the SAL-04/09/10 fit tests | Accepted. A phone draws Geist, and the square test font is much wider, so it would fail layouts that fit on a real phone. The fake-font `expectLayoutMatrix` still checks overflow and tap targets at every scale. `loadGeistFonts` does not load Geist Mono, so the times fall back to the wider test font, which errs on the safe side. |
| No naipe on a 640 dp phone: only the options are guaranteed | Accepted as written in SAL-10: choosing a naipe is the next step (REH-29). AGENTS §3 asks for mute at one tap, and here the singer may need to scroll the footer. The orchestrator should confirm this choice with the user, since the spec marks no confirmation. Mutant K (`footerFromTop` off) survives, because at 100/130 % the no-naipe footer fits whole, so its order never shows. It is equivalent within the spec's matrix. |
| T13 and T14 in one commit | Accepted as a documented deviation (tasks.md T14). Both screens moved onto the shared `RoomLayout`/`RoomSilenceButton`, and either commit alone leaves the other screen's tests red. |
| `IntrinsicWidth` around "Sair" | Accepted. It fixes a real bug and has a regression test at `S:1113`. |

---

## Discrimination Sensor

The sensor ran in a temp `git worktree` of 35dc979, under the session scratchpad, outside both project folders. `app_database.g.dart` was copied in and `flutter pub get` was run. Mutants were applied one at a time, and each run covered the affected screen and widget test files. No mutant failed to compile: every killing run failed on assertions.

| # | File | Mutation | Killed? |
| - | ---- | -------- | ------- |
| A | `lib/presentation/screens/room_master/master_room_screen.dart:838` | Master footer never compact: "Silenciar" never beside the primary | ❌ Survived |
| B | `lib/presentation/screens/room_singer/singer_room_screen.dart:223` | Compact song name `listTitle` → `titleRoom` | ✅ SAL-09, SAL-10 |
| C | `singer_room_screen.dart:359` | `PlaybackProgress.compact` always off | ✅ SAL-09, SAL-10 |
| D | `singer_room_screen.dart:449` | `silenceBesidePrimary` always false (offline compact) | ❌ Survived |
| E | `singer_room_screen.dart:163` | Lyric minimum 2 lines → 1 line at ≤ 130 % | ⚪ Survived, equivalent: no matrix state ≤ 130 % needs the footer to give way (verifier probe, below) |
| F | `master_room_screen.dart:752` | `RoomLayout` ignores `minMiddle` (the footer takes everything) | ❌ Survived: breaks SAL-09 at 200 % (probe) |
| G | `master_room_screen.dart:179` | Requests button `liveRegion: false` | ✅ |
| H | `master_room_screen.dart:846` | Play/pause icon condition flipped | ✅ |
| I | `lib/presentation/widgets/naipe_selector.dart:93` | Option without its full name (`sublabel: null`) | ✅ |
| J | `lib/presentation/widgets/buttons.dart:322` | `_IconLabel` never shows the icon | ✅ |
| K | `singer_room_screen.dart:167` | `footerFromTop` always false | ⚪ Survived, equivalent within the spec's matrix (see decisions) |
| L | `master_room_screen.dart:615` | "Silenciar" never on the metronome row at 130 % (`<= 1.3` → `< 1.0`) | ✅ SAL-10 |
| N | `naipe_selector.dart:76` | `collapsed` ignored | ✅ SAL-09, SAL-10 |
| O | `lib/presentation/widgets/lyric_view.dart:45` | Compact card padding = roomy | ✅ M15 test, SAL-09 |
| P | `buttons.dart:218` | `TonalButton` ignores `minHeight` | ✅ |

**Verifier probe (scratch only).** In a copy of the singer test, the current-line card was checked against the lyrics area at 4 sizes × {1.0 and 1.3 with two-line lyrics, 2.0 with one-word lines} × {chosen naipe, metronome, offline, no naipe}. Real code: 48/48 passed. Mutant F: 12 failures, all at 2.0. Mutants E and K: 48/48 passed.

**Sensor depth**: lightweight+ (15 behavior mutants, 1 probe).
**Result**: 10/15 killed, 2 equivalent (E, K), 3 survived (A, D, F). FAIL.
After the scratch worktree was removed, the real tree's `git status --porcelain` matched the empty pre-sensor baseline.

---

## Gate Check

- `dart format --set-exit-if-changed lib test`: exit 0
- `flutter analyze`: no issues
- `py -3 scripts/check_layers.py --root .`: OK
- `flutter test` (whole suite, one run): 2989 passed, 0 failed, 0 skipped (iteration 1: 2901; +88 tests)

### Flaky tests

- **`singer_room_notifier_test` (TCP errno 10054)**: iteration 1 already traced this to a pre-existing connection-reset race in `TcpSessionTransport.send` on leave (`lib/infrastructure/network/tcp_session_transport.dart:83`). Nothing new.
- **`active_room_rehearsal_test` REH-56** ("closing as a singer…": `until(departures.contains('Ana'))`): this feature cannot cause it. The test builds `ActiveRoomNotifier` with a real `TcpSessionTransport`, `RoomSessionController` and `RoomRehearsals`. The only dependency the diff touches is the generated l10n file, and only by adding keys. `git diff develop..HEAD` leaves `active_room_notifier.dart`, `lib/data`, `lib/domain` and `lib/infrastructure` unchanged, and the test asserts names, not texts. It waits for a departure message over real TCP after the singer closes, which is the same leave-over-TCP race as the 10054 flake. Under parallel load (the sensor running), both files passed 5/5 runs in a row, and the whole suite passed once.

---

## Gaps and Fix Plans

1. **Mutant A: SAL-04 "below 700 dp, Silenciar beside the primary" untested (Major).**
   - Fix task: in the `M` layout group, render the 8-person room at 360×640 and assert that the centers of "Silenciar" and `PrimaryButton` share one line. At 390×844, assert that "Silenciar" ends above the primary.
2. **Mutant D: SAL-09 compact "Silenciar beside Reconectar agora" untested (Major).**
   - Fix task: in the `S` M15 test, or a sibling, render offline at 360×640 and assert that "Silenciar" and "Reconectar agora" share one line. At 390×844, assert they do not.
3. **Mutant F: SAL-09 at 200 % untested (Major).** The spec says "every size and scale of the matrix", but the fit loop at `S:1041` runs only 1.0 and 1.3. The code holds (the probe passed 48/48).
   - Fix task: add 2.0 to that loop with one-line lyrics (the spec's "one line past 130 %"), so that `RoomLayout.minMiddle` is pinned.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| SAL-01..03, SAL-05..08, SAL-10..15 | ✅ Verified |
| SAL-04 | ❌ Needs test (clause "beside the primary below 700 dp") |
| SAL-09 | ❌ Needs tests (200 %; "Silenciar" beside "Reconectar agora") |

---

## Iteration 1

FAIL. M15 (`_isCompact`) survived. The other gaps were spec precision: `MasterRoomControls` missing from SAL-04, the wording of SAL-09, and SAL-10 without the metronome row. The fix round 718a390..35dc979 closed all four. It also added compact-mode rules to SAL-04 and SAL-09, and three of those rules shipped without tests. This is iteration 2 of 3. Escalate to the user if iteration 3 still fails.

---

## Summary

**Overall**: ❌ Not Ready. Three tests are missing; no product code needs to change.
**Spec-anchored check**: 13/15 ACs fully covered; SAL-04 is missing 1 clause and SAL-09 is missing 2.
**Sensor**: 10/15 killed, 2 equivalent, 3 survived (A, D, F).
**Gate**: 2989 passed, 0 failed; format, analyze and layers green.
**Next step**: fix tasks 1-3, then iteration 3.
