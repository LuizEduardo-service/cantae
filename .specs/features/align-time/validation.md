# Align Time Validation

**Result:** FAIL

- **Iteration:** 2
- **Diff range:** `69cf476..22e2285` (T1..T8)
- **Verifier:** independent (author != verifier), evidence-or-zero
- **Date:** 2026-12-23
- **Baseline:** 121/121 tests pass on `track_align_row_test`, `track_align_notifier_test`, `track_align_screen_test`, `multi_track_audio_engine_test` (isolated worktree `../_mut-align2` at HEAD).

Verdict reason: every iteration-1 gap is closed (M10 now killed), but a fresh mutant on ALT-16 survives. Dropping `old.startDelayMs != startDelayMs` from `_WavePainter.shouldRepaint` passes every test: the ALT-16 test calls the *new* painter's `paint` directly, so it never checks that the render object repaints. On the screen, with the wave on its own `RepaintBoundary` and no tick while idle, a new delay would leave the old bars drawn. A probe assertion (below) kills it and passes on clean code, so the mutant is not equivalent.

## Per-AC evidence

Paths: `ROW` = `test/presentation/widgets/track_align_row_test.dart`, `NOT` = `test/presentation/providers/track_align_notifier_test.dart`, `SCR` = `test/presentation/screens/track_align/track_align_screen_test.dart`, `ENG` = `test/infrastructure/audio/multi_track_audio_engine_test.dart`.

| AC | Clause(s) | Evidence (file:line) | Status |
| -- | --------- | -------------------- | ------ |
| ALT-01 | position = max(0, P - delay), `m:ss.s` | ROW:263, SCR:548 | Covered |
| ALT-01 | Geist Mono | ROW:275 (assert ROW:286) | Covered |
| ALT-02 | P 5100, delays 0/1200 -> 0:05.1 / 0:03.9 | ROW:263 | Covered |
| ALT-03 | 0:00.0 and "entra em 0:00.8" | ROW:289; SCR:548 | Covered |
| ALT-04 | no "entra em" when P >= delay | ROW:297; SCR:548 | Covered |
| ALT-05 | duration = engine's per-file duration | ENG:257, ENG:275, ENG:284; NOT:608; SCR:548 | Covered |
| ALT-05 | unknown -> only the position | ROW:309 (killed F5) | Covered |
| ALT-06 | caps at track duration | ROW:318 | Covered |
| ALT-07 | idle -> P = Início | NOT:552; SCR:548 | Covered |
| ALT-08 | stop -> back to Início (late ticks ignored) | NOT:575 (killed F6); SCR:548 | Covered |
| ALT-09 | new delay reflected without tick | ROW:335 | Covered |
| ALT-09 | new Início reflected without tick | NOT:552 | Covered |
| ALT-10 | muted: time at full opacity | ROW:346 | Covered |
| ALT-11 | three label variants | ROW:359 (killed F2, F5) | Covered |
| ALT-11 | not a live region | ROW:373 | Covered |
| ALT-12 | needle at (P - Início)/(Fim - Início), colour `text` | ROW:451 (killed F8) | Covered |
| ALT-12 | clamped at Fim | ROW:460 | Covered |
| ALT-12 | clamped at Início (gap 3 of iter. 1) | ROW:466 (killed N3b; N3 equivalent) | Covered |
| ALT-13 | bars start at (delay - Início)/(Fim - Início), empty before | ROW:473 (killed F7) | Covered |
| ALT-14 | played `accent`, rest `text3`, light theme | ROW:494 light (killed N1) | Covered |
| ALT-14 | same, dark theme (gap 4 of iter. 1) | ROW:494 dark (killed N1) | Covered |
| ALT-15 | muted: wave + needle at 25% | ROW:528, ROW:157 (killed F3) | Covered |
| ALT-16 | new range or delay -> bars at the new place (painter output) | ROW:536 | Covered |
| ALT-16 | new range or delay -> the wave is actually **redrawn** | none: ROW:536 paints the new painter by hand; `shouldRepaint` unchecked (F1 survives) | **Zero evidence** |
| ALT-17 | caption complement | SCR:580 (killed N4) | Covered |
| ALT-18 | tick does not change state | NOT:592 | Covered |
| ALT-19 | only time + wave rebuild; header does not | ROW:552 (badge + wave identity) | Covered (depth: name/delay/M-S not individually pinned) |
| ALT-19 | wave repaints on its own layer (ui-reviewer) | ROW:514 (killed N2) | Covered |
| ALT-20 | position listening cancelled (gap 1 of iter. 1) | NOT:630 + NOT:636 (killed M10) | Covered |
| ALT-20 | ValueListenable disposed | NOT:616 | Covered |
| Edge | 320 dp / 200% with the widest time line (gap 2 of iter. 1) | SCR:791, SCR:811 (fixture: durations 3:15.0/3:14.2, soprano delay 1.2 s) | Covered (no overflow asserted; the time text itself is not measured) |

