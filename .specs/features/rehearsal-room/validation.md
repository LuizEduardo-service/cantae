# rehearsal-room — feature validation

## Validation: rehearsal-room - FAIL

**Result**: FAIL (re-verification iteration 1 of 3). 2 mutants survived (M11, M22): the probe defaults that production uses are still not pinned by any test (G3 is only half closed). G1, G2, G4, G5 and G6 are closed.

**Date**: 2026-11-28
**Spec**: `.specs/features/rehearsal-room/spec.md`
**Diff range**: feature `8d9a0bc..eccb76b`. This iteration re-checks the fix range `bb2e388..eccb76b` (`262031c`, `368bd78`, `101d017`, `7a6bc64`, `eccb76b`). The ACs the fixes did not touch carry over from iteration 0 (`8d9a0bc..042a2c0`). The full gate re-ran them all at HEAD.
**Verifier**: independent sub-agent (author ≠ verifier); evidence-or-zero

---

## Iteration history

| Iteration | HEAD | Verdict | Open gaps |
| --------- | ---- | ------- | --------- |
| 0 | `042a2c0` (report `bb2e388`) | FAIL | G1 REH-49 playing return not realigned (Major); G2 M18 survived; G3 M11/M16 survived; G4/G5/G6 spec precision |
| 1 | `eccb76b` | FAIL | G3 partly open: M11 and M22 survive on `RoomRehearsals` defaults. D1: stale banner text in the device script |

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T38 | ✅ Done | Unchanged since iteration 0 |
| Fix G1 (`262031c`) | ✅ Done | `PlaybackApplier.realign()` is called on a successful return. A red-first regression test was added |
| Fix G2 (`368bd78`) | ✅ Done | Test for the same song chosen again. M18 is now killed |
| Fix G3 (`101d017`) | ⚠️ Partial | The host constants are pinned (M16 is killed). The `RoomRehearsals` defaults that production constructs are not pinned (M11 and M22 survive) |
| REH-43 copy (`7a6bc64`) | ⚠️ Partial | Code, tests, spec, UI_SPEC and UI_GUIDELINES are updated. `docs/device-test-rehearsal-room.md:39` still says "O áudio dele já carregou" (D1) |
| Spec wording (`eccb76b`) | ✅ Done | REH-18, REH-43 and REH-44 are reworded as the user decided on 2026-11-28. Device-script step 12 now covers REH-64 |

---

## G1 fix review: is the realign correct?

- **Change**: `lib/data/rehearsal_room/playback_applier.dart:55`: `realign()` sets `_lastRevision = -1` on the applier queue. `lib/data/rehearsal_room/rehearsal_member.dart:339` calls it only inside `_endReturn` when `to == MemberConnection.synced`, which means a successful `rejoin`.
- **Ordering**: `_endReturn` runs right after `rejoin` resolves, so the reset is queued before any post-return message is processed. After the return the master resends the manifest. The member answers "pronto". Only then does the host send the state (`lib/data/rehearsal_room/rehearsal_host.dart:495-498`, `_sendStateOnTime` on `ReadyMessage`). The reset therefore always lands before the re-sent state, and the old revision guard (`playback_applier.dart:58`) lets that state through once.
- **Paused room**: the state comes back as `HoldAt`, which gives pause plus a seek to the paused position. The pause-during-drop case is still exact: `test/data/rehearsal_room/rehearsal_member_test.dart:529` `anaEngine.calls == ['pause','seekAllTo:5000']`. A room that was already paused before the drop now gets one extra pause+seek to the same position on return. No sound comes out, so no audible wrong realign. This path is not tested after the fix (see observation O1).
- **Song change while away**: the new manifest has a new `songRevision`. The member unloads and reloads the song, and `songLoaded()` applies the waiting state. `stateRevision` increases across songs (`lib/domain/rehearsal_room/room_playback_authority.dart:59,75`), so the reset does not change that path. Its state can also never be older than a state from the previous song.
- **Master side**: `realign()` has a single caller, `rehearsal_member.dart:339`. The host's own applier never rejoins, so no master-side realign can happen.
- **Failed return** (`rejoinFailed`, `session.rejoin-refused`, 2 min expiry): `realign()` is not called (`rehearsal_member.dart:336`).
- **Discrimination**: removing the call (M19) is killed. Making the member forward only newer revisions (M20) is killed. Both fail the new test at `rehearsal_member_test.dart:534`.

