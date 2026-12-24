# Mute Listen Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

---

**Spec**: `.specs/features/mute-listen/spec.md`
**Design**: inline. New `ListenToggle` (`widgets/listen_toggle.dart`): `naipeName`, `listening`, `onTap`; height `minTouchTarget`, width fixed to the wider of "Ouvir"/"Mudo" (icon + label) at the current text scale, measured with `TextPainter` like the row's name. `TrackAlignRow` drops `solo`/`onSoloChanged` and the two `MuteSoloToggle`s; `muted` drives the name color and the toggle. `TrackAlignNotifier` drops `soloTrackId`/`setSolo`. `MuteSoloToggle` stays for `MixTrackRow`. Engine untouched. No new dependency.
**Branch**: `feature/mute-listen`
**Status**: Fix round 2 (Verifier iteration 2 FAIL: M15 survived)

---

## Test Coverage Matrix

> Guidelines: `CLAUDE.md` (Testing Rules), `AGENTS.md` §3, §5 and §7.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Widget (`listen_toggle.dart`) | widget, failure modes first | LST-02, 03, 05, 06, one assertion per clause (L-038) | `test/presentation/widgets/listen_toggle_test.dart` | `flutter test <file>` |
| Widget (`track_align_row.dart`) | widget, failure modes first | LST-01, 04, 07, 08, 10 | `test/presentation/widgets/track_align_row_test.dart` | `flutter test <file>` |
| Notifier (`track_align_notifier.dart`) | unit | LST-09, 11 | `test/presentation/providers/track_align_notifier_test.dart` | `flutter test <file>` |
| Screen (`track_align_screen.dart`) | widget | LST-08 layout matrix, LST-12 | `test/presentation/screens/track_align/` | `flutter test <dir>` |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task | `flutter test <task test files>` |
| Build | Last task | `dart format --set-exit-if-changed lib test && flutter analyze && py -3 scripts/check_layers.py --root . && flutter test` |

Flutter lives at `D:\flutter\bin` (AD-007): prepend it to `PATH`.

---

## Execution Plan

### Phase 1: Toggle, row, notifier, text (sequential)

```
T1 → T2 → T3 → T4
```

### Phase 2: Fix round 1 (sequential)

```
T5 → T6
```

### Phase 3: Fix round 2 (sequential)

```
T7
```

---

## Task Breakdown

### T1: `ListenToggle` component [x]

**What**: Button with speaker icon + "Ouvir" (`accentSoft` / `onAccentSoft`) or speaker-off icon + "Mudo" (`fillSecondary` / `text2`). Height ≥ `minTouchTarget`, same width in both states at 100/130/200 % text. Semantics: switch, label "Som de {naipe}", toggled when listening. Strings in `app_pt.arb`. COMPONENTS.md entry.
**Where**: `lib/presentation/widgets/listen_toggle.dart`, `lib/l10n/app_pt.arb` (+ generated), `docs/design/COMPONENTS.md`
**Depends on**: None
**Requirement**: LST-02, LST-03, LST-05, LST-06

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] Each AC clause has its own assertion (L-038)

**Tests**: widget
**Gate**: quick

---

### T2: Row uses `ListenToggle`, no solo [x]

**What**: `TrackAlignRow` shows one `ListenToggle` (tap → `onMuteChanged(!muted)`), drops `solo`/`onSoloChanged`, border always `divider` 1 dp, name `text2` when muted. Delay and toggle drop together below the name when they do not fit beside it; toggle below the delay when they do not fit side by side. Screen stops passing solo. COMPONENTS.md `TrackAlignRow` updated.
**Where**: `lib/presentation/widgets/track_align_row.dart`, `lib/presentation/screens/track_align/track_align_screen.dart`, `docs/design/COMPONENTS.md`
**Depends on**: T1
**Requirement**: LST-01, LST-04, LST-07, LST-08, LST-10

**Done when**:

- [x] Failure modes listed in the test file before the code
- [x] No overflow at 320/390 dp × 100/130/200 % (screen layout matrix)

**Tests**: widget
**Gate**: quick

---

### T3: Notifier without solo [x]

**What**: Remove `soloTrackId`, `clearSolo` and `setSolo` from `TrackAlignNotifier`/`TrackAlignState`; muting one track calls `setTrackMuted` for that track only and leaves the others' mute state as is; `setTrackSolo` is never called.
**Where**: `lib/presentation/providers/track_align_notifier.dart`
**Depends on**: T2
**Requirement**: LST-09, LST-11

**Done when**:

- [x] Test: mute Soprano then Contralto → one `setTrackMuted` call each, the other track unchanged in state, zero solo calls (the test song has no Tenor)

**Tests**: unit
**Gate**: quick

---

### T4: Screen instruction text [x]

**What**: `alignIntro` = "Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste." UI_SPEC §6.5 updated (one sound button, no solo, new instruction).
**Where**: `lib/l10n/app_pt.arb` (+ generated), `docs/design/UI_SPEC.md`
**Depends on**: T3
**Requirement**: LST-12

**Done when**:

- [x] Screen test finds the exact instruction
- [x] Build gate passes

**Tests**: widget
**Gate**: build

---

### T5: Test the all-muted edge case [x]

**What**: Verifier iteration 1: no test for "every track muted, the loop keeps running in silence"; mutant M14 (stop the test once every track is muted) survived. Notifier test: start the test, mute every track, a tick arrives; `testing` stays true, no stop reaches the engine, the position follows the tick.
**Where**: `test/presentation/providers/track_align_notifier_test.dart`
**Depends on**: None
**Requirement**: Edge case "todas as faixas mudas"

**Done when**:

- [x] The test passes on the code and fails with M14 applied

**Tests**: unit
**Gate**: quick

---

### T6: COMPONENTS props of `TrackAlignRow` without solo [x]

**What**: ui-reviewer finding 2 (severity 1): the props list of `TrackAlignRow` still names `solo` and `onSoloChanged`.
**Where**: `docs/design/COMPONENTS.md`
**Depends on**: T5
**Requirement**: LST-09

**Done when**:

- [x] The props list matches the constructor

**Tests**: none
**Gate**: quick

---

### T7: The all-muted test sees a pause too [x]

**What**: Verifier iteration 2: mutant M15 (pause the engine once every track is muted, `testing` stays true) survived, because the fake's `pause()` recorded nothing. The fake records `paused`; the all-muted test asserts it stays false.
**Where**: `test/presentation/providers/track_align_notifier_test.dart`
**Depends on**: T6
**Requirement**: Edge case "todas as faixas mudas"

**Done when**:

- [x] The test passes on the code and fails with M15 applied

**Tests**: unit
**Gate**: quick
