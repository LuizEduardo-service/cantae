# Telas da sala Validation

**Result:** PASS

## Closing check (after T26, da30411)

The orchestrator, who did not write the code, re-ran the one open gap in a temp worktree at da30411, then removed it; `git status --porcelain` stayed empty.
- Real code: `test/presentation/screens/room_singer/singer_room_screen_test.dart` 183/183 pass.
- N9 (lyrics minimum from `lines.first`, `lib/presentation/screens/room_singer/singer_room_screen.dart:315`): killed, "with the metronome on every control is reachable at 390x844 1.3" fails.
- N10 (`RoomLayout` uses `rest - 0` instead of `rest - minMiddle`, `lib/presentation/screens/room_master/master_room_screen.dart:934`): killed, "with no network every control is reachable at 390x844 1.3" fails.

The only gap of iteration 4 is closed, so the verdict is PASS. The ui-reviewer's severity-2 findings are out of scope (follow-up issue).

## Iteration 4 (kept below)

Iteration 4 verdict: failed (one missing assertion, closed above)

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-sala/spec.md`
**Diff range**: `develop..HEAD` (d26ce89..4d50721; fix round 4 = aef312e..4d50721, T22–T25)
**Verifier**: independent sub-agent, iteration 4 (author ≠ verifier)

Iteration 3's two gaps are closed: M10 and M19 are killed. The product code meets every SAL AC. One discrimination gap remains, a regression from round 4: the SAL-09 lyrics minimum is no longer pinned. Iteration 3 killed two mutants, M9 (the minimum from one line, not the tallest) and M14 (`RoomLayout` ignores `minMiddle`). Their equivalents, N9 and N10, now survive. On the real code, the lyrics area at 390×844 130 % holds every line whole, including a two-line one. Both mutants cut it and no test notices. The fix is one assertion and no product code. The verifier probe below kills both mutants and passes on the real code.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T21 | ✅ Done | Verified in iterations 1–3 |
| T22 | ✅ Done | `minFooter` and `mixFixed`; killed N1, N2, N3, N11 |
| T23 | ✅ Done | Collapse only when the options stack or the fixed rows scroll; killed N4, N5. N6 is equivalent within the matrix (see sensor) |
| T24 | ⚠️ Partial | M10 and M19 tests added and discriminating (N7, N8, N12 killed). The `expectLineInLyrics` relaxation is spec-correct, but together with T22 it left the lyrics minimum unpinned (N9, N10) |
| T25 | ✅ Done | Gate green |

---

## Spec-Anchored Acceptance Criteria

`M` = `test/presentation/screens/room_master/master_room_screen_test.dart` (unchanged since iteration 3), `S` = `test/presentation/screens/room_singer/singer_room_screen_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| SAL-01 | "Encerrar" left, "Sala 4827" right; full-width requests button; no "Encerrar" in the footer | `test/presentation/screens/room_master/master_room_screen_test.dart:1361` `expect(end.left, lessThan(code.left))`; `M:1377` button width | ✅ PASS |
| SAL-02 | Warning fixed below the top line, whole at every size and scale; footer order | `M:1402`, `M:1416`, `M:1589`, `M:1610` | ✅ PASS |
| SAL-03 | Only the middle scrolls | `M:1435`, `M:1444` | ✅ PASS |
| SAL-04 | 8 people: controls, primary, "Silenciar" whole at 4 sizes × 100/130 %, ≥ 56 dp; beside below 700 dp | `M:1631`; `M:1498` `closeTo(...dy, 1)` | ✅ PASS |
| SAL-05 | "Encerrar a sala?" on "Encerrar" and back | `M:640`, `M:664` | ✅ PASS |
| SAL-06 | Footer contents, ≥ 56 dp options, "Reconectar agora", rejoin pair | `test/presentation/screens/room_singer/singer_room_screen_test.dart:908` `greaterThanOrEqualTo(56)`; `S:912` offline group | ✅ PASS |
| SAL-07 | Only the lyrics scroll | `S:942` group: header items `lessThanOrEqualTo(lyricsTop)` | ✅ PASS |
| SAL-08 | Current line the largest; "Próxima é sua" above | `S:976` `fontSize == lyricActive.fontSize`; `S:982` label above | ✅ PASS |
| SAL-09 | Current line whole at every size and scale, with two exceptions: the controls-win case, and open options that leave the area shorter than the card (top of the line in view). The area keeps the measured tallest card. Past 130 % the title and master line scroll with the lyrics. Compact rules; one line unless measured; scrollbar; "Trocar" brings the options into view. | Whole line: `S:1087` and `S:1166` via `expectLineInLyrics` (`S:812`). **M10 closed**: `S:1200` `scale > 1.3 ? findsOneWidget : findsNothing`, plus progress never inside, at 4 sizes × 1.3/2.0. Top in view at 640/200: `S:1370`. One tap where the options fit: `S:1309` `tops.length > 1` after "Trocar". Scrollbar `S:1519`. **The area keeps the tallest card: not discriminated** (N9, N10 survive; see gaps). | ❌ GAP (N9, N10) |
| SAL-10 | 100/130 %: naipe, mix, "Silenciar", metronome row, "Reconectar agora" whole. With no naipe, the options. 200 % at ≥ 700: the naipe choice and "Silenciar". Controls win when short, then one whole mix, then the lyrics. Every control is reachable (whole, or in a scroll area ≥ 48 dp) at 4 sizes × 3 scales. Bar-only progress, its semantics carrying the times. | `S:1091` per state at 100/130 %; `S:1109` no naipe; `S:1170` 200 % ≥ 700; **M19 closed**: the loop at `S:1321`–`S:1327` now includes no naipe, `expectFullyVisible(NaipeSelector)` and "Silenciar" at 320/360×640 2.0; reachability `S:1278`–`S:1290` `area.height >= 48 - 0.5` for 4 states × 4 sizes × 3 scales; semantics `S:1351` `contains('2:58')` | ✅ PASS |
| SAL-11 | `expectLayoutMatrix`, both screens | `M:1523`; `S:857` | ✅ PASS |
| SAL-12 | No UI literal | `test/presentation/l10n/ui_literal_guard_test.dart:122` `expect(offenders, isEmpty)`; round 4 adds no text | ✅ PASS |
| SAL-13 | Texts word for word | No ARB change in round 4 | ✅ PASS |
| SAL-14 | §6.9/§6.10 states render | Full suite green (3092) | ✅ PASS |
| SAL-15 | Visitante works | Full suite green (`room_visitor` included) | ✅ PASS |

