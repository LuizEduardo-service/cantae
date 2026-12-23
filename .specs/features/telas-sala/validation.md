# Telas da sala Validation

**Result:** FAIL

**Date**: 2026-12-23
**Spec**: `.specs/features/telas-sala/spec.md`
**Diff range**: `develop..feature/telas-sala` (28928be..837fdfe, 13 commits)
**Verifier**: independent sub-agent (author ≠ verifier)

One surviving mutant blocks the feature: the "below 700 dp" compact layout of the Tela do Cantor has no test. Every SAL AC has spec-anchored evidence and 15 of 16 mutants were killed. The fix is one widget test.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1-T5 | ✅ Done | Texts in the ARB; guard list trimmed |
| T6 | ✅ Done | `minSegmentHeight`, naipe options 56 dp |
| T7 | ✅ Done | `LyricView.keepCurrentInView` |
| T8 | ✅ Done | Master layout, `RoomFixedPanel` |
| T9 | ⚠️ Partial | Compact gaps (< 700 dp) implemented, untested (mutant M15 survived) |

---

## Spec-Anchored Acceptance Criteria

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| SAL-01 | "Encerrar" left, "Sala 4827" right; full-width requests button below opens the sheet; no "Encerrar" in footer | `test/presentation/screens/room_master/master_room_screen_test.dart:1354` `expect(end.left, lessThan(code.left))`; `:1370` `expect(button.width, 390 - 2 * CantaeSpacing.space5)`; `:1374` `find.text('Pedidos para entrar'), findsOneWidget`; `:1431` DestructiveButton not in body | ✅ PASS |
| SAL-02 | Footer order: warning, "Manter aberta", "Trecho recusado", controls, "Silenciar", reason, primary | `master_room_screen_test.dart:1402` `expect(top, greaterThanOrEqualTo(previous))` over the 7 items; `:1405` no "Silenciar" in body | ✅ PASS |
| SAL-03 | Only the middle scrolls; naipe, mix, list in it; "Silenciar", primary out | `master_room_screen_test.dart:1422` (inside, `findsWidgets`), `:1431` (outside, `findsNothing`) | ✅ PASS |
| SAL-04 | 8 people: primary and "Silenciar" fully visible at 4 sizes × 100/130 % | `master_room_screen_test.dart:1449-1450` `expectFullyVisible(...)` (screen and every enclosing viewport) | ✅ PASS (see gap 2) |
| SAL-05 | "Encerrar" and system back show "Encerrar a sala?" | `master_room_screen_test.dart:638` and `:662` `expect(find.text('Encerrar a sala?'), findsOneWidget)` | ✅ PASS |
| SAL-06 | Footer: "Seu naipe" (≥ 56 dp), mix, metronome row, "Silenciar"; offline "Reconectar agora"; rejoin failed "Sair" + "Pedir para entrar de novo" | `test/presentation/screens/room_singer/singer_room_screen_test.dart:829` (below lyrics), `:835` `greaterThanOrEqualTo(56)`; `:847-866` offline/rejoin in footer; `test/presentation/widgets/naipe_selector_test.dart:339` row and stacked ≥ 56 | ✅ PASS |
| SAL-07 | Only lyrics scroll; title, "Mestre: Marina", progress above | `singer_room_screen_test.dart:881` `lessThanOrEqualTo(lyricsTop)`; `:884` LyricView inside the scroll | ✅ PASS |
| SAL-08 | Current line the largest text; "Próxima é sua" above its line | `singer_room_screen_test.dart:902` `fontSize == lyricActive.fontSize`; `:905` every other Text smaller; `:909` label bottom ≤ line top | ✅ PASS |
| SAL-09 | < 700 dp: one previous line; current line fully visible as the song advances | `singer_room_screen_test.dart:935-941` (one previous line, card inside lyrics viewport); `test/presentation/widgets/lyric_view_test.dart:219-220` | ⚠️ Spec-precision gap (see gap 3) |
| SAL-10 | Naipe, mix, "Silenciar" fully visible at 4 sizes × 100/130 % | `singer_room_screen_test.dart:961-963` `expectFullyVisible(...)` | ✅ PASS (see gap 4) |
| SAL-11 | `expectLayoutMatrix`, 4 sizes × 3 scales × 2 themes, both screens | `master_room_screen_test.dart:1457`; `singer_room_screen_test.dart:991` (3 states); regressions `test/presentation/widgets/mix_slider_test.dart:113`, `test/presentation/widgets/playback_progress_test.dart:222` | ✅ PASS |
| SAL-12 | 5 files without UI literal, off the `redesign` list | `test/presentation/l10n/ui_literal_guard_test.dart:121` `expect(offenders, isEmpty)` with the 5 paths removed from `:10` | ✅ PASS |
| SAL-13 | Texts word for word; notifiers read `l10nProvider` | Provider tests unchanged by the diff and green, e.g. `test/presentation/providers/master_room_notifier_test.dart:172` `'Iniciar para todos'`, `test/presentation/providers/singer_room_notifier_test.dart:92` `'Reconectar agora'`; verifier script: all 107 removed UI literals found verbatim in `app_pt.arb`; `lib/presentation/providers/master_room_notifier.dart:289` `_ref.read(l10nProvider)` | ✅ PASS |
| SAL-14 | Every §6.9/§6.10 state still renders (existing tests green) | Full suite green; `master_room_screen_test.dart:631-662`, singer state tests unchanged except layout group | ✅ PASS |
| SAL-15 | Visitor keeps working | `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:203` green; Visitor uses only `RoomLyrics` with `keepCurrentInView` default off | ✅ PASS |

