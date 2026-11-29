# rehearsal-room — feature validation

## Validation: rehearsal-room - FAIL

**Result**: FAIL (re-verification iteration 2 of 3). G3 and D1 are closed. The first build-gate run failed on a real production race in `ChunkedFileReceiver`: the "all chunks received" completion at `lib/data/transfer/chunked_file_receiver.dart:204` is not guarded, and it threw `Bad state: Future already completed` during the REH-72 test (G7). An idle rerun passed, so the race is intermittent, not fixed.

**Date**: 2026-11-29
**Spec**: `.specs/features/rehearsal-room/spec.md`
**Diff range**: feature `8d9a0bc..5e1005b`. This iteration re-checks the fix commit `af3f50b..5e1005b` (`5e1005b`: `lib/presentation/providers/active_room_notifier.dart`, `docs/device-test-rehearsal-room.md`). The ACs it did not touch carry over from iterations 0 and 1 with their cited evidence. The full gate re-ran them all at HEAD.
**Verifier**: independent sub-agent (author ≠ verifier); evidence-or-zero

---

## Iteration history

| Iteration | HEAD | Verdict | Open gaps |
| --------- | ---- | ------- | --------- |
| 0 | `042a2c0` (report `bb2e388`) | FAIL | G1 REH-49 playing return not realigned (Major); G2 M18 survived; G3 M11/M16 survived; G4/G5/G6 spec precision |
| 1 | `eccb76b` (report `af3f50b`) | FAIL | G3 partly open: M11 and M22 survive on the `RoomRehearsals` defaults. D1: stale banner text in the device script |
| 2 | `5e1005b` | FAIL | G3 and D1 closed (M11'/M22' survive, residual risk accepted, see below). New: G7, a double completion in `chunked_file_receiver.dart:204` failed the gate once |

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T38 | ✅ Done | Unchanged since iteration 0 |
| Fix G1 (`262031c`), G2 (`368bd78`), REH-43 copy (`7a6bc64`), spec wording (`eccb76b`) | ✅ Done | Checked in iteration 1. Unchanged |
| Fix G3 (`5e1005b`) | ✅ Done | `RoomRehearsals` takes `Duration?` (`active_room_notifier.dart:78-79,88-89`) and falls back to `RehearsalHost.defaultProbeInterval` / `defaultProbeTimeout` (`:98-99`). No literal duration is left in `RoomRehearsals` |
| Fix D1 (`5e1005b`) | ✅ Done | `docs/device-test-rehearsal-room.md:39` now says "O áudio já carregou". `grep "dele já carregou"` gives 0 hits in `*.dart`, `*.md` and `*.arb` outside this report |

---

## G3 review: does the app reach 2 s / 1 s?

- **Provider path**: `roomRehearsalsProvider` (`lib/presentation/providers/active_room_notifier.dart:329-338`) builds `RoomRehearsals` with no probe arguments. The fields are therefore null (`:81-82`), and `host(...)` passes `RehearsalHost.defaultProbeInterval` and `defaultProbeTimeout` (`:98-99`). Those constants are `Duration(seconds: 2)` and `Duration(seconds: 1)` (`lib/data/rehearsal_room/rehearsal_host.dart:116,119`), and they are pinned by `test/data/rehearsal_room/rehearsal_host_test.dart:464-465`. The app therefore probes every 2 s with a 1 s timeout.
- **Other constructors**: every test that passes probe values passes non-null ones (`test/fixtures/room_phones.dart:86-91`, `test/presentation/providers/master_room_notifier_test.dart:85-86`, `test/e2e/rehearsal_room_flow_test.dart:79-80`). `test/presentation/providers/active_room_rehearsal_test.dart:53` and `test/presentation/routing/app_router_test.dart:74` pass none, so they use the same fallback as the app. The analyzer is clean, so the type change broke no caller.
- **Regression check on `5e1005b`**: the commit touches only the two files above (+9/−7). Analyzer, format, the 1529 tests (idle run) and `check_layers` are green.
- **Residual risk (M11'/M22' survive), judged and accepted.** The value now has one source: the two host constants, which a test pins (M16 is killed). `RoomRehearsals` holds no duration of its own. The only change that alters the app's value and still passes is replacing the `RehearsalHost.default…` reference in the fallback expression at `:98-99` with a literal, next to a comment (`:87`) that says null keeps the host's values. Any wrapper that forwards an optional value to a constructor needs one such expression, so this is the floor for this design. Note that the pre-fix code had the same shape: its default parameter also referred to the host constants. `5e1005b` makes "null means the host's value" explicit, but it does not change what the tests can detect. M11'/M22' are therefore recorded as accepted residual risk, not as a gap. Optional hardening, not required: a test that reads `roomRehearsalsProvider` with fake dependencies and checks the probe cadence under `fakeAsync`.