**Status**: ❌ One gap. The SAL-09 lyrics minimum ("keeps the measured card height of the song's tallest line") is not discriminated.

### The two "top of the line in view" cases

Round 4 changed two whole-line cases to "top of the line in view": 320×640 130 % with the metronome on, and 390×844 200 % offline. **This matches the spec as written.** SAL-09 now says: "Where the open options leave the lyrics area shorter than the current-line card, the one-tap change wins and the card's top stays in view." SAL-10 sets the order controls, then one whole mix, then the lyrics. UI_SPEC §6.10 carries the same rule.

A probe printed every pass through the relaxed branch of `expectLineInLyrics` (`S:815`). It fired only at those two configurations, both with the options open (no "Trocar"). The relaxed branch still asserts the card's top inside the area (`S:816`–`S:817`).

The helper does not check that the open options caused the short area. That check would not have caught N9 or N10 either: a probe that limited the relaxation to those two configurations still let both survive. The gap is missing coverage of the long line, not the relaxation.

### What the real code does with a long last line (probe, scratch only)

The reachability states use `longAve`, whose last line wraps. On the real code, the whole current line shows at every configuration ≥ 700 dp at 100/130 %. The long line shows only its top in these cases:
- 640 dp at 130 % (all states);
- 640 dp at 200 %;
- 320×640 100 % offline with the metronome on;
- 390×844 200 %.

In each of those cases the footer is exactly the controls plus one whole mix. That is the user's space order, which SAL-10 allows ("or any case where they do not fit"). With no naipe at 640/200, no line is in view. That is the known severity-2 finding "lyrics without a naipe at 200 %", out of scope and not counted.

---

## Discrimination Sensor

The sensor ran in a temp `git worktree` of 4d50721 under the session scratchpad, outside both project folders. `app_database.g.dart` was copied in and `flutter pub get` was run. Mutants were applied one at a time by script (exact-match replace, restored after each run). Each run covered `S`, plus `M` for `master_room_screen.dart` mutants. All mutants compiled.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| N1 | `lib/presentation/screens/room_master/master_room_screen.dart:936` | Delegate ignores `minFooter` (0 dp mix scroll, the T22 bug) | ✅ 9 reachability tests |
| N2 | `lib/presentation/screens/room_singer/singer_room_screen.dart:100` | `_mixFixed` never set | ✅ 4 (no naipe at 640/200, reachability and controls win) |
| N3 | `master_room_screen.dart:706,713` | Panel ignores `mixFixed` | ✅ 1 (`S:1283`, no naipe 320×640 2.0) |
| N4 | `singer_room_screen.dart:113-114` | Collapse measured on the scrolling footer again (T23 reverted) | ✅ 13 (`S:1309`) |
| N5 | `singer_room_screen.dart:114` | Always collapse (`> 0` → `>= 0`) | ✅ 21 |
| N6 | `singer_room_screen.dart:271` | `fixedController: null` (never collapse on fixed-row scroll) | ⚪ Survived, equivalent within the matrix. A probe logged every firing of the fixed-row collapse over the whole `S` file. It never fired: inside the matrix, the fixed rows never scroll with the options on one line, and options that stack collapse on their own. |
| N7 | `singer_room_screen.dart:300` | `_titleScrolls` always false (old M10) | ✅ 14 (`S:1200`) |
| N8 | `singer_room_screen.dart:205` | `split` only with a chosen naipe (old M19) | ✅ 4 (`S:1278`, `S:1327`) |
| N9 | `singer_room_screen.dart:315` | Lyrics minimum from one line, not the tallest (old M9) | ❌ **Survived** |
| N10 | `master_room_screen.dart:935` | Delegate ignores `minMiddle` (old M14) | ❌ **Survived** |
| N11 | `singer_room_screen.dart:98` | Mix always fixed in compact mode | ✅ 1 (`S:1519` scrollbar) |
| N12 | `singer_room_screen.dart:300` | `_titleScrolls` always true | ✅ 5 (`S:942`, `S:1200` at 1.3) |

