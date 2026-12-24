# Align Time Validation

**Result:** PASS

- **Iteration:** 3
- **Diff range:** `69cf476..02d420e` (T1..T9)
- **Verifier:** independent (author != verifier), evidence-or-zero
- **Date:** 2026-12-23
- **Baseline:** 122/122 tests pass on `track_align_row_test`, `track_align_notifier_test`, `track_align_screen_test`, `multi_track_audio_engine_test` (isolated worktree `../_mut-align3` at HEAD).

Verdict reason: both iteration-2 survivors are now killed (F1 by ROW:554, N5 by SCR:580), the F1 variants on `loopStartMs`/`loopEndMs` are killed, and all 10 fresh behaviour-level mutants are killed. Every ALT-01..20 clause has discriminating evidence. Two low, non-AC depth gaps remain (below).

## Per-AC evidence

Paths: `ROW` = `test/presentation/widgets/track_align_row_test.dart`, `NOT` = `test/presentation/providers/track_align_notifier_test.dart`, `SCR` = `test/presentation/screens/track_align/track_align_screen_test.dart`, `ENG` = `test/infrastructure/audio/multi_track_audio_engine_test.dart`.

| AC | Clause(s) | Evidence (file:line) | Status |
| -- | --------- | -------------------- | ------ |
| ALT-01 | position = max(0, P - delay), `m:ss.s` | ROW:263, SCR:548 (killed G10) | Covered |
| ALT-01 | Geist Mono | ROW:275 | Covered |
| ALT-02 | P 5100, delays 0/1200 -> 0:05.1 / 0:03.9 | ROW:263 | Covered |
| ALT-03 | 0:00.0 and "entra em 0:00.8" | ROW:289; SCR:548 (killed G10) | Covered |
| ALT-04 | no "entra em" when P >= delay (incl. P == delay) | ROW:297 (killed G3) | Covered |
| ALT-05 | duration = engine's per-file duration | ENG:256 (killed G8); NOT:608, SCR:548 (killed G7) | Covered |
| ALT-05 | unknown -> only the position | ROW:309 | Covered |
| ALT-06 | caps at track duration | ROW:318 (killed G4) | Covered |
| ALT-07 | idle -> P = Início | NOT:552 (killed G1); SCR:548 | Covered |
| ALT-08 | stop -> back to Início (late ticks ignored) | NOT:575 (killed G2); SCR:548 | Covered |
| ALT-09 | new delay reflected without tick | ROW:335 (killed G10) | Covered |
| ALT-09 | new Início reflected without tick | NOT:552 (killed G1) | Covered |
| ALT-10 | muted: time at full opacity | ROW:346 (killed G6) | Covered |
| ALT-11 | three label variants | ROW:359 (killed G10) | Covered |
| ALT-11 | not a live region | ROW:359 (killed G5) | Covered |
| ALT-12 | needle at (P - Início)/(Fim - Início), clamped 0..1 | ROW:451 | Covered |
| ALT-13 | bars start at (delay - Início)/(Fim - Início), empty before | ROW:473 | Covered |
| ALT-14 | played `accent`, rest `text3`, light + dark | ROW:494 (killed G9) | Covered |
| ALT-15 | muted: wave + needle at 25% | ROW:528, ROW:157 (killed G6) | Covered |
| ALT-16 | new range or delay -> bars at the new place | ROW:536 | Covered |
| ALT-16 | new delay / Início / Fim -> wave actually repaints (`shouldRepaint`) | ROW:554 (killed F1, F1s, F1e; also asserts no repaint when unchanged) | Covered (iter. 2 gap closed) |
| ALT-17 | caption complement, below the fields | SCR:580 (killed N5) | Covered (iter. 2 gap closed) |
| ALT-18 | tick does not change state | NOT:592 | Covered |
| ALT-19 | only time + wave rebuild; header does not | ROW:577 (badge + wave identity over 10 ticks), ROW:514 (own layer) | Covered (depth: name/delay/M-S not individually pinned) |
| ALT-20 | subscription cancelled, ValueListenable disposed | NOT:616 (asserts listener gone + `addListener` throws) | Covered |
| Edge | 320 dp / 200% with the widest time line | SCR:796, SCR:817 (no overflow; `_expectTimesFit` SCR:851 measures only the Início/Fim fields) | Covered for overflow only |

