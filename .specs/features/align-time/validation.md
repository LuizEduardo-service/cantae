# Align Time Validation

**Result:** FAIL

- **Diff range:** `69cf476..d4a79eb` (T1..T5)
- **Verifier:** independent (author != verifier), evidence-or-zero
- **Date:** 2026-12-23
- **Baseline:** 119/119 tests pass on `track_align_row_test`, `track_align_notifier_test`, `track_align_screen_test`, `multi_track_audio_engine_test` (isolated worktree at HEAD).

Verdict reason: ALT-20 is a compound AC ("listening cancelled" AND "ValueListenable disposed"); only the second clause has an assertion. Mutant M10 (drop the subscription cancel in `dispose`) survives. Everything else is covered and discriminating.

## Per-AC evidence

Paths: `ROW` = `test/presentation/widgets/track_align_row_test.dart`, `NOT` = `test/presentation/providers/track_align_notifier_test.dart`, `SCR` = `test/presentation/screens/track_align/track_align_screen_test.dart`, `ENG` = `test/infrastructure/audio/multi_track_audio_engine_test.dart`.

| AC | Clause(s) | Evidence (file:line) | Status |
| -- | --------- | -------------------- | ------ |
| ALT-01 | position = max(0, P - delay), `m:ss.s` | ROW:263, SCR:548 (killed M01) | Covered |
| ALT-01 | Geist Mono | ROW:275 (span fontFamily == mono) | Covered |
| ALT-02 | P 5100, delays 0/1200 -> 0:05.1 / 0:03.9 | ROW:263 | Covered |
| ALT-03 | 0:00.0 and "entra em 0:00.8" | ROW:289; SCR:548 ("entra em 0:01.2") | Covered |
| ALT-04 | no "entra em" when P >= delay (boundary P == delay) | ROW:297 (killed M04) | Covered |
| ALT-05 | duration = engine's per-file duration | ENG:257, ENG:275, ENG:284 (killed M16); NOT:607, SCR:548 (killed M20) | Covered |
| ALT-05 | unknown -> only the position | ROW:309 | Covered |
| ALT-06 | caps at track duration | ROW:318 (killed M03) | Covered |
| ALT-07 | idle -> P = Início | NOT:551 (killed M07); SCR:548 (initial 0) | Covered |
| ALT-08 | stop -> back to Início | NOT:574, SCR:548 (killed M06) | Covered |
| ALT-09 | new delay reflected without tick | ROW:335 | Covered |
| ALT-09 | new Início reflected without tick | NOT:551 (position updates on setLoopStart) | Covered |
| ALT-10 | muted: time at full opacity | ROW:346 (killed M14) | Covered |
| ALT-11 | three label variants | ROW:359 | Covered |
| ALT-11 | not a live region | ROW:359 `isSemantics(isLiveRegion: false)` (killed M17) | Covered |
| ALT-12 | needle at (P - Início)/(Fim - Início), clamped to [0,1] | ROW:451 (killed M13, M19); lower clamp (P < Início) not asserted | Covered (upper bound only) |
| ALT-13 | bars start at (delay - Início)/(Fim - Início), clamped; empty before | ROW:467 (killed M11) | Covered |
| ALT-14 | played = accent, rest = muted tone | ROW:486 (killed M12); light theme only | Covered |
| ALT-15 | muted: wave + needle at 25% | ROW:504 (needle painted inside the same Opacity) | Covered |
| ALT-16 | range or delay change redraws bars | ROW:512 | Covered |
| ALT-17 | caption complement | SCR:580 (killed M18) | Covered |
| ALT-18 | tick does not change state | NOT:591 (killed M08, M05) | Covered |
| ALT-19 | only time + wave rebuild; header does not | ROW:528 (killed M15); asserts NaipeBadge + wave widget identity only | Covered |
| ALT-20 | ValueListenable disposed | NOT:615 (killed M09) | Covered |
| ALT-20 | position listening cancelled | none (M10 survives; NOT:375 covers cancel on stop, not on dispose) | **Zero evidence** |

## Discrimination sensor

Isolated worktree `../_mut-align` at HEAD (detached), each mutant applied, the four test files above run, then reverted. Worktree removed afterwards; main tree unchanged.