Conclusion: the G1 fix is correct, and no wrong realign is reachable.

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/` unless noted. The rows below are the ACs this iteration re-checked. Every other AC keeps its iteration 0 evidence, unchanged and ✅. The gate re-ran them at HEAD.

| AC | Spec-defined outcome (spec at `eccb76b`) | `file:line` + assertion | Result |
| -- | ---------------------------------------- | ----------------------- | ------ |
| REH-18 | play ≥ 2 s after send, "convertido para o relógio daquela pessoa pelo offset medido nas sondagens" | `data/rehearsal_room/rehearsal_host_test.dart:548` `started.anchorEpochMs == start0 + 2000 + anaAhead` (7 s offset); `domain/rehearsal_room/room_playback_authority_test.dart:45,55` `startLeadMs == 2000`; `e2e/rehearsal_room_flow_test.dart:162` `>= 2000`; M1 killed in iteration 0 | ✅ PASS (G5 closed: the spec now names the offset) |
| REH-42 | probe each connected person every 2 s; latency in ms on the row | `data/rehearsal_room/rehearsal_host_test.dart:464-465` `RehearsalHost.defaultProbeInterval == 2 s`, `defaultProbeTimeout == 1 s`; `rehearsal_host_test.dart:643` cadence with an injected interval; `presentation/widgets/participant_row_test.dart:99` "38 ms" | ❌ GAP (G3 partly open). Production builds the host through `RoomRehearsals` (`lib/presentation/providers/active_room_notifier.dart:328`), and that class declares its own defaults (`active_room_notifier.dart:78-79`). No test pins them: M11 (interval 5 s) and M22 (timeout = 2 s) survive |
| REH-43 | > 150 ms or 3 misses → `warningInline` + "<nome> está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador." | `presentation/providers/master_room_notifier_test.dart:263-266` exact string; `presentation/screens/room_master/master_room_screen_test.dart:394-397` `find.text(...)` `findsOneWidget`; `domain/rehearsal_room/connection_quality_tracker_test.dart:23-44`; M21 (old text) killed | ✅ PASS (device script text is stale, D1) |
| REH-44 | 3 replies in a row "com latência de até 150 ms" clear the warning | `domain/rehearsal_room/connection_quality_tracker_test.dart:65-70` third reply `onReply(150)` → `weak == false` | ✅ PASS (G4 closed: the spec now says "até 150 ms", the boundary is asserted) |
| REH-49 | on return apply room state: pause/stop if paused, **realign if the room plays**, back to "Sincronizado" | playing: `data/rehearsal_room/rehearsal_member_test.dart:534-553` `anaEngine.calls == ['pause','seekAllTo:${5000+300}','playAt:${c0+2000+5000+300}']` after `connection == synced`; paused: `rehearsal_member_test.dart:529` `['pause','seekAllTo:5000']`, `:530` `phase == paused`; `e2e/rehearsal_room_flow_test.dart:242`; M19, M20 killed | ✅ PASS (G1 closed) |
| REH-64 | one `audio_service` handler; `BackgroundAudioHandler` removed (user: verified on a device, step 12) | Structural, re-checked at HEAD: `lib/infrastructure/audio/background_audio_bootstrap.dart:57` is the only `AudioService.init` in `lib`/`test`/`integration_test`; `grep BackgroundAudioHandler` gives 0 hits; the file is absent from `lib/infrastructure/audio/`. Device check: `docs/device-test-rehearsal-room.md` step 12 "aparece um só controle de mídia do Cantaê (REH-64)" | ✅ PASS by the user's decision (G6 closed). The device run is still pending: the script says "ainda não executado" (`docs/device-test-rehearsal-room.md:5`) |
| REH-67 | data for a superseded song dropped | singer: `data/rehearsal_room/rehearsal_member_test.dart:343`; master, same id with a new revision: `rehearsal_host_test.dart:325-347` `again.songRevision != old.songRevision`, then `atAna.of<TransferBeginMessage>() isEmpty` | ✅ PASS (G2 closed, M18 killed) |
| REH-69 | "pronto" for a song that is no longer the room's ignored | `rehearsal_host_test.dart:303-322` (other id) + `:345-346` old revision, same id: no transfer, `anaRow().status == PersonStatus.loading` | ✅ PASS (M18 killed) |

**Status**: ❌ Gap present. 71/72 ACs ✅, 1 ❌ (REH-42). No open spec-precision gaps.

---

## Discrimination Sensor

Scratch: `git worktree add D:/tmp_cantae_flutter/verify-wt2 HEAD` (`eccb76b`). The ignored `lib/infrastructure/database/app_database.g.dart` was copied in, then `flutter pub get` was run. Each mutant is one exact, single-occurrence text replacement, reverted with `git checkout -- <file>` inside the worktree. Runner: scratchpad `mutants.py`.

Wide set = `test/data/rehearsal_room test/presentation/providers test/e2e` (346 tests).

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| Control | — | unmutated | wide set + `screens/room_master` + `screens/room_singer` (390) | ✅ all pass |
| M11 (re-run) | `lib/presentation/providers/active_room_notifier.dart:78` | `RoomRehearsals` default interval `RehearsalHost.defaultProbeInterval` → `Duration(seconds: 5)` | wide set (346 pass) | ❌ Survived |
| M16 (re-run) | `lib/data/rehearsal_room/rehearsal_host.dart:116` | `defaultProbeInterval` 2 s → 5 s | wide set | ✅ Killed (`rehearsal_host_test.dart:460` constants test; `rehearsal_member_test` REH-72 also failed) |
| M18 (re-run) | `lib/data/rehearsal_room/rehearsal_host.dart:517-519` | `_isCurrent` ignores `songRevision` | `test/data/rehearsal_room` | ✅ Killed (`rehearsal_host_test.dart:325`) |
| M19 (new, required) | `lib/data/rehearsal_room/rehearsal_member.dart:339` | `unawaited(_applier.realign())` removed | wide set | ✅ Killed (`rehearsal_member_test.dart:534`) |
| M20 (new) | `lib/data/rehearsal_room/rehearsal_member.dart:264-268` | `_applier.apply` moved inside the `stateRevision > current` check (a repeated revision is never forwarded) | wide set | ✅ Killed (`rehearsal_member_test.dart:534`) |
| M21 (new) | `lib/presentation/providers/master_room_notifier.dart:121` | banner text back to "O áudio dele já carregou" | `master_room_notifier_test.dart` + `screens/room_master` | ✅ Killed (`master_room_notifier_test.dart:263`, `master_room_screen_test.dart:394`) |
| M22 (new) | `lib/presentation/providers/active_room_notifier.dart:79` | `RoomRehearsals` default timeout `defaultProbeTimeout` → `defaultProbeInterval` (1 s → 2 s) | wide set (346 pass) | ❌ Survived |

**Sensor depth**: lightweight on the fix surface (3 re-runs + 4 new). The 15 iteration-0 kills on unchanged code still stand.
**Result**: 5/7 killed. M11 and M22 survived. FAIL ❌
**Isolation**: before the sensor, the real tree's `git status --porcelain` was empty. After `git worktree remove --force` and `git worktree prune` it was still empty, so the two match. `D:/tmp_cantae_flutter/verify-wt2` is gone.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical | ✅ The G1 fix is 1 call plus a 1-line method. G3 adds 2 constants. The banner fix touches code, tests and 3 docs |
| No scope creep | ✅ |
| Matches patterns | ✅ The realign goes through the applier's existing `_queue` |
| Domain purity | ✅ `scripts/check_layers.py` OK |
| Spec-anchored outcome check | ✅ REH-18/44 now assert the spec text. REH-49 asserts exact engine calls |
| Per-layer coverage | ⚠️ The REH-42 production cadence is unpinned at the layer production constructs (G3) |
| Every test maps to a requirement | ✅ The 3 new tests are tagged REH-49, REH-67/69 and REH-42 |
| Regression test per bug (memory rule) | ✅ G1 fix `262031c` carries its test in the same commit |
| Documented guidelines: `CLAUDE.md`, `AGENTS.md` §3/§7 | ⚠️ The UI strings are still Dart literals, as noted in iteration 0. That debt is project-wide and older than this feature |

---

## Edge Cases

- [x] REH-65..72 handled and tested. REH-67 and REH-69 now cover the master-side revision guard
- [ ] O1 (observation, not a gap): a room that was already paused or stopped before the drop re-applies `HoldAt` on return. That gives one pause plus a seek to the same position, with no sound. No test pins it

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (PATH `/d/flutter/bin`, TEMP/TMP `D:\tmp_cantae_flutter`), in the real tree at `eccb76b`
- **Result**: exit 0. Analyzer: "No issues found!". Format: 338 files, 0 changed. Tests: "+1529: All tests passed!" (0 failed, 0 skipped). check_layers: OK
- **Test count before feature**: 1177. **Iteration 0**: 1526. **Now**: 1529 (+3: the REH-49 playing return, the same song chosen again, the probe defaults)
- **Known intermittent tests** (`rehearsal_member_test` "the attempts stop after 2 min", "10 s of silence with the socket still open"): both passed in this run, so no rerun was needed

---

## Fix Plans

### G3 (Minor, open): REH-42 production probe defaults unpinned
- **Root cause**: `RoomRehearsals` re-declares the defaults (`lib/presentation/providers/active_room_notifier.dart:78-79`). The production provider (`active_room_notifier.dart:328`) relies on them. The new test pins only `RehearsalHost`'s constants (`test/data/rehearsal_room/rehearsal_host_test.dart:464-465`). Any edit to the `RoomRehearsals` defaults goes unnoticed.
- **Fix task**: keep one default. Make `RoomRehearsals.probeInterval`/`probeTimeout` nullable and pass them to `RehearsalHost` only when they are given, so the host's tested constants apply. Otherwise, add a test that builds `RoomRehearsals` with no probe arguments and asserts the resolved interval (2 s) and timeout (1 s).
- **Verify**: re-run M11 and M22 in a scratch worktree.
- **Done when**: M11 and M22 are killed and the build gate is green.

### D1 (Cosmetic, docs): stale banner text in the device script
- `docs/device-test-rehearsal-room.md:39` (step 11) still says "O áudio dele já carregou". REH-43 and UI_SPEC §6.9 now say "O áudio já carregou".
- **Fix task**: update the quoted text in step 11. Ship it in the same commit as G3 or in a `docs:` commit.

---

## Requirement Traceability Update

The verdict is FAIL, so `spec.md` traceability stays at `Implementing`. Expected statuses once G3 is fixed and re-verified:

| Requirement | Current | After G3 is re-verified |
| ----------- | ------- | ----------------------- |
| REH-01..41, 43..72 | Implementing | ✅ Verified (REH-64: device step 12 still pending) |
| REH-42 | Implementing | ❌ Needs fix (G3) |

---

## Summary

**Overall**: ❌ Not Ready (verdict FAIL, iteration 1 of 3)

**Spec-anchored check**: 71/72 ACs match the spec outcome. 1 ❌ (REH-42). 0 spec-precision gaps.
**Sensor**: 5/7 mutations killed this iteration (M11 and M22 survived). The iteration-0 kills on unchanged code still stand.
**Gate**: 1529 passed, 0 failed

**What works**: the G1 realign is correct and discriminated, and no wrong realign is reachable for a paused room, a song change, the master or a failed return. The master-side revision guard is discriminated (M18). The host probe constants are pinned (M16). The REH-18, REH-43 and REH-44 wording now matches the tests. REH-64 is accepted on structural evidence plus device step 12.

**Next steps**: fix G3, ideally with one default source, and D1. Then re-verify (iteration 2 of 3).