Conclusion: G3 is closed. REH-42 is ✅.

---

## G7 (new): double completion in `ChunkedFileReceiver`

- **Observed**: first gate run at `5e1005b` (run alongside the sensor, so the machine was loaded): `+1528 -1`. The test `test/data/rehearsal_room/rehearsal_member_test.dart:639` "10 s of silence with the socket still open: the singer closes it and returns (REH-72)" failed with `Bad state: Future already completed` at `_AsyncCompleter.complete` ← `package:cantae/data/transfer/chunked_file_receiver.dart 204:21` ← `rehearsal_member.dart 464:10 _openReception` ← `:442 _receive` ← `:428 _receiveMissing` ← `:395 _startPreparing` ← `:378 _onManifest`. The idle rerun passed (`+1529`). Iteration 1 had already flagged this test as "known intermittent" without a diagnosis.
- **Root cause**: in the chunk handler, `completer.complete(_AttemptOutcome.allChunksReceived)` (`chunked_file_receiver.dart:203-204`) runs after two `await`s (`_writeChunk` at `:176`, `sendSerialized` at `:199`) and does not check `completer.isCompleted`. The `isCompleted` check at `:138-140` runs before those awaits. The other completions do check (`:164`, `:184`, `:220`). Two interleavings reach `:204` with the attempt already completed:
  1. `listen` with an `async` callback does not serialize handlers. The handlers for the last two chunks can both add their index, then both see `receivedChunks.length == totalChunks` after their ack and both call `complete`.
  2. The REH-66 cancel (`progress.onCancel`, `:217-223`, added in this feature by `93832c5`) completes the attempt with `cancelled` while a handler waits in `sendSerialized`. The `if (cancelled)` check at `:188` has already passed, so the handler goes on to `:204`.
  The stack trace does not show which one fired. Both need the same guard.
