# Align Time Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/align-time/spec.md`
**Design**: inline. The engine gains `int? trackDurationMs(String trackId)`. `TrackAlignNotifier` exposes `ValueListenable<int> position` (timeline ms; the Início when not testing) and keeps `trackDurationMsByTrackId` in `TrackAlignState`, filled once on load. `TrackAlignRow` takes `position`, `loopStartMs`, `loopEndMs` and `trackDurationMs`; its header stays a plain build, and only a `_TrackTime` text and the `_Waveform` (bars + needle) sit inside a `ValueListenableBuilder`. No new dependency.
**Branch**: `feature/align-time`
**Status**: Fix round 2 done, awaiting re-verify (iteration 3)

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Infrastructure (`multi_track_audio_engine.dart`) | unit, failure modes first | per-track duration, unknown id | `test/infrastructure/audio/multi_track_audio_engine_test.dart` | `flutter test <file>` |
| Notifier (`track_align_notifier.dart`) | unit, failure modes first | ALT-07, 08, 18, 20 | `test/presentation/providers/track_align_notifier_test.dart` | `flutter test <file>` |
| Widget (`track_align_row.dart`) | widget, failure modes first | ALT-01..06, 09..16, one assertion per clause (L-038) | `test/presentation/widgets/track_align_row_test.dart` | `flutter test <file>` |
| Screen (`track_align_screen.dart`) | widget | ALT-17, 19, layout matrix | `test/presentation/screens/track_align/` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Data, row and screen (sequential)

```
T1 → T2 → T3 → T4 → T5
```

### Phase 2: Fix round 1 (sequential)

```
T6 → T7 → T8
```

### Phase 3: Fix round 2 (sequential)

```
T9
```

---

## Task Breakdown

### T1: Engine tells each track's file duration [x]

**What**: `AudioPlaybackEngine.trackDurationMs(String trackId)`: the loaded file's duration, `null` for an unknown id or an unknown duration. `MultiTrackAudioEngine` returns its `_fileDurationMsByTrackId` entry; the test fakes return `null` (or a test-driven map in `RecordingAudioEngine`).
**Where**: `lib/domain/audio/audio_playback_engine.dart`, `lib/infrastructure/audio/multi_track_audio_engine.dart`, `test/fixtures/recording_audio_engine.dart`, the six `_FakeAudioPlaybackEngine`s
**Depends on**: None
**Requirement**: ALT-05

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] Two loaded tracks report their own durations; an unknown id and a removed track report `null`

**Tests**: unit
**Gate**: quick

---

### T2: Notifier exposes the position and the track durations [x]

**What**: `ValueListenable<int> position`: engine ticks during the test; the Início when not testing, when the Início changes, and after stop. `TrackAlignState.trackDurationMsByTrackId` filled on load. Ticks never change the state. Dispose cancels the subscription and disposes the notifier.
**Where**: `lib/presentation/providers/track_align_notifier.dart`
**Depends on**: T1
**Requirement**: ALT-07, ALT-08, ALT-18, ALT-20

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] Each AC clause has its own assertion (L-038)

**Tests**: unit
**Gate**: quick

---

### T3: Row shows each track's time [x]

**What**: `TrackAlignRow` gets `position`, `loopStartMs`, `loopEndMs`, `trackDurationMs`. Under the waveform: `posição / duração` in Geist Mono (`TrackAlignDuration.format`), "entra em {tempo}" before the track enters, the position capped at the duration, full opacity when muted, semantics "Tempo de {naipe}: …" with no live region. New ARB keys. Only the time text listens to `position`. The screen passes the new props here (required props; the screen must compile), and its "Testar trecho" tests scroll to the fields, now below the taller rows.
**Where**: `lib/presentation/widgets/track_align_row.dart`, `lib/l10n/app_pt.arb` (+ generated)
**Depends on**: T2
**Requirement**: ALT-01..06, ALT-09..11

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] Each AC clause has its own assertion (L-038)

**Tests**: widget
**Gate**: quick

---

### T4: Waveform covers the tested range, with a needle [x]

**What**: `_Waveform` spans Início–Fim: bars start at `(atraso − Início)/(Fim − Início)` clamped to 0..1 (replaces the 6 px/s shift); needle at `(P − Início)/(Fim − Início)`; bars before the needle in `accent`, after it in a muted theme token; waveform and needle at 25% when muted. Only the waveform listens to `position`; the header does not rebuild per tick.
**Where**: `lib/presentation/widgets/track_align_row.dart`
**Depends on**: T3
**Requirement**: ALT-12..16, ALT-19

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] Over 10 ticks the header and the waveform widget stay the same instances (the needle repaints through `CustomPainter(repaint:)`)