| # | Mutant | Production file:line | Result | Killing test |
| - | ------ | -------------------- | ------ | ------------ |
| M01 | delay not subtracted | lib/presentation/widgets/track_align_row.dart:227 | Killed | ROW:263, ROW:289, ROW:297, ROW:335, ROW:359, SCR:548 |
| M02 | `max(0, …)` dropped | track_align_row.dart:227 | Survived (equivalent: `TrackAlignDuration.format` clamps negatives, row.dart:21) | - |
| M03 | cap at track duration dropped | track_align_row.dart:228 | Killed | ROW:318 |
| M04 | "entra em" `>` -> `>=` | track_align_row.dart:231 | Killed | ROW:297 |
| M05 | `_position.value = positionMs` removed | lib/presentation/providers/track_align_notifier.dart:269 | Killed | NOT:564, NOT:591, SCR:548 |
| M06 | stop does not reset to Início | track_align_notifier.dart:285 | Killed | NOT:574, SCR:548 |
| M07 | setLoopStart does not update idle position | track_align_notifier.dart:237 | Killed | NOT:551 |
| M08 | state changed per tick | track_align_notifier.dart:269 | Killed | NOT:591 |
| M09 | `_position.dispose()` removed | track_align_notifier.dart:345 | Killed | NOT:615 |
| M10 | subscription not cancelled in `dispose` | track_align_notifier.dart:344 | **Survived** | - |
| M11 | bars start ignores loopStart | track_align_row.dart:345 | Killed | ROW:467 |
| M12 | played/unplayed colour inverted | track_align_row.dart:354 | Killed | ROW:486 |
| M13 | needle rect not clamped | track_align_row.dart:358 | Killed | ROW:451 |
| M14 | Opacity wraps the time text | track_align_row.dart:192 | Killed | ROW:346 (+ pre-existing muted test) |
| M15 | ValueListenableBuilder wraps the whole card | track_align_row.dart:114 | Killed | ROW:528 |
| M16 | `trackDurationMs` includes the start delay | lib/infrastructure/audio/multi_track_audio_engine.dart:195 | Killed | ENG:257 |
| M17 | time semantics marked liveRegion | track_align_row.dart:243 | Killed | ROW:359 |
| M18 | "Testar trecho" caption removed | lib/presentation/screens/track_align/track_align_screen.dart:332 | Killed | SCR:580 |
| M19 | needle ignores loopStart | track_align_row.dart:346 | Killed | ROW:451 |
| M20 | per-track durations never reach the state | track_align_notifier.dart:172 | Killed | NOT:607, SCR:548 |

**Score:** 18 killed / 20 (18/19 non-equivalent; M02 equivalent).

## Ranked gaps

1. **ALT-20 clause 1 unasserted (M10 survives), severity: AC gap.** Removing `_positionSubscription?.cancel()` from `TrackAlignNotifier.dispose` passes every test; a late engine tick would then write to a disposed `ValueNotifier`. Fix: in NOT:615 start a test (`toggleTest`) before disposing, then assert the fake engine's position stream has no listener (`_positionController.hasListener == false`), or emit a tick after `container.dispose()` and expect no error.
2. **Layout edge case not exercised with real content, severity: low.** The 320 dp / 200% matrix (SCR:784, SCR:806) runs with no track durations and zero delays, so the widest time line (`0:00.0 / 3:15.0` + `entra em 0:01.2`) is never laid out at 200%. Fix: give the matrix fixture `trackDurations` and a non-zero delay.
3. **ALT-12 lower clamp not asserted, severity: low.** Only P > Fim is tested; P < Início (possible right after a seek when Início moves during a test) is not. Fix: add a case with `position < loopStartMs` expecting the needle at x ≈ 0.
4. **ALT-14 spec precision, severity: low.** "um tom apagado do tema" names no token; the implementation and test pin `accentTrack`, light theme only. Fix: name `accentTrack` in the spec and run ALT-14 in the dark theme too.
5. **ALT-19 header scope, severity: low.** The test pins identity of `NaipeBadge` and the wave only; name, delay field and M/S are not individually checked. M15 (whole-card rebuild) is still killed, so this is coverage depth, not a hole.
