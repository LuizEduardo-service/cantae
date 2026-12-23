# Telas da sala Validation

**Result:** FAIL

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-sala/spec.md`
**Diff range**: `develop..HEAD` (28928be..b2dac94; fix round 3 = fd75bc4..b2dac94, T15–T21)
**Verifier**: independent sub-agent, iteration 3 (author ≠ verifier)

All three iteration-2 gaps are closed: mutants A, D and F are now killed. Two new surviving mutants block the feature, both in T19/T21 and both a spec clause with no test. The product code satisfies both clauses: a verifier probe passes on the real code and kills both mutants. The fix is two widget tests and no product code. This is the third and last fix→re-verify iteration, so the decision goes to the user.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T14 | ✅ Done | Verified in iterations 1–2; T13/T14 gaps closed by T16/T19 |
| T15 | ✅ Done | Naipe collapse only when measured; killed M1, M2 |
| T16 | ✅ Done | `flex: 2`, "Silenciar" beside the primary on both screens; killed M3, M4, M15, M16 |
| T17 | ✅ Done | Closing warning in the fixed top block; killed M5 |
| T18 | ✅ Done | Scrollbar and options in view; killed M7. `ensureVisible` (M6) is equivalent within the matrix (see sensor) |
| T19 | ⚠️ Partial | Lyrics minimum from the tallest line is pinned (M9, M14, M17). Nothing tests that the title scrolls with the lyrics past 130 % (M10). |
| T20 | ✅ Done | Gate green |
| T21 | ⚠️ Partial | The controls-win slot, bar-only progress and its semantics are pinned for a chosen naipe (M11, M12, M13). Nothing tests the no-naipe state at 640 dp / 200 % (M19). |

---

## Spec-Anchored Acceptance Criteria

`M` = `test/presentation/screens/room_master/master_room_screen_test.dart`, `S` = `test/presentation/screens/room_singer/singer_room_screen_test.dart`.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| SAL-01 | "Encerrar" left, "Sala 4827" right; full-width requests button below; no "Encerrar" in the footer | `test/presentation/screens/room_master/master_room_screen_test.dart:1361` `expect(end.left, lessThan(code.left))`; `M:1377` `expect(button.width, 390 - 2 * CantaeSpacing.space5)` | ✅ PASS |
| SAL-02 | Warning and "Manter aberta" fixed below the top line and whole at every size and scale. Footer order: refused loop, controls, "Silenciar", reason, primary. | `M:1402` warning `bottom <= bodyTop` and not inside the body; `M:1416` footer order `greaterThanOrEqualTo(previous)`; `M:1589` `expectFullyVisible(... 'Manter aberta' ...)` at 4 sizes × 1.0/1.3/2.0; `M:1610` with a request and a refused loop | ✅ PASS |
| SAL-03 | Only the middle scrolls, with the right items inside and outside | `M:1435` `findsWidgets` inside; `M:1444` `findsNothing` outside | ✅ PASS |
| SAL-04 | With 8 people, controls, primary and "Silenciar" whole at 4 sizes × 100/130 %; ≥ 56 dp; below 700 dp "Silenciar" beside the primary | `M:1631` `expectFullyVisible(PrimaryButton)` plus controls and "Silenciar"; height ≥ `roomActionHeight`; **beside**: `M:1498` `closeTo(getCenter(PrimaryButton).dy, 1)` at 360×640, `M:1504` above the primary at 844 dp | ✅ PASS (iteration-2 gap A closed) |
| SAL-05 | "Encerrar" and back show "Encerrar a sala?" | `M:640`, `M:664` `findsOneWidget` | ✅ PASS |
| SAL-06 | Footer contents; offline "Reconectar agora"; rejoin-failed pair | `test/presentation/screens/room_singer/singer_room_screen_test.dart:887` items below the lyrics; `S:893` options `greaterThanOrEqualTo(56)`; `S:909` "Reconectar agora"; `S:923` rejoin pair | ✅ PASS |
| SAL-07 | Only the lyrics scroll; header and progress above | `S:940` `lessThanOrEqualTo(lyricsTop)` at 390×844 100 % | ✅ PASS |
| SAL-08 | Current line is the largest text; "Próxima é sua" above its line | `S:961` `fontSize == lyricActive.fontSize`; `S:964` every other Text smaller; `S:967` label above the line | ✅ PASS |
| SAL-09 | Current line whole at every size and scale (100/130/200 %), with the 640 dp / 200 % exception handed to SAL-10. **Past 130 %, the song name and the master line scroll with the lyrics.** Compact mode: one previous line, a tighter card, `listTitle`, times on the bar's line, mix first, "Silenciar" on the metronome row or beside "Reconectar agora". Naipe stays one line unless measured. Footer scrollbar. "Trocar" brings the options into view. | Whole line: `S:1073` 4 sizes × 1.0/1.3 × 3 states; `S:1154` 2.0 at 844/960; at 640/200 the top of the line is in view, `S:1219`. "Silenciar" beside "Reconectar agora": `S:1282` (gap D closed). One line, no "Trocar": `S:1256`, `S:1265`. Scrollbar: `S:1378`. Previous line and padding: `S:1407` and following. **Title scrolls past 130 %: no assertion** (mutant M10 survives). | ❌ GAP (M10) |
| SAL-10 | 100/130 %: naipe, mix, "Silenciar", metronome row and "Reconectar agora" whole; with no naipe, the options. 200 % at ≥ 700 dp: naipe choice and "Silenciar" whole. 640 dp / 200 %: the controls win. That means the naipe choice ("chosen + Trocar, **or the options**"), "Silenciar" and "Reconectar agora" are whole, the bar shows no times while its semantics carry them, and the top of the current line stays in view. | `S:1084` per state at 4 sizes × 1.0/1.3; `S:1107` no naipe; `S:1165` 200 % at ≥ 700; `S:1187` controls whole at 640/200 for a chosen naipe; `S:1206` `contains('2:58')`; `S:1219` card top in the area. **No naipe at 640 dp / 200 %: no assertion** (mutant M19 survives). | ❌ GAP (M19) |
| SAL-11 | `expectLayoutMatrix`, both screens, 3 scales, 2 themes | `M:1523`; `S:842` (3 states) | ✅ PASS |
| SAL-12 | No UI literal; files off the guard list | `test/presentation/l10n/ui_literal_guard_test.dart:122` `expect(offenders, isEmpty)`; T21's new text `songPositionOf` comes from the ARB | ✅ PASS |
| SAL-13 | Texts word for word; notifiers via `l10nProvider` | Iteration 1 evidence holds; round 3 adds only `songPositionOf` | ✅ PASS |
| SAL-14 | All §6.9/§6.10 states still render | Full suite green (3034) | ✅ PASS |
| SAL-15 | Visitante keeps working | `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:197` group green (in M6/M12 runs) | ✅ PASS |

**Status**: ❌ Gaps present. Two clauses have no assertion: SAL-09 "title scrolls past 130 %" and SAL-10 "or the options" at 640 dp / 200 %.

### Iteration-2 gaps

| Gap | Status | Evidence |
| --- | ------ | -------- |
| A: "Silenciar" beside the primary below 700 dp (Mestre) | ✅ Closed | `M:1498`; mutants M15 (never compact) and M3 (`flex: 1`) are killed |
| D: "Silenciar" beside "Reconectar agora" (Cantor) | ✅ Closed | `S:1282`; mutants M16 (`silenceBesidePrimary` false) and M4 are killed |
| F: SAL-09 at 200 % (`RoomLayout` ignores `minMiddle`) | ✅ Closed | `S:1154`; mutant M14 (no `minMiddle`) is killed at 390×844 2.0 |

### The 640 dp checks skipped at 200 %

The 200 % loops at `S:1133` skip heights under 700 dp, and the T21 test at `S:1182` replaces them. **Coverage is not weakened for any spec rule.** SAL-09 hands the 640 dp / 200 % case to SAL-10's controls-win rule. That rule requires only the top of the current line in view, which `S:1219` asserts for every line in 3 states × 2 widths. SAL-10's controls at 640/200 were skipped in T19 and are now asserted (`S:1187`). The replacement does have one hole: it covers only states with a chosen naipe, which is gap M19.

---

## Discrimination Sensor

The sensor ran in a temp `git worktree` of b2dac94 under the session scratchpad, outside both project folders. `app_database.g.dart` was copied in and `flutter pub get` was run. Mutants were applied one at a time and restored after each run. Each run covered the affected screen tests, plus the naipe_selector, playback_progress and visitor tests where relevant. No mutant failed to compile.

| # | File:line | Mutation | Killed? |
| - | --------- | -------- | ------- |
| M1 | `lib/presentation/screens/room_singer/singer_room_screen.dart:91` | Always collapse the naipe (`> 0` → `>= 0`) | ✅ `S:1256` |
| M2 | `singer_room_screen.dart:91` | Never collapse | ✅ SAL-10 at 320×640 1.3 |
| M3 | `lib/presentation/screens/room_master/master_room_screen.dart:1062` | Primary `flex: 2` → 1 (Mestre) | ✅ `M:1498` test |
| M4 | `singer_room_screen.dart:631` | Primary `flex: 2` → 1 (Cantor) | ✅ `S:1282` test |
| M5 | `master_room_screen.dart:182` | No closing warning in the top block | ✅ 15 tests |
| M6 | `lib/presentation/widgets/naipe_selector.dart:92` | "Trocar" without `ensureVisible` | ⚪ Survived, equivalent within the matrix: a probe with 4 naipes at 4 sizes × 3 scales shows "Trocar" only in compact mode, where the naipe sits in the fixed slot that gets its height first; every option was whole with and without the call |
| M7 | `master_room_screen.dart:850` | `thumbVisibility: false` | ✅ `S:1378` |
| M8 | `singer_room_screen.dart:240` | `footerFromTop` ignores compact | ⚪ Survived, equivalent: whenever compact and no naipe, `split` puts the naipe in the fixed slot, so the scroll direction only reorders the mix |
| M9 | `singer_room_screen.dart:287` | Lyrics minimum from 1 line, not the tallest | ✅ 9 tests (SAL-09) |
| M10 | `singer_room_screen.dart:272` | `_titleScrolls` always false (title fixed past 130 %) | ❌ **Survived**. The verifier probe kills it (6 failures). |
| M11 | `singer_room_screen.dart:324` | Progress always shows times | ✅ `S:1182` tests |
| M12 | `lib/presentation/widgets/playback_progress.dart:94` | Semantics without the duration | ✅ `S:1206` |
| M13 | `singer_room_screen.dart:181` | No `footerFixed` split | ✅ `S:1182` tests |
| M14 | `master_room_screen.dart:904` | `RoomLayout` ignores `minMiddle` (old F) | ✅ `S:1154` at 390×844 2.0 |
| M15 | `master_room_screen.dart:994` | Mestre footer never compact (old A) | ✅ `M:1498` |
| M16 | `singer_room_screen.dart:589` | `silenceBesidePrimary` false (old D) | ✅ `S:1282` |
| M17 | `master_room_screen.dart:904` | Footer max ignores the fixed slot | ✅ 3 tests |
| M18 | `singer_room_screen.dart` (`_measureFooter`) | Always bar-only | ✅ REH-27 progress test |
| M19 | `singer_room_screen.dart:181` | `split` only with a chosen naipe | ❌ **Survived**. The verifier probe kills it (2 failures). |

**Verifier probe (scratch only).** Two checks ran on the real code:
- No naipe at 320×640 and 360×640, 2.0: the options and "Silenciar" are whole.
- At 4 sizes, 2.0: "Mestre: Marina" is inside the lyrics scrollable and the progress is outside it.

The real code passed 6/6. M10 failed 6 and M19 failed 2.

**Sensor depth**: lightweight+ (19 behavior mutants, 2 probes).
**Result**: 15/19 killed, 2 equivalent (M6, M8), 2 survived (M10, M19). FAIL.
After the scratch worktree was removed, the real tree's `git status --porcelain` matched the empty pre-sensor baseline.

---

## Gate Check

Run in the unmutated scratch worktree at b2dac94:
- `dart format --set-exit-if-changed lib test`: exit 0
- `flutter analyze`: no issues
- `py -3 scripts/check_layers.py --root .`: OK
- `flutter test`: 3034 passed, 0 failed, 0 skipped (iteration 2: 2989; +45)

---

## Gaps and Fix Plans

1. **M10: SAL-09 "past 130 %, the song name and the master line scroll with the lyrics" is untested (Major).**
   - Fix task: in the `S` real-font group, at 4 sizes and 2.0, assert that `find.text('Mestre: Marina')` is a descendant of `lyricsArea()` and `PlaybackProgress` is not. At 1.3, assert the opposite.
2. **M19: SAL-10 "the options" at 640 dp / 200 % is untested (Major).**
   - Fix task: add the no-naipe state (`_state(phase: playing, lyrics: ave)`) to the `S:1178` controls-win loop at 320×640 and 360×640, 2.0. Assert that `NaipeSelector` and "Silenciar" are fully visible.

No product code changes. Both tests pass on b2dac94 (probe).

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| SAL-01..08, SAL-11..15 | ✅ Verified |
| SAL-09 | ❌ Needs test (title scrolls past 130 %) |
| SAL-10 | ❌ Needs test (no naipe at 640 dp / 200 %) |

---

## Iteration history

- **Iteration 1**: FAIL. M15 (`_isCompact`) survived. Three spec-precision gaps (SAL-04 controls, SAL-09 wording, SAL-10 metronome row) were fixed in 718a390..35dc979.
- **Iteration 2**: FAIL. Mutants A, D and F survived: "Silenciar" beside the primary (Mestre), "Silenciar" beside "Reconectar agora" (Cantor), and SAL-09 at 200 %. Round 3 (fd75bc4..b2dac94, T15–T21) closed all three and added the user's controls-win rule.
- **Iteration 3** (this report): FAIL on two new untested clauses from T19/T21. This is the bounded third iteration, so the decision goes to the user: either add the two tests above, or accept them as known gaps.

---

## Summary

**Overall**: ❌ Not Ready. Two tests are missing; the product code is correct per the probe.
**Spec-anchored check**: 13/15 ACs fully covered; SAL-09 and SAL-10 each miss one clause.
**Sensor**: 15/19 killed, 2 equivalent, 2 survived (M10, M19).
**Gate**: 3034 passed, 0 failed; format, analyze and layers green.
**Lessons**: L-075 and L-076 recorded (candidates).
