# rehearsal-room — feature validation

## Validation: rehearsal-room - PASS

**Verdict**: PASS (re-verification iteration 3 of 3). G7 is closed. All four `Completer` completions in `ChunkedFileReceiver` are now guarded, and the red-first regression test kills a mutant that removes the new guard. Both full gate runs at `21fa526` are green (1530 tests), including the two tests that were intermittent before.

**Date**: 2026-11-29
**Spec**: `.specs/features/rehearsal-room/spec.md`
**Diff range**: feature `8d9a0bc..21fa526` (66 commits, 136 files). This iteration re-checks the fix commit `76161a0..21fa526` (`21fa526`: `lib/data/transfer/chunked_file_receiver.dart` +3/−1, `test/data/transfer/chunked_file_receiver_test.dart` +87). The ACs it did not touch carry over from iterations 0–2 with their cited evidence. The full gate re-ran them all at HEAD, twice.
**Verifier**: independent sub-agent (author ≠ verifier); evidence-or-zero

---

## Iteration history

| Iteration | HEAD | Verdict | Open gaps |
| --------- | ---- | ------- | --------- |
| 0 | `042a2c0` (report `bb2e388`) | FAIL | G1 REH-49 playing return not realigned (Major); G2 M18 survived; G3 M11/M16 survived; G4/G5/G6 spec precision |
| 1 | `eccb76b` (report `af3f50b`) | FAIL | G3 partly open: M11 and M22 survive on the `RoomRehearsals` defaults. D1: stale banner text in the device script |
| 2 | `5e1005b` (report `76161a0`) | FAIL | G3 and D1 closed (M11'/M22' accepted residual risk). New: G7, double completion at `chunked_file_receiver.dart:204` failed the gate once |
| 3 | `21fa526` | PASS | none. G7 closed |

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T38 | ✅ Done | Unchanged since iteration 0 |
| Fixes G1, G2, REH-43 copy, spec wording, G3, D1 | ✅ Done | Checked in iterations 1 and 2. Unchanged |
| Fix G7 (`21fa526`) | ✅ Done | Guard at `lib/data/transfer/chunked_file_receiver.dart:205`, regression test at `test/data/transfer/chunked_file_receiver_test.dart:735` in the same commit |

---

## G7 review: is the receiver's completion single now?

- **The fix**: `lib/data/transfer/chunked_file_receiver.dart:205` is now `if (receivedChunks.length == totalChunks && !completer.isCompleted)`. The check runs after the last `await` of the handler (`sendSerialized` at `:199`), so it sees any completion made while the handler waited.
- **Every completion in the file is guarded**:
  - `:165` `allChunksReceived` for an empty track, guarded by `!completer.isCompleted` at `:164`. No `await` sits between the check and the call.
  - `:185` `storageFailure`, guarded at `:184`, after the `_writeChunk` await.
  - `:206` `allChunksReceived`, guarded at `:205`, after the ack await (the G7 fix).
  - `:223` `cancelled` in `progress.onCancel`, guarded at `:222`. This is synchronous.
  - The entry check at `:138-140` drops messages for an attempt that is already complete.
- **Same pattern elsewhere**:
  - `lib/data/transfer/chunked_file_sender.dart`: no `Completer` at all. Nothing to guard.
  - `lib/data/rehearsal_room/rehearsal_host.dart`: no `Completer`.
  - `lib/data/rehearsal_room/rehearsal_member.dart`: `_Reception.done` is completed at `:98` (guarded) and at `:473` (guarded). `_wake` is completed at `:208` (guarded at `:207`), `:323` (guarded) and `:358` (guarded).
  - Also checked: `lib/data/session/room_session_controller.dart:355-357` `_finishJoin` is guarded.
  - No unguarded completion after an `await` remains in the feature's data layer. **No new gap.**
- **Regression test** (`chunked_file_receiver_test.dart:735`, "the last two chunks finishing together complete the track once"): a paired writer holds both chunk writes until both have started. Then both handlers reach the completion check after their acks. The test asserts `expect(phases.last, TransferPhase.available)` at `:815`. Without the guard, the second `complete` throws in the test zone and the test fails. Mutant M23 proves this: it is killed by exactly this test.
- **Regressions from `21fa526`**: the production change is the single condition at `:205` plus a comment. Analyzer is clean, format reports 0 changed, `check_layers` is OK, and both full test runs pass (1530 = 1529 + the new test).
- **Residual notes (not gaps)**:
  - The cancel-during-ack interleaving (G7 path 2) has no dedicated test. The same guard at `:205` covers it, and that guard is proven by M23. The fix plan's optional "return early when cancelled after `sendSerialized`" was not added. Nothing is written after that point, so the behavior is the same.
  - O2 (observation, not proven by a test, pre-existing Phase 4 shape): if one chunk write fails (`storageFailure`) while another runs concurrently and succeeds, the surviving handler can reach `progress.add` at `:192-195` after the loop closed `progress`. This needs a partial disk failure. It is outside the completion pattern this iteration checks. It is recorded for a future hardening task, not as a gap.