**Tests**: widget
**Gate**: quick

---

### T5: Screen wiring, caption and docs [x]

**What**: the screen passes the notifier's `position`, the loop range and each track's duration to the rows; "Testar trecho" gets the caption "As ondas acima mostram este trecho." (a line under the title). Layout matrix (130%/200%, 320/390 dp) stays green with the new lines. Update `UI_SPEC.md` §6.5 and `COMPONENTS.md` (`TrackAlignRow`).
**Where**: `lib/presentation/screens/track_align/track_align_screen.dart`, `lib/l10n/app_pt.arb` (+ generated), `docs/design/UI_SPEC.md`, `docs/design/COMPONENTS.md`
**Depends on**: T4
**Requirement**: ALT-17, ALT-19

**Done when**:

- [x] A screen test drives engine ticks and sees each row's time change
- [x] Build gate passes

**Tests**: widget
**Gate**: build

---

### T6: Closing the screen cancels the position subscription [x]

**What**: Verifier gap 1 (surviving mutant M10): the ALT-20 test covers only the dispose. Start a test before closing, then assert the engine's position stream has no listener left.
**Where**: `test/presentation/providers/track_align_notifier_test.dart`
**Depends on**: None (after Phase 1)
**Requirement**: ALT-20

**Done when**:

- [x] The new assertion fails with `_positionSubscription?.cancel()` removed from `dispose` and passes with it

**Tests**: unit
**Gate**: quick

---

### T7: Unplayed bars readable, needle before the Início, repaint boundary [x]

**What**: ui-reviewer sev. 2: unplayed bars use `text3` (≥ 3:1 on `surface` in both themes) instead of `accentTrack` (1.5:1); spec ALT-14 names the token (Verifier gap 4) and its test runs in both themes. Verifier gap 3: a position before the Início puts the needle at x ≈ 0. ui-reviewer sev. 1: `RepaintBoundary` around the waveform.
**Where**: `lib/presentation/widgets/track_align_row.dart`, `test/presentation/widgets/track_align_row_test.dart`, `.specs/features/align-time/spec.md`, `docs/design/UI_SPEC.md`, `docs/design/COMPONENTS.md`
**Depends on**: T6
**Requirement**: ALT-12, ALT-14

**Done when**:

- [x] The colour (both themes) and `RepaintBoundary` assertions went red before the code change; the needle-before-Início case passed at once (the clamp already existed: a coverage gap, not a bug)

**Tests**: widget
**Gate**: quick

---

### T8: Caption below the fields; layout matrix sees the widest time [x]

**What**: ui-reviewer sev. 1: the caption sat glued to "Testar trecho" in the same style; move it below the Início/Fim fields. Verifier gap 2 / ui-reviewer: the layout matrix and the 320 dp tests give a track a duration and a delay, so `0:00.0 / 3:15.0` with "entra em" is laid out at 200%.
**Where**: `lib/presentation/screens/track_align/track_align_screen.dart`, `test/presentation/screens/track_align/track_align_screen_test.dart`
**Depends on**: T7
**Requirement**: ALT-17, ALT-01, ALT-03

**Done when**:

- [x] Build gate passes (3204). One unrelated test (`rehearsal_member_visitor_test.dart`, VIS-05..07) failed once under full-suite load and passed 3/3 alone and on the rerun

**Tests**: widget
**Gate**: build

---

### T9: A new delay or range repaints the wave; the caption stays under the fields [x]

**What**: Verifier iteration 2, surviving mutant F1: the ALT-16 test painted the new painter by hand, so dropping `startDelayMs` from `shouldRepaint` went unseen (behind its `RepaintBoundary` the idle wave gets no ticks). Assert `shouldRepaint` is true after a delay, Início and Fim change and false for an identical row. Surviving mutant N5: pin the caption below the "Fim" field.
**Where**: `test/presentation/widgets/track_align_row_test.dart`, `test/presentation/screens/track_align/track_align_screen_test.dart`
**Depends on**: None (after Phase 2)
**Requirement**: ALT-16, ALT-17

**Done when**:

- [x] Each of the three `shouldRepaint` comparisons removed fails the new test; the caption moved above the fields fails the ALT-17 test; clean code passes

**Tests**: widget
**Gate**: quick