### Author-reported deviations

| Deviation | Judgment |
| --------- | -------- |
| `RoomFixedPanel` caps the footer (Mestre 50 %, Cantor 70 %), scrolls inside, primary first | Within SAL-11 ("scroll inside itself rather than overflow"); 70 % is written into UI_SPEC §6.10. Reverse order is pinned: M1 killed by SAL-04. Accepted. |
| SAL-10 tested only without the metronome row | Behavior holds: a verifier probe (metronome on, and offline) at 4 sizes × 100/130 % passed 16/16. Test gap only (gap 4). |
| SAL-09 test uses one-word lines | Accepted with a spec-precision note (gap 3). |
| Two existing master tests changed (scroll first) | `master_room_screen_test.dart:756-772`, `:1284-1289`: same assertions, only the scrollable is chosen; not weakened. Accepted. |
| Not done: icons on "Silenciar"/primary; letter + full name per naipe option | Not in any SAL AC. "com ícone" on the primary predates this feature in UI_SPEC §6.9. Follow-up, not a gap of this spec. |

---

## Discrimination Sensor

Temp worktree of 837fdfe outside both project folders; one mutant at a time; affected test dirs run.

| # | File | Mutation | Killed? |
| - | ---- | -------- | ------- |
| M1 | `master_room_screen.dart:677` | `RoomFixedPanel` scrolls top-first (`reverse: true` removed) | ✅ SAL-04 |
| M2 | `master_room_screen.dart:353` | "Silenciar" also in the scrolling body | ✅ SAL-02, SAL-03 |
| M3 | `master_room_screen.dart:789` | "Silenciar" removed from the footer | ✅ |
| M4 | `master_room_screen.dart:165` | "Encerrar" and "Sala 4827" swapped | ✅ SAL-01 |
| M5 | `master_room_screen.dart:178` | Requests button only with 2+ requests | ✅ SAL-01 |
| M6 | `master_room_screen.dart:666` | Footer cap 0.5 → 0.2 | ✅ SAL-02 |
| M7 | `master_room_screen.dart:168` | "Encerrar" disabled | ✅ SAL-05 |
| M8 | `singer_room_screen.dart:322` | `keepCurrentInView: false` | ✅ SAL-09 |
| M9 | `lyric_view.dart:124` | Never scrolls to the current line | ✅ |
| M10 | `naipe_selector.dart:32` | Option height 56 → 48 | ✅ SAL-06 |
| M11 | `singer_room_screen.dart:221` | Title back to `titlePage` (32) | ✅ SAL-07, SAL-08 |
| M12 | `singer_room_screen.dart:156` | Singer footer cap 0.7 → 0.5 | ✅ SAL-10, SAL-11 |
| M13 | `singer_room_screen.dart:441` | Naipe out of the singer footer | ✅ SAL-06, SAL-10 |
| M14 | `lib/l10n/app_localizations_pt.dart:491` | "Encerrar a sala?" reworded | ✅ SAL-05, SAL-13 |
| M15 | `singer_room_screen.dart:182` | `_compactHeight` 700 → 0 (never compact) | ❌ Survived |