**Why N9 and N10 survive.** A probe recorded the lyrics area height and whole/top per line in the 48 reachability runs, for the real code and each mutant:
- N9 cut the area in 12 configurations, N10 in 12. N10 cut it to 0 dp offline at 320/360×640 200 %.
- Both turned whole lines into top-only at 390×844 130 % offline, with the metronome on. On the real code those lines are `WWWWWW`. Nothing at 390×844 130 % exempts them from SAL-09.

Every test still passes. The SAL-09 loops (`S:1071`, `S:1150`) use `ave`, whose lines are short, in states without the metronome plus offline. The reachability loop (`S:1278`), which uses the long line, asserts only the controls.

**Verifier probe (scratch only).** In the reachability loop, at heights ≥ 700 dp and scales ≤ 130 %, it asserts that every `longAve` line is whole (`_contains`). Results:
- Real code: 48/48 pass.
- N9: killed, 2 failures, both at 390×844 1.3.
- N10: killed, 1 failure, at 390×844 1.3.

**Sensor depth**: lightweight+ (12 behavior mutants, 4 probes).
Sensor outcome (iteration 4): 9/12 killed, 1 equivalent (N6), 2 survived (N9, N10); both killed after T26.
After the scratch worktree was removed, the real tree's `git status --porcelain` matched the empty pre-sensor baseline.

---

## Gate Check

Run in the unmutated scratch worktree at 4d50721:
- `dart format --set-exit-if-changed lib test`: exit 0
- `flutter analyze`: no issues
- `py -3 scripts/check_layers.py --root .`: OK
- `flutter test`: 3092 passed, 0 failed, 0 skipped (iteration 3: 3034, +58; no test removed)

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code, surgical, matches patterns | ✅ `minFooter`/`fixedController` extend `RoomLayout`; `mixFixed` reuses the panel's split |
| No scope creep | ✅ |
| Spec-anchored outcome check | ⚠️ SAL-09 lyrics minimum not discriminated (N9, N10) |
| Every test maps to an AC | ✅ M10 → SAL-09, M19 and reachability → SAL-10 |
| Guidelines | `CLAUDE.md` Testing Rules, `AGENTS.md` §3/§7, `UI_GUIDELINES.md` §2.1 |

---

## Gaps and Fix Plans

1. **N9/N10: SAL-09 "the lyrics area keeps the measured card height of the song's tallest line" is not discriminated (Major, test only).**
   - Root cause: round 4 gives the mix its height before `minMiddle` in compact mode. The only test that killed M14 (390×844 2.0) is now an exempt case. The SAL-09 loops never use a wrapping line where `minMiddle` decides the layout.
   - Fix task: in the reachability loop (`S:1278`), when `size.height >= CantaeSpacing.compactScreenHeight && scale <= 1.3`, step through every `longAve` line and assert that the lyrics area `_contains` its card. The verifier probe kills N9 and N10 with this and passes 48/48 on 4d50721.

No product code changes.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| SAL-01..08, SAL-10..15 | ✅ Verified |
| SAL-09 | ❌ Needs test (lyrics minimum: N9, N10) |

---

## Iteration history

- **Iteration 1**: FAIL. M15 (`_isCompact`) survived; three spec-precision gaps (SAL-04 controls, SAL-09 wording, SAL-10 metronome row), fixed in 718a390..35dc979.
- **Iteration 2**: FAIL. Mutants A, D and F survived ("Silenciar" beside the primary, beside "Reconectar agora", SAL-09 at 200 %); round 3 closed them and added the controls-win rule.
- **Iteration 3**: FAIL. Two untested clauses, M10 (title scrolls past 130 %) and M19 (no naipe at 640/200). The user chose one more focused round.
- **Iteration 4** (this report): FAIL. M10 and M19 closed. Round 4 (T22–T24) fixed the ui-reviewer's mix reachability and the one-tap naipe change. In doing so it dropped the lyrics-minimum kill (N9, N10). This is past the 3-iteration bound, so the decision goes to the user: add the one assertion above, or accept it as a known gap.

The ui-reviewer's severity-2 findings below are out of scope and were not counted:
- the Mestre's closing warning with a request at 200 %;
- lyrics without a naipe at 200 %;
- "Trocar" hidden offline at 390×844 130 %;
- the Mestre's primary cut in the worst case at 200 %;
- the "Trecho recusado" banner out of view.

---

## Summary

**Overall**: ❌ Not Ready. One assertion is missing; the product code is correct per the probe.
**Spec-anchored check**: 14/15 ACs covered; SAL-09 misses the lyrics-minimum discrimination.
**Sensor**: 9/12 killed, 1 equivalent (N6), 2 survived (N9, N10).
**Gate**: 3092 passed, 0 failed; format, analyze and layers green.