- **Impact**: an uncaught async error inside a stream listener. The transfer outcome is already decided by the first completion, so audio is not affected. But the error escapes to the zone: it fails the test run, and in the app it reaches the global error handler. It also makes the project's build gate flaky.
- **Scope**: the line dates from Phase 4 (`20bedaba`), but this feature's diff changes the file (`93832c5`, `f2d019a`), adds a competing completion (`:220-221`), and its REH-72 test reaches the race.
- **Severity**: Major (gate reliability, plus an uncaught error in production).

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/` unless noted. This iteration re-checked the rows below. Every other AC keeps its iteration 0/1 evidence, unchanged and ✅ (REH-18 `data/rehearsal_room/rehearsal_host_test.dart:548`; REH-43 `presentation/providers/master_room_notifier_test.dart:263-266`; REH-44 `domain/rehearsal_room/connection_quality_tracker_test.dart:65-70`; REH-49 `data/rehearsal_room/rehearsal_member_test.dart:534-553`; REH-64 `lib/infrastructure/audio/background_audio_bootstrap.dart:57`; REH-67 `data/rehearsal_room/rehearsal_host_test.dart:325-347`; REH-69 `rehearsal_host_test.dart:303-322`). The full gate re-ran them at HEAD.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-42 | probe each connected person every 2 s (spec line 151); latency in ms on the row | `data/rehearsal_room/rehearsal_host_test.dart:464` `expect(RehearsalHost.defaultProbeInterval, const Duration(seconds: 2))`, `:465` `defaultProbeTimeout == Duration(seconds: 1)`; the app's path uses them: `lib/presentation/providers/active_room_notifier.dart:98-99` (fallback) ← `:329-338` (provider, no probe arguments); cadence with an injected interval `rehearsal_host_test.dart:643`; `presentation/widgets/participant_row_test.dart:99` "38 ms"; M16 killed | ✅ PASS (G3 closed; M11'/M22' residual risk accepted, see G3 review) |
| REH-43 (device script) | banner text "<nome> está com conexão fraca. O áudio já carregou e continua tocando. …" | `docs/device-test-rehearsal-room.md:39` quotes the spec text verbatim | ✅ (D1 closed) |
| REH-66 / REH-72 (receiver path) | a superseded or cancelled reception writes nothing more; a 10 s silence closes and returns | `data/rehearsal_room/rehearsal_member_test.dart:639` passes when idle; under load the receiver throws at `lib/data/transfer/chunked_file_receiver.dart:204` | ⚠️ the behavior holds, but the path raises an uncaught error intermittently (G7) |

**Status**: 72/72 ACs have evidence that matches the spec outcome. No open spec-precision gaps. The verdict is FAIL because of the gate (G7), not because of an AC.

---

## Discrimination Sensor

Scratch: `git worktree add D:/tmp_cantae_flutter/verify-wt3 HEAD` (`5e1005b`). The ignored `lib/infrastructure/database/app_database.g.dart` was copied in, then `flutter pub get` was run. Each mutant is one exact, single-occurrence text replacement, reverted with `git checkout -- <file>` inside the worktree. Runner: scratchpad `mutants3.py`, adapted from iteration 1's `mutants.py`.

Wide set = `test/data/rehearsal_room test/presentation/providers test/e2e` (346 tests).

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| Control | — | unmutated | wide set + `screens/room_master` + `screens/room_singer` (390) | ✅ all pass |
| M11' | `lib/presentation/providers/active_room_notifier.dart:98` | fallback `?? RehearsalHost.defaultProbeInterval` → `?? const Duration(seconds: 5)` | wide set (346 pass) | ⚠️ Survived (accepted residual risk) |
| M22' | `lib/presentation/providers/active_room_notifier.dart:99` | fallback `?? RehearsalHost.defaultProbeTimeout` → `?? const Duration(seconds: 2)` | wide set (346 pass) | ⚠️ Survived (accepted residual risk) |
| M16 | `lib/data/rehearsal_room/rehearsal_host.dart:116` | `defaultProbeInterval` 2 s → 5 s | wide set | ✅ Killed (`rehearsal_host_test.dart:460` "the app probes every person every 2 s…") |
| M19 | `lib/data/rehearsal_room/rehearsal_member.dart:339` | `unawaited(_applier.realign())` removed | wide set | ✅ Killed (`rehearsal_member_test.dart:534` "back in while the room plays… (REH-49)") |

**Sensor depth**: lightweight on the fix surface (2 new, 2 re-runs). The iteration 0 and 1 kills on unchanged code still stand (M18, M20, M21 and the 15 iteration-0 kills).
**Sensor outcome**: 2/4 killed. The 2 survivors are the fallback mutants that the task brief anticipated. They are judged as accepted residual risk (see G3 review), not as a test gap.
**Isolation**: before the sensor, the real tree's `git status --porcelain` was empty. After `git worktree remove --force` and `git worktree prune` it was byte-identical (empty, `cmp` OK). `git worktree list` shows only the real tree, and `D:/tmp_cantae_flutter/verify-wt3` is gone.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical | ✅ `5e1005b` is +9/−7 in two files |
| No scope creep | ✅ |
| Matches patterns | ✅ The nullable override with a fallback matches `nowMs ?? _systemNowMs` in `rehearsal_host.dart:132` |
| Domain purity | ✅ `scripts/check_layers.py` OK |
| Spec-anchored outcome check | ✅ |
| Per-layer coverage | ✅ REH-42 has one tested source of the value |
| Every test maps to a requirement | ✅ No tests changed in this iteration |
| Regression test per bug (memory rule) | ⚠️ G7 is a bug, so its fix needs a red-first regression test (see the fix plan) |
| Documented guidelines: `CLAUDE.md`, `AGENTS.md` §3/§7 | ⚠️ The UI strings are still Dart literals, as noted in iteration 0. That debt is project-wide and older than this feature |

---

## Edge Cases

- [x] REH-65..72 handled and tested
- [ ] G7: a reception that completes or is cancelled while a chunk handler waits on its ack throws `Bad state` (`chunked_file_receiver.dart:204`)
- [ ] O1 (observation, unchanged from iteration 1): a room that was already paused re-applies `HoldAt` on return. That gives one pause plus a seek to the same position, with no sound. No test pins it

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (PATH `/d/flutter/bin`, TEMP/TMP `D:\tmp_cantae_flutter`), in the real tree at `5e1005b`
- **Run 1** (alongside the sensor, machine loaded): exit 1. Analyzer: "No issues found!". Format: 338 files, 0 changed. Tests: `+1528 -1`, the REH-72 test at `rehearsal_member_test.dart:639` failed with `Bad state: Future already completed` (G7). check_layers did not run
- **Run 2** (idle): exit 0. Analyzer clean, format 0 changed, "+1529: All tests passed!", `check_layers: OK`
- **Test count before feature**: 1177. **Iteration 1**: 1529. **Now**: 1529 (no tests added or removed)
- **Reading**: a green run does not offset a failure that has a production stack trace. The gate is counted as failed until G7 is fixed

---

## Fix Plans

### G7 (Major, open): guard the last-chunk completion in `ChunkedFileReceiver`
- **Root cause**: `lib/data/transfer/chunked_file_receiver.dart:203-204` completes the attempt after `await _writeChunk` (`:176`) and `await sendSerialized` (`:199`) without checking `completer.isCompleted`. Concurrent handlers for the last chunks, or the REH-66 cancel (`:217-223`), can complete it first.
- **Fix task**: first write a red regression test in `test/data/transfer/chunked_file_receiver_test.dart`. Deliver the last two chunks while the first ack's send is held (a controller whose send waits on a completer), then release it. Do the same with `progress` cancelled while the last ack is held. Assert that no uncaught error is raised (the test zone fails on one) and that the outcome is `available` or cancelled, respectively. Then change `:203` to `if (receivedChunks.length == totalChunks && !completer.isCompleted)`. Also return early when `cancelled` after the `sendSerialized` await. One `fix(transfer):` commit that holds both the test and the fix.
- **Verify**: the new test is red before the fix and green after. Run `flutter test test/data/rehearsal_room/rehearsal_member_test.dart` repeatedly (for example 10 times) under load, then the full gate.
- **Done when**: the regression test kills a mutant that removes the guard, and the build gate exits 0.

---

## Requirement Traceability Update

The verdict is FAIL, so `spec.md` traceability stays at `Implementing`. Expected statuses once G7 is fixed and re-verified:

| Requirement | Current | After G7 is re-verified |
| ----------- | ------- | ----------------------- |
| REH-01..72 except REH-66/72 | Implementing | ✅ Verified (REH-64: device step 12 still pending) |
| REH-66, REH-72 | Implementing | ❌ Needs fix (G7, receiver race on their path) |

---

## Summary

**Overall**: ❌ Not Ready (verdict FAIL, iteration 2 of 3; the next re-verification is the last before escalating to the user)

**Spec-anchored check**: 72/72 ACs match the spec outcome. 0 spec-precision gaps.
**Sensor**: 2/4 killed (M16, M19). M11'/M22' survive as accepted residual risk.
**Gate**: run 1 failed (1528 passed, 1 failed, G7); run 2 passed (1529).

**What works**: G3 is closed. The app's provider reaches the tested 2 s / 1 s through one source of the value. D1 is closed. `5e1005b` introduced no regression.

**Issues found**: G7, an unguarded completion at `chunked_file_receiver.dart:204`. Add the `isCompleted` guard plus a regression test that reproduces it.

**Next steps**: fix G7, then re-verify (iteration 3 of 3).