**Sensor depth**: lightweight+ (15 behavior mutants, plus one invalid compile-error variant of M4 discarded and rerun as a real swap).
**Result**: 15/16 killed (M15 survived) - FAIL.
Real-tree `git status --porcelain` matched the empty pre-sensor baseline after both scratch worktrees were removed.

---

## Gate Check

- `dart format --set-exit-if-changed lib test`: exit 0
- `flutter analyze`: no issues
- `py -3 scripts/check_layers.py --root .`: OK
- `flutter test`: 2901 passed, 0 failed (run as `test/presentation test/infrastructure` = 1722 under parallel load, and `test/data test/domain test/e2e test/main_test.dart` = 1179)
- Skipped: none

### Flaky `singer_room_notifier_test` ("with a real room" › "Sair" leaves…)

Not caused by this feature. The diff touches `singer_room_notifier.dart` only for texts and formatting, and nothing in `lib/infrastructure` or `lib/data`. On `develop` the "with a real room" group passed 5/5 while a 1722-test run ran in parallel; that loaded run (feature branch) also passed this test. Errno 10054 is a Windows connection reset during `TcpSessionTransport.send` (`lib/infrastructure/network/tcp_session_transport.dart:83`, `await write` rethrows a flush on a reset peer), a pre-existing transport race on leave.

---

## Gaps and Fix Plans

1. **Surviving mutant M15 - compact layout untested (Major, blocks PASS).** `singer_room_screen.dart:182` `_isCompact` drives the smaller gaps of the header, lyrics and panel below 700 dp (spec Assumptions "Compact height", UI_SPEC §6.10 "Telas baixas"); no test tells 640 from 844.
   - Fix task: in `singer_room_screen_test.dart` layout group, assert a gap that differs, e.g. the space between `NaipeSelector` bottom and `MixSlider` top is `CantaeSpacing.space2` at 360×640 and `CantaeSpacing.space4` at 390×844.
2. **Spec-precision gap - Goal vs SAL-04 (Minor).** The Goal says "rehearsal controls at one tap, without scrolling"; SAL-04 only names the primary and "Silenciar". A verifier probe (8 people, metronome on, stopped) found `MasterRoomControls` partly scrolled out of the master footer: 8 dp at 320×640 100 %, 120 dp at 320×640 130 %, and also at 360×640 130 % (the cut part is the disabled-reason lines at the top of the controls). Decide: accept (SAL-04 as written), or add an AC for the loop/metronome row.
3. **Spec-precision gap - SAL-09 (Minor).** "Fully visible" is unreachable for a lyric line that wraps taller than the lyrics area at 640 dp; the test uses one-word lines. Also, one previous line shows at every height (`LyricView` has one), so "WHILE below 700 dp" has no observable difference for the line count. Tighten SAL-09 wording if it matters.
4. **Coverage gap - SAL-10 without the metronome row (Minor).** Behavior verified by probe; add the metronome-on state to the loop at `singer_room_screen_test.dart:946` so it stays pinned.

---

## Requirement Traceability Update

| Requirement | New Status |
| ----------- | ---------- |
| SAL-01..08, SAL-10..15 | ✅ Verified |
| SAL-09 | ⚠️ Verified with spec-precision gap; compact layout needs a test (M15) |

---

## Summary

**Overall**: ❌ Not Ready - one small test missing.
**Spec-anchored check**: 15/15 ACs have evidence; 2 spec-precision gaps flagged (Goal vs SAL-04, SAL-09).
**Sensor**: 15/16 killed (M15 survived).
**Gate**: 2901 passed, 0 failed; format, analyze, layers green.
**Next step**: fix task 1, then re-verify.