Conclusion: G7 is closed. REH-66 and REH-72 are ✅.

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/` unless noted. This iteration re-checked the rows below. Every other AC keeps its iteration 0–2 evidence, unchanged and ✅. Examples: REH-18 `data/rehearsal_room/rehearsal_host_test.dart:548`; REH-43 `presentation/providers/master_room_notifier_test.dart:263-266`; REH-44 `domain/rehearsal_room/connection_quality_tracker_test.dart:65-70`; REH-49 `data/rehearsal_room/rehearsal_member_test.dart:534-553`; REH-50 `data/rehearsal_room/rehearsal_member_test.dart:582`; REH-64 `lib/infrastructure/audio/background_audio_bootstrap.dart:57`; REH-67 `data/rehearsal_room/rehearsal_host_test.dart:325-347`; REH-69 `rehearsal_host_test.dart:303-322`. The full gate re-ran all of them at HEAD, twice.

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-42 | probe each connected person every 2 s; miss after 1 s | `data/rehearsal_room/rehearsal_host_test.dart:464` `expect(RehearsalHost.defaultProbeInterval, const Duration(seconds: 2))`, `:465` timeout 1 s; app path `lib/presentation/providers/active_room_notifier.dart:98-99` ← `:329-338`; M16 killed again | ✅ PASS (unchanged since iteration 2) |
| REH-66 (receiver path) | a cancelled reception writes nothing more and leaves no partial file | `data/transfer/chunked_file_receiver_test.dart:652` "a chunk write still running at cancel leaves no partial file behind" (`expect(partial.existsSync(), isFalse)`); M24 killed; completion single (`lib/data/transfer/chunked_file_receiver.dart:205`) | ✅ PASS (G7 closed) |
| REH-72 | 10 s of silence with the socket open: the singer closes it and returns | `data/rehearsal_room/rehearsal_member_test.dart:639` passes in both gate runs; the race it hit is fixed and pinned by `data/transfer/chunked_file_receiver_test.dart:735`/`:815` `expect(phases.last, TransferPhase.available)` | ✅ PASS (G7 closed) |

**Status**: ✅ 72/72 ACs have evidence that matches the spec outcome. No open spec-precision gaps.

---

## Discrimination Sensor

Scratch: `git worktree add D:/tmp_cantae_flutter/verify-wt4 HEAD` (`21fa526`). The ignored `lib/infrastructure/database/app_database.g.dart` was copied in, then `flutter pub get` was run. Each mutant is one exact, single-occurrence text replacement, reverted with `git checkout -- <file>` inside the worktree. Runner: scratchpad `mutants4.py`, adapted from `mutants.py` (iteration 1) and `mutants3.py` (iteration 2).

Wide set = `test/data/rehearsal_room test/presentation/providers test/e2e`. Receiver set = `test/data/transfer test/data/rehearsal_room test/e2e`.

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| Control | — | unmutated | wide set + `test/data/transfer` + `screens/room_master` + `screens/room_singer` (406) | ✅ all pass |
| M23 | `lib/data/transfer/chunked_file_receiver.dart:205` | guard `&& !completer.isCompleted` removed | `chunked_file_receiver_test.dart` | ✅ Killed (`chunked_file_receiver_test.dart:735` "the last two chunks finishing together complete the track once") |
| M16 | `lib/data/rehearsal_room/rehearsal_host.dart:116` | `defaultProbeInterval` 2 s → 5 s | wide set | ✅ Killed (`rehearsal_host_test.dart` "the app probes every person every 2 s and counts a miss after 1 s (REH-42)") |
| M18 | `lib/data/rehearsal_room/rehearsal_host.dart:518-519` | revision check `&& manifest.songRevision == songRevision` dropped | `test/data/rehearsal_room` | ✅ Killed (`rehearsal_host_test.dart` "the same song chosen again: a request or a ready for the old revision is ignored (REH-67, REH-69)") |
| M19 | `lib/data/rehearsal_room/rehearsal_member.dart:339` | `unawaited(_applier.realign())` removed | wide set | ✅ Killed (`rehearsal_member_test.dart` "back in while the room plays, the singer realigns… (REH-49)") |
| M24 (new) | `lib/data/transfer/chunked_file_receiver.dart:188` | `if (cancelled)` → `if (false)`: a write running at cancel no longer cleans up | receiver set | ✅ Killed (`chunked_file_receiver_test.dart:652` "a chunk write still running at cancel leaves no partial file behind"; also `rehearsal_member_test.dart:639` REH-72) |
| M25 (new) | `lib/data/transfer/chunked_file_receiver.dart:205` | off-by-one: complete when `receivedChunks.length + 1 >= totalChunks` | receiver set | ✅ Killed (20 tests, among them `rehearsal_member_test.dart` "a wrong hash fails the load…" and REH-72 `:639`) |

**Sensor depth**: lightweight on the fix surface (M23), 3 re-runs (M16, M18, M19), 2 new receiver mutants (M24, M25). The iteration 0–2 kills on unchanged code still stand. M11'/M22' remain accepted residual risk as judged in iteration 2 (the code is unchanged).
**Sensor outcome**: 6/6 killed.
**Isolation**: before the sensor, the real tree's `git status --porcelain` was empty. After `git worktree remove --force` and `git worktree prune` it was byte-identical (empty, `cmp` OK). `git worktree list` shows only the real tree, and `D:/tmp_cantae_flutter/verify-wt4` is gone.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical | ✅ `21fa526` changes one condition plus a comment in production |
| No scope creep | ✅ |
| Matches patterns | ✅ Same `!completer.isCompleted` guard as `:164`, `:184`, `:222` |
| Domain purity | ✅ `scripts/check_layers.py` OK |
| Spec-anchored outcome check | ✅ |
| Per-layer coverage | ✅ |
| Every test maps to a requirement | ✅ The new test maps to G7 on the REH-66/REH-72 path (XFER group) |
| Regression test per bug (memory rule) | ✅ Red-first test in the same commit as the fix. M23 proves it discriminates |
| Documented guidelines: `CLAUDE.md`, `AGENTS.md` §3/§7 | ⚠️ The UI strings are still Dart literals, as noted in iteration 0. That debt is project-wide, older than this feature, and does not block it |

---

## Edge Cases

- [x] REH-65..72 handled and tested
- [x] G7: concurrent last-chunk handlers, or a cancel during the last ack, complete the attempt once (`chunked_file_receiver.dart:205`, test `:735`)
- [ ] O1 (observation, unchanged from iteration 1): a room that was already paused re-applies `HoldAt` on return. That gives one pause plus a seek to the same position, with no sound. No test pins it
- [ ] O2 (observation, new, not proven): a `progress.add` after `progress` closed, if a concurrent chunk write succeeds after another failed with `storageFailure` (`chunked_file_receiver.dart:192-195`)

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (PATH `/d/flutter/bin`, TEMP/TMP `D:\tmp_cantae_flutter`), in the real tree at `21fa526`, on an idle machine, after the sensor finished
- **Run 1 (full gate)**: exit 0. Analyzer: "No issues found!". Format: 338 files, 0 changed. Tests: "+1530: All tests passed!". `check_layers: OK`
- **Run 2 (`flutter test` again)**: exit 0. "+1530: All tests passed!". The earlier intermittent tests, `rehearsal_member_test.dart:639` (REH-72, "10 s of silence with the socket still open") and `:582` (REH-50, "the attempts stop after 2 min"), passed in both runs
- **Test count before feature**: 1177. **Iteration 2**: 1529. **Now**: 1530 (+1, the G7 regression test). No tests removed, no skips
- **Failures**: none

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| REH-01..72 | Implementing | ✅ Verified |

REH-64 (lock screen) is verified by its automated evidence (`lib/infrastructure/audio/background_audio_bootstrap.dart:57` plus the tests cited in iteration 0). Step 12 of the device script (`docs/device-test-rehearsal-room.md`) is still a manual check on a real phone.

---

## Summary

**Overall**: ✅ Ready

**Spec-anchored check**: 72/72 ACs match the spec outcome. 0 spec-precision gaps.
**Sensor**: 6/6 mutations killed (M23, M16, M18, M19, M24, M25).
**Gate**: run 1 passed (1530, full gate exit 0); run 2 passed (1530).

**What works**: G7 is closed with a minimal guard and a regression test that discriminates. No completion after an `await` is left unguarded in the receiver, sender, host or member. `21fa526` introduced no regression.

**Issues found**: none blocking. O1 and O2 are observations for future hardening.

**Next steps**: run the device script (`docs/device-test-rehearsal-room.md`, including step 12 for REH-64) on real phones before release.