## Discrimination sensor

Isolated worktree `../_mut-align3` at HEAD (detached), generated `app_database.g.dart` copied in. Each mutant applied by exact-string replacement, the four test files run, then reverted with `git checkout -- lib` in the worktree. Worktree removed afterwards; main tree code untouched.

| # | Mutant | Production file | Result | Killing test |
| - | ------ | --------------- | ------ | ------------ |
| F1 | `shouldRepaint` ignores `startDelayMs` | track_align_row.dart:371 | Killed | ROW:554 |
| F1s | `shouldRepaint` ignores `loopStartMs` | track_align_row.dart:372 | Killed | ROW:554 |
| F1e | `shouldRepaint` ignores `loopEndMs` | track_align_row.dart:373 | Killed | ROW:554 |
| N5 | "As ondas acima…" caption moved above the fields | track_align_screen.dart:344 | Killed | SCR:580 |
| G1 | idle `setLoopStart` no longer moves the position | track_align_notifier.dart:237 | Killed | NOT:552 |
| G2 | stop no longer resets the position to Início | track_align_notifier.dart:285 | Killed | NOT:575, SCR:548 |
| G3 | "entra em" shown at `P == delay` (`>` -> `>=`) | track_align_row.dart:231 | Killed | ROW:297 |
| G4 | position no longer capped at the duration | track_align_row.dart:228 | Killed | ROW:318 |
| G5 | time `Semantics` made a live region | track_align_row.dart:243 | Killed | ROW:359 |
| G6 | time wrapped in the muted `Opacity` too | track_align_row.dart:192 | Killed | ROW:346, ROW:157 |
| G7 | per-track duration taken from the song duration | track_align_notifier.dart:172 | Killed | NOT:608, SCR:548 |
| G8 | engine `trackDurationMs` returns the timeline duration | multi_track_audio_engine.dart:195 | Killed | ENG:256 (both tests) |
| G9 | every bar painted `accent` (no played/unplayed split) | track_align_row.dart:357 | Killed | ROW:494 light + dark |
| G10 | wait computed from delay only (ignores P) | track_align_row.dart:230 | Killed | ROW:289, ROW:297, ROW:335, ROW:359, SCR:548 |

**Score:** 14 killed / 14. Not re-run (proven equivalent in iteration 2): needle-fraction low clamp (N3), `MonoNumbersText` -> `Text` (F4), `shouldRepaint` ignoring `position` (F9).

## Ranked gaps

1. **Layout matrix does not measure the track time line, severity: low (Edge case, not an AC).** SCR:796/817 lay out the widest time (`entra em 0:01.2`, durations 3:15.0/3:14.2) and fail on overflow exceptions, but `_expectTimesFit` (SCR:851) checks only the Início/Fim `EditableText`s; a clipped `Wrap` child would pass. Fix: in `_expectTimesFit`, also assert each `find.textContaining('entra em', findRichText: true)` and `'/ 3:1'` text has `tester.getRect(...).right <= tester.view.physicalSize.width` and is found (wrapping allowed).
2. **ALT-19 header depth, severity: low.** ROW:577 pins `NaipeBadge` and wave identity across 10 ticks; the name, delay field and M/S toggles are not individually pinned. Fix: also capture `tester.widget(find.byType(MuteSoloToggle).first)` and the delay widget before the ticks and assert `identical` after.

## Iteration 2

Range `69cf476..22e2285`, verdict FAIL, 11/16 killed (3 equivalent). Gaps: (1) ALT-16 redraw unasserted, F1 survived (non-equivalent); (2) caption position not pinned, N5 survived; (3) layout matrix does not measure the time line; (4) ALT-19 header depth. Fixed by T9 (02d420e): gaps 1-2 closed; 3-4 remain low.

## Iteration 1

Range `69cf476..d4a79eb`, verdict FAIL, 18/20 killed. Gaps: (1) ALT-20 subscription cancel untested (M10 survived); (2) layout matrix never laid out the widest time line; (3) ALT-12 lower clamp untested; (4) ALT-14 named no token, light theme only; (5) ALT-19 depth. Fixed by T6 (6ed35c1), T7 (6c75309), T8 (22e2285): gaps 1-4 closed; gap 5 remained low.