## Discrimination sensor

Isolated worktree `../_mut-align2` at HEAD (detached), generated `app_database.g.dart` copied in. Each mutant applied, the four test files run, then reverted. Worktree removed afterwards; main tree code untouched.

| # | Mutant | Production file | Result | Killing test |
| - | ------ | --------------- | ------ | ------------ |
| M10 | `_positionSubscription?.cancel()` removed from `dispose` | track_align_notifier.dart:344 | Killed | NOT:616 (assert NOT:636) |
| N1 | unplayed colour back to `accentTrack` | track_align_row.dart:308 | Killed | ROW:494 light + dark |
| N2 | `RepaintBoundary` removed (`KeyedSubtree`) | track_align_row.dart:291 | Killed | ROW:514 |
| N3 | needle fraction unclamped at the low end | track_align_row.dart:349 | Survived (equivalent: `needleLeft` clamps again; bar colours unchanged) | - |
| N3b | `needleLeft` clamp lower bound removed | track_align_row.dart:361 | Killed | ROW:451 (ROW:466 case) |
| N4 | "As ondas acima…" caption removed | track_align_screen.dart:346 | Killed | SCR:580 |
| N5 | caption moved back above the fields | track_align_screen.dart:346 | Survived (not an AC; UI_SPEC §6.5 says "abaixo dos campos") | - |
| F1 | `shouldRepaint` ignores `startDelayMs` | track_align_row.dart:371 | **Survived** (non-equivalent, see probe) | - |
| F2 | "entra em" label reads the position, not the wait | track_align_row.dart:236 | Killed | ROW:359 |
| F3 | muted opacity 0.25 -> 0.5 | track_align_row.dart:182 | Killed | ROW:528, ROW:157, SCR (mudo/solo) |
| F4 | `MonoNumbersText` -> `Text` for the time | track_align_row.dart:248 | Survived (equivalent: style is already `CantaeTypography.mono`) | - |
| F5 | unknown duration treated as 0 | track_align_row.dart:196 | Killed | ROW:309, ROW:359 |
| F6 | stop no longer cancels the position subscription | track_align_notifier.dart:281 | Killed | NOT:575 |
| F7 | bars-start boundary `left < startX` -> `left + slot < startX` | track_align_row.dart:352 | Killed | ROW:473 |
| F8 | needle colour `text` -> `text2` | track_align_row.dart:309 | Killed | ROW:451 |
| F9 | `shouldRepaint` ignores `position` | track_align_row.dart:374 | Survived (equivalent: the same listenable drives `repaint:`) | - |

**Score:** 11 killed / 16 (11/13 non-equivalent; N3, F4, F9 equivalent). Non-equivalent survivors: F1 (AC), N5 (non-AC).

Probe for F1 (run in the worktree, then discarded): in ROW:536 keep `before = renderObject<RenderCustomPaint>(wave).painter`, pump the new delay, then `expect(painter.shouldRepaint(before), isTrue)`. Fails under F1, passes on clean code.

## Ranked gaps

1. **ALT-16 redraw clause unasserted (F1 survives), severity: AC gap.** A dropped field in `_WavePainter.shouldRepaint` leaves stale bars on screen while idle (the wave sits behind its own `RepaintBoundary`, and only ticks force a paint). Fix: in ROW:536 assert `newPainter.shouldRepaint(oldPainter)` is true after each change (delay, Início, Fim), as in the probe above.
2. **Caption position not pinned (N5 survives), severity: low.** The ui-reviewer fix (caption below the fields) can regress silently. Fix: in SCR:580 assert `tester.getTopLeft(caption).dy > tester.getBottomLeft(find.text('Fim')).dy`.
3. **Layout matrix does not measure the time line, severity: low.** SCR:791/811 now lay out the widest time but only check overflow exceptions and the time fields; a clipped `Wrap` child would pass. Fix: assert `find.text('entra em 0:01.2', findRichText: true)` is found and inside the viewport width.
4. **ALT-19 header depth, severity: low.** Only `NaipeBadge` and wave identity pinned (unchanged from iteration 1).

## Iteration 1

Range `69cf476..d4a79eb`, verdict FAIL, 18/20 mutants killed. Gaps: (1) ALT-20 subscription cancel untested (M10 survived); (2) layout matrix never laid out the widest time line; (3) ALT-12 lower clamp untested; (4) ALT-14 named no token, light theme only; (5) ALT-19 depth. Fixed by T6 (6ed35c1), T7 (6c75309), T8 (22e2285): gaps 1-4 closed; gap 5 remains low.
