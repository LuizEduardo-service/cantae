# Controles da sala de ensaio (rehearsal-room-controls) Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

**Ponytail review (same as rehearsal-room, user request 2026-11-28):** at the end of each phase, review the phase's diff with the `ponytail-review` method (correct → safe → load → tested → fast → lean; every finding needs a concrete case). The method is read from `~/.claude/plugins/cache/ponytail/ponytail/5.3.3/skills/ponytail-review/SKILL.md`. "Must fix" and "Should fix" findings are applied before the next phase: a bug gets a red-first regression test in the same commit as its fix (`fix(rehearsal-room-controls): ...`); a cleanup gets `refactor(rehearsal-room-controls): ...`. The report goes into `.specs/features/rehearsal-room-controls/reviews.md`, one section per phase.

**Superseded tests:** a test that encodes behavior this feature changes (e.g. the v2 protocol constant, a notifier that built its own `RoomListening`) is changed only after asking the user (memory rule). Approved 2026-11-30: `test/domain/session/room_entry_rules_test.dart:56` moves from `roomProtocolVersion` 2 to 3 in T9. Any other superseded test still needs asking.

---

**Design**: `.specs/features/rehearsal-room-controls/design.md`
**Status**: Approved (2026-11-30)

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute. Guidelines found:
> - `AGENTS.md` §5/§7: a widget test per component (states, dark theme, semantics); every screen state; 130 % font; ≥ 44 dp.
> - `CLAUDE.md`: failure-first for isolated systems (failure modes listed in the test file header before the code); E2E for features with a reviewable artifact.
> - AD-005, AD-010; memory: every bug gets a failing regression test in the same commit as its fix.
>
> Sampled: `test/domain/rehearsal_room/*_test.dart`, `test/data/session/room_rejoin_singer_test.dart`, `test/data/rehearsal_room/rehearsal_host_test.dart`, `test/data/rehearsal_room/playback_applier_test.dart`, `test/presentation/providers/master_room_notifier_test.dart`, `test/presentation/screens/room_master/master_room_screen_test.dart`, `test/e2e/rehearsal_room_flow_test.dart`, fixtures `room_loopback.dart`, `room_phones.dart`, `recording_audio_engine.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`rehearsal_room/`, `session/`) | unit (failure modes first) | All branches; 1:1 to the CTL ACs the class owns; every boundary (loop start/end/duration, 500 ms breath, 25/30 min, tempo bounds, wrong key, tampered bytes) | `test/domain/rehearsal_room/*_test.dart`, `test/domain/session/*_test.dart` | `flutter test test/domain` |
| Data (wire codecs, discovery TXT) | unit | Round-trip of every new/extended message, truncated bytes, unknown tag, v2 bytes → no exception | `test/data/session/*_message_test.dart`, `test/infrastructure/network/*_test.dart` | `flutter test test/data/session test/infrastructure` |
| Data (controller, host, member, applier, store, click) | integration (loopback TCP + `InMemoryRoomDiscovery` + `RecordingAudioEngine` + injected clock; DB in memory) | Every CTL AC the class owns on the wire, incl. forged / wrong-role / old-revision / wrong-key / timeout paths | `test/data/session/*_test.dart`, `test/data/rehearsal_room/*_test.dart` | `flutter test test/data` |
| Presentation (notifiers, listening, bridge) | unit (fake streams or loopback controllers) | Every state, transition, action and toast of the new controls | `test/presentation/providers/*_test.dart` | `flutter test test/presentation/providers` |
| Presentation (widgets) | widget | Every variant, dark theme, semantics, ≥ 44 dp, 130 % font | `test/presentation/widgets/*_test.dart` | `flutter test test/presentation/widgets` |
| Presentation (screens) | widget (e2e-equivalent) | Every spec state with its text and action, confirmations, role-swap navigation, both themes, 360 dp at 130 % | `test/presentation/screens/room_*/*_test.dart` | `flutter test test/presentation/screens` |
| Feature flow | widget e2e (real controllers on loopback TCP, in-memory discovery, recording engines, test clock) | Loop + metronome + idle close (two phones); handover (three phones); artifact = printed `[controls-e2e]` / `[handover-e2e]` lines | `test/e2e/*_test.dart` | `flutter test test/e2e` |
| Docs / device script | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (state, messages, controller, ActiveRoom, routing) | `flutter test` |
| Build | After phase completion (before the ponytail review) | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |

Flutter lives at `D:\flutter\bin` (AD-007). C: is nearly full: export `TEMP`/`TMP` to `D:\tmp_cantae_flutter` before `flutter test`.

---

## Execution Plan

Phases run in order; tasks within a phase run in order. Each phase ends with the Build gate and the ponytail review. Every arrow is a direct dependency (cross-phase ones start the line).

### Phase 1: Domain — loop, metronome, inactivity, handover keys

```
T1 → T2
T1 → T3
T4
T5
T6
```

### Phase 2: Protocol v3

```
T1 → T7
T4 → T7 → T8 → T9
T10
```

### Phase 3: Rehearsal — loop, metronome, inactivity

```
T3 → T11 → T13
T2 → T13
T7 → T13
T12 → T13 → T16
T5 → T16
T12 → T14
T15
T7 → T17
T18
```

### Phase 4: Session — handover plumbing

```
T19 → T20 → T21
T6 → T20
T10 → T20
```

### Phase 5: Rehearsal — handover

```
T8 → T22 → T23 → T24
T21 → T22 → T25 → T26
T21 → T25
```

### Phase 6: Presentation — state

```
T27 → T28 → T29 → T30 → T31
T24 → T29
T26 → T29
T29 → T32
T29 → T33
```

### Phase 7: Presentation — widgets and screens

```
T34 → T36
T35 → T36
T31 → T36
T32 → T37
T38
```

### Phase 8: E2E and docs

```
T39
T40
T41
```

---

## Task Breakdown

### T1: Loop and metronome in `RoomPlaybackState`

**What**: Add `loopStartMs` / `loopEndMs` (both or neither), `metronomeOn` and `loopBreathMs = 500`; `positionAt` wraps with the breath (`k = e mod C`, `C = (end − start) + 500`; `start` while `k < 500`, else `start + (k − 500)`); `shiftedBy` keeps the new fields.
**Where**: `lib/domain/rehearsal_room/room_playback_state.dart`
**Depends on**: None
**Reuses**: current `positionAt` (unchanged without loop)
**Requirement**: CTL-06, CTL-45

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes listed in the test header first: before the end; exactly at the end; inside the breath; first and n-th repetition; end = duration wraps instead of clamping; paused/stopped ignore time; no loop = old behavior.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_playback_state_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): add the loop and metronome to the room state`
**Status**: ✅ Done

---

### T2: Loop and metronome transitions in `RoomPlaybackAuthority`

**What**: `setLoop(start, end, now, durationMs)` (only playing; `LoopController.isValid`; re-anchors at `now` with position `end`), `clearLoop(now, durationMs)` (anchor = `positionAt(now)`, phase kept), `setMetronome(on)`, `changeSong(id, metronomeOn:)` clears the loop; `start`/`pause` keep loop and metronome.
**Where**: `lib/domain/rehearsal_room/room_playback_authority.dart`
**Depends on**: T1
**Reuses**: `LoopController.isValid`, `_move`
**Requirement**: CTL-02, CTL-03, CTL-07, CTL-09, CTL-11, CTL-21

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: loop while paused/stopped (`room.not-playing`), end ≤ start / start < 0 / end > duration (`room.loop-invalid`), clear with no loop (no-op failure), clear inside the breath (continues from `start`), pause/continue keep the loop, song change clears it, every success bumps `stateRevision`.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_playback_authority_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): let the master set and clear the room loop and metronome`
**Status**: ✅ Done

---

### T3: Breath and next jump in `PlaybackAlignment`

**What**: Inside a breath `plan` returns `PlayFrom(start, breathEndEpoch)`; new `nextLoopJumpAt(state, nowMs, durationMs) → int?` (this device's epoch of the next arrival at the loop end; null without loop or not playing).
**Where**: `lib/domain/rehearsal_room/playback_alignment.dart`
**Depends on**: T1
**Reuses**: `plan`
**Requirement**: CTL-05, CTL-06, CTL-45

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: late join inside the loop, inside the breath, exactly at a jump, `Finished` never returned while looping at end = duration, paused → null jump.
- [x] Gate: `flutter test test/domain/rehearsal_room/playback_alignment_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): plan loop breaths and jumps`
**Status**: ✅ Done

---

### T4: Tempo in `RoomSongManifest`

**What**: Optional `ManifestTempo(bpm, beatsPerMeasure, downbeatAccent)`; `validate` refuses bpm outside 30–300 or beats outside 2–16; `fromSong` fills it from `MetronomeConfig`.
**Where**: `lib/domain/rehearsal_room/room_song_manifest.dart`
**Depends on**: None
**Reuses**: `MetronomeConfig` bounds
**Requirement**: CTL-13

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: no tempo is valid; 29/301 bpm and 1/17 beats invalid; accent kept.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_song_manifest_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): carry the song tempo in the room song data`
**Status**: ✅ Done

---

### T5: `RoomIdleClock`

**What**: Pure clock: `touch(now)`, `status(now, playing:) → active | warning | expired`; playing resets; warning from 25 min, expired from 30 min.
**Where**: `lib/domain/rehearsal_room/room_idle_clock.dart`
**Depends on**: None
**Reuses**: -
**Requirement**: CTL-25, CTL-26, CTL-27, CTL-29

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: 24:59 active, 25:00 warning, 29:59 warning, 30:00 expired, playing at 40 min active and resets, touch resets warning.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_idle_clock_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): add the room inactivity clock`
**Status**: ✅ Done

---

### T6: `HandoverSecrets`

**What**: `personKey(sessionKey, nonce, newMasterId)` = HMAC-SHA-256 over `"cantae-handover" ‖ nonce ‖ newMasterId`; `seal(sessionKey, bytes)` / `open(sessionKey, sealed) → Result` with AES-GCM and an HKDF key; `open` fails closed.
**Where**: `lib/domain/session/handover_secrets.dart`
**Depends on**: None
**Reuses**: `cryptography` (AD-011), `Result`
**Requirement**: CTL-35, CTL-42

**Tools**: MCP: `context7` (cryptography AesGcm/Hkdf API) · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: same inputs → same key on both sides; other nonce / other new master → other key; open with wrong key, one flipped byte, truncated bytes → failure (`session.handover-sealed-invalid`), never a throw.
- [x] `check_layers.py` passes (no Flutter import in domain).
- [x] Gate: `flutter test test/domain/session/handover_secrets_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): derive and seal the one-time handover keys`
**Status**: ✅ Done

---

### T7: Extend the room messages

**What**: 0x11 state gains loop + metronome fields; 0x0C manifest gains the optional tempo; 0x14 `RoomEnded` gains a reason (0 master, 1 inactivity); decoders refuse loop fields out of range.
**Where**: `lib/data/session/room_application_message.dart`
**Depends on**: T1, T4
**Reuses**: existing reader/writer helpers
**Requirement**: CTL-12, CTL-13, CTL-29, CTL-47

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip with and without loop / tempo / reason; truncated bytes and a loop with only one end → `null`, never a throw.
- [x] Gate: `flutter test test/data/session/room_rehearsal_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): send the loop, metronome, tempo and end reason`
**Status**: ✅ Done

---

### T8: Handover messages 0x16–0x19

**What**: `HandoverOfferMessage` (sealed body), `HandoverAcceptedMessage`, `HandoverCancelledMessage`, `MasterChangedMessage(newMasterDeviceId, newMasterName, generation, nonce16)`; plus the offer body codec (generation, room id, code, new master name, state, people with naipe and key32, former master).
**Where**: `lib/data/session/room_application_message.dart`
**Depends on**: T7
**Reuses**: helpers from T7
**Requirement**: CTL-34, CTL-35, CTL-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip of each; key not 32 bytes, nonce not 16 bytes, > 8 people, truncated → `null`.
- [x] Gate: `flutter test test/data/session/room_rehearsal_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): add the master handover messages`
**Status**: ✅ Done

---

### T9: Protocol version 3

**What**: `roomProtocolVersion = 3`; a v2 join or return is refused with the existing protocol refusal.
**Where**: `lib/domain/session/room_entry_rules.dart`
**Depends on**: T8
**Reuses**: AD-015 refusal path
**Requirement**: CTL-46

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Test: a v2 `JoinRequest` and a v2 `RejoinRequest` are refused (`session.protocol-mismatch` / `session.rejoin-refused`).
- [x] Gate: `flutter test` (full: shared contract)

**Tests**: unit
**Gate**: full
**Commit**: `feat(rehearsal-room-controls): bump the room protocol to version 3`
**Status**: ✅ Done

---

### T10: Room generation in the announcement

**What**: `RoomAnnouncement.generation` / `DiscoveredRoom.generation` (default 0) carried as TXT `g` by `NsdRoomDiscovery` and by `InMemoryRoomDiscovery`.
**Where**: `lib/domain/session/room_discovery.dart` (+ `lib/infrastructure/network/nsd_room_discovery.dart`, `test/fixtures/room_fakes.dart`)
**Depends on**: None
**Reuses**: TXT `m`/`s`/`v` pattern
**Requirement**: CTL-34, CTL-35

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] TXT round-trip with `g`, missing `g` → 0, garbage `g` → 0.
- [x] Gate: `flutter test test/infrastructure test/data/session`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): announce the room generation`
**Status**: ✅ Done

---

### T11: Loop jumps and `adopt` in `PlaybackApplier`

**What**: After a `PlayFrom` with a loop, a timer at `nextLoopJumpAt` does pause → `seekAllTo(start)` → `playAt(jump + 500)` and reschedules; cancelled by a newer state, `HoldAt` and `dispose`; no `finished` while looping; `adopt(state)` records revision and playing flag and schedules the next jump with no engine call.
**Where**: `lib/data/rehearsal_room/playback_applier.dart`
**Depends on**: T3
**Reuses**: queue, `plan`
**Requirement**: CTL-05, CTL-09, CTL-45, CTL-47

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first (fake clock + `RecordingAudioEngine`): three repetitions → three jumps at the computed instants and no network; pause cancels the timer; a state with an equal revision is skipped; end = duration loops, no `finished`; `adopt` sends no engine call; dispose cancels.
- [x] Gate: `flutter test test/data/rehearsal_room/playback_applier_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): repeat the room loop locally on each device`
**Status**: ✅ Done

---

### T12: `RoomClickTrack`

**What**: `load(engine, builder, song) → Future<bool>`: builds the click from the song tempo and adds it as `metronome` (exempt from solo) at volume 0; `false` on builder failure or an engine throw, leaving the voices loaded.
**Where**: `lib/data/rehearsal_room/room_click_track.dart`
**Depends on**: None
**Reuses**: `ClickTrackBuilder`, `metronomeTrackId`
**Requirement**: CTL-16, CTL-19

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: no tempo → false, no track; builder failure → false; `addTrack` throws → false; success → track at volume 0.
- [x] Gate: `flutter test test/data/rehearsal_room/room_click_track_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): load the room click track with the song`
**Status**: ✅ Done

---

### T13: Loop and metronome in `RehearsalHost`

**What**: `markLoopStart()`, `markLoopEnd()`, `clearLoop()`, `toggleMetronome()`; pending start dropped when the song ends or changes; click loaded in `_prepareHere`; manifest carries the tempo; view exposes `pendingLoopStartMs`, `clickFailed`.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T2, T7, T11, T12
**Reuses**: `_transition`, `_prepareHere`
**Requirement**: CTL-01, CTL-02, CTL-03, CTL-07, CTL-11, CTL-13, CTL-15, CTL-16, CTL-19, CTL-21, CTL-44

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: start marked sends nothing; end sends one state with the loop to every ready person; end ≤ start → `room.loop-invalid`, nothing sent; clear sends the continuing state; metronome toggle sends; song change clears the loop and sets the metronome from "ligar ao abrir"; song end drops the pending start; click failure keeps the host ready.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): mark the loop and switch the metronome from the master`
**Status**: ✅ Done

---

### T14: Loop and metronome in `RehearsalMember`

**What**: Click loaded in `_loadSong` (ready even if it fails); view exposes the room loop, `metronomeOn` and `clickFailed`; states from the master drive the loop through the applier.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T12
**Reuses**: `_loadSong`, `_onState`
**Requirement**: CTL-10, CTL-12, CTL-16, CTL-19, CTL-22, CTL-23

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: ready mid-loop plays inside the loop at the room position; ready with metronome on → click in the engine; forged loop / metronome from a non-master path ignored; invalid loop bytes ignored.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): follow the room loop and metronome as a singer`
**Status**: ✅ Done

---

### T15: Received songs keep their tempo

**What**: `ReceivedSongStore` saves the manifest tempo as the received song's `MetronomeConfig` (`enabledByDefault: false`).
**Where**: `lib/data/rehearsal_room/received_song_store.dart`
**Depends on**: None
**Reuses**: drift repositories on `NativeDatabase.memory()` (AD-010)
**Requirement**: CTL-13

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Test: received with tempo → library song has it; without → none; replaced received song updates it.
- [x] Gate: `flutter test test/data/rehearsal_room/received_song_store_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): keep the tempo of a received song`
**Status**: ✅ Done

---

### T16: Room inactivity in `RehearsalHost`

**What**: `RoomIdleClock` checked on the probe timer and touched by start, pause, loop, metronome, song change; `noteActivity()`; view `closingSoon`; at expiry `end(reason: inactivity)` sends `RoomEnded(inactivity)`.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T5, T13
**Reuses**: `end()`
**Requirement**: CTL-25, CTL-26, CTL-27, CTL-28, CTL-29, CTL-30

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Fake-clock tests: 25 min idle → `closingSoon`; `noteActivity` clears it; playing 40 min never closes; 30 min idle → every person gets `RoomEnded(inactivity)` and the engine stops.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): close an idle room after 30 min with a warning at 25`
**Status**: ✅ Done

---

### T17: End reason on the singer side

**What**: `RehearsalMemberView.endReason` (master / inactivity) from `RoomEnded`.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T7
**Reuses**: `_onEnded`
**Requirement**: CTL-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Test: both reasons reach the view; no return attempt in either case.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): tell the singer why the room closed`
**Status**: ✅ Done

---

### T18: Guard: a connected person never expires while the room is open

**What**: Test only: with probe replies flowing, a singer stays connected 40 min on the fake clock (per-person TTL renewed by envelopes).
**Where**: `test/data/session/room_session_controller_test.dart`
**Depends on**: None
**Reuses**: loopback fixtures
**Requirement**: CTL-24

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Test passes against current code and fails if `verifyEnvelope` stops renewing `lastActivityAt` (checked once by hand, reverted).
- [x] Gate: `flutter test test/data/session/room_session_controller_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `test(rehearsal-room-controls): guard that a connected singer never expires in an open room`
**Status**: ✅ Done

---

### T19: Seed returning people in the state machine

**What**: `seedReturning(id, displayName, key, now)`: the person is `away` with `previousSessionKey = key` and `awaySince = now`, counts toward the 8 slots, returns through `beginRejoin`/`acceptRejoin`, expires after 2 min.
**Where**: `lib/domain/session/room_session_state_machine.dart`
**Depends on**: None
**Reuses**: AD-017 `away` path
**Requirement**: CTL-35, CTL-40

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: proof with the seeded key accepted; other key refused; after 2 min refused and slot free; seeding a 9th refused; seeded id not reachable by a normal join without approval.
- [x] Gate: `flutter test test/domain/session/room_session_state_machine_rejoin_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): seed the people returning after a master handover`
**Status**: ✅ Done

---

### T20: Controller — host side of the handover

**What**: `createRoom({id, code, generation, returning})`; `refusePending(reason)`; `handoverKeyFor(id, nonce, newMasterId)`; `sealFor(id, bytes)` / `openFrom(id, bytes)`.
**Where**: `lib/data/session/room_session_controller.dart`
**Depends on**: T6, T10, T19
**Reuses**: `createRoom`, `_refuseAndClose`, state machine keys
**Requirement**: CTL-34, CTL-41, CTL-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: a room created with an id, code and generation is announced with them; a seeded person returns by proof without approval; a pending request is refused with `session.master-changed`; seal/open round-trips only between the right pair.
- [x] Gate: `flutter test test/data/session`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room-controls): host a handed-over room and its returning people`
**Status**: ✅ Done

---

### T21: Controller — singer side of the handover

**What**: `expectHandover({generation, key})` (forgets the last address; discovery accepts only `g ≥ generation`); `handoverKey(nonce, newMasterId)` from the session key; `openFromMaster/sealForMaster`.
**Where**: `lib/data/session/room_session_controller.dart`
**Depends on**: T20
**Reuses**: `rejoin()`, `_connectToRoom`
**Requirement**: CTL-35, CTL-40

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: with two announcements of the same room, the return reaches only the newer generation; the derived key equals the host's; return after 2 min refused.
- [x] Gate: `flutter test test/data/session`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room-controls): return to a handed-over room as a singer`
**Status**: ✅ Done

---

### T22: `RoomHandover` offer helper

**What**: Builds the offer body for P (people from the host view, one key per person via `handoverKeyFor`, former master key, state shifted to P's clock) and opens it on P's side.
**Where**: `lib/data/rehearsal_room/room_handover.dart`
**Depends on**: T8, T21
**Reuses**: `HandoverSecrets`, controller seal/open
**Requirement**: CTL-34, CTL-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: built offer opens on P with the same people, keys, state and generation; tampered offer → failure; each person's key equals what that person derives.
- [x] Gate: `flutter test test/data/rehearsal_room/room_handover_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): build and open the handover offer`
**Status**: ✅ Done

---

### T23: `RehearsalHost.handOver`

**What**: Eligibility (connected and ready, or any connected without a song); locks controls (`handingOverTo`); sends the offer; on accept refuses pending requests, sends `MasterChanged` to each other person, stops announcing and reports the swap on `handovers`; 10 s timeout, refusal or P leaving → `HandoverCancelled` to P and `room.handover-failed`.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T22
**Reuses**: `_send`, `_people`
**Requirement**: CTL-31, CTL-38, CTL-39, CTL-41, CTL-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: a loading person is not eligible; start/pause/loop/metronome/song/handover refused while locked; timeout → failure, still host, everyone connected; late accept gets a cancel; accept → each other person gets `MasterChanged` with its own nonce; forged handover messages from a singer ignored.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): hand the room over to another person`
**Status**: ✅ Done

---

### T24: `RehearsalHost.adopt`

**What**: Named constructor for the new master: song already loaded, manifest, state (revision kept), people with naipe, fresh `RoomIdleClock`; `PlaybackApplier.adopt`; same manifest sent on reconnection.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T23
**Reuses**: constructor wiring
**Requirement**: CTL-34, CTL-48

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: adopting a playing loop sends no engine call and the next jump happens on time; a returning person gets the same manifest and, after ready, a state with the same revision; idle clock starts at zero.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): take over a room that is already playing`
**Status**: ✅ Done

---

### T25: `RehearsalMember` — offer and master change

**What**: `handoverOffers` stream (opened offer for P; it answers accepted/cancelled through the owner); on `MasterChanged`: `expectHandover`, a `changingMaster` return (refused retried, no `realign`, status stays synced), `masterName` updated, `masterChanges` stream for the toast.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T21, T22
**Reuses**: `_returnToRoom` loop, `ReconnectPolicy`
**Requirement**: CTL-35, CTL-37, CTL-40

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback tests: master change → returns to the new host without approval and with no `pause` on the engine; old host still announced → refused then retried; nothing in 2 min → `rejoinFailed`; forged `MasterChanged` from the wire path ignored.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): follow the room to its new master`
**Status**: ✅ Done

---

### T26: `RehearsalMember.adopt`

**What**: Named constructor for the old master turned singer: song loaded, manifest, state adopted, starts in the `changingMaster` return with its own key.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T25
**Reuses**: T25 return
**Requirement**: CTL-36

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: no engine call on adopt; same manifest from the new host → `Ready` without reload; next loop jump keeps its instant.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): keep the old master in the room as a singer`
**Status**: ✅ Done

---

### T27: Click volume in `RoomListening`

**What**: `setRoomMetronome(on)`, `setClickVolume`, `setClickMuted`; click volume = `on && !muted && !silenced ? volume : 0`, starting at 1.0, kept across songs only within the room.
**Where**: `lib/presentation/providers/room_listening.dart`
**Depends on**: None
**Reuses**: `_apply`
**Requirement**: CTL-18, CTL-20

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: off → 0; on → volume; muted → 0; silenced → 0 and back; voices unchanged.
- [x] Gate: `flutter test test/presentation/providers/room_listening_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): set the click volume on this device only`
**Status**: ✅ Done

---

### T28: `ActiveRoom` owns the room listening

**What**: `ActiveRoom.listening` (one `RoomListening` per room, disposed with it); `MasterRoomNotifier` and `SingerRoomNotifier` use it instead of building their own.
**Where**: `lib/presentation/providers/active_room_notifier.dart` (+ the two notifiers)
**Depends on**: T27
**Reuses**: current tests as a guard (unchanged behavior)
**Requirement**: CTL-36

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Existing notifier tests pass unchanged (any needed change asked first); new test: naipe chosen in one notifier is seen by a notifier built later on the same room.
- [x] Gate: `flutter test` (full: shared contract)

**Tests**: unit
**Gate**: full
**Commit**: `refactor(rehearsal-room-controls): keep the room listening on the active room`
**Status**: ✅ Done

---

### T29: `ActiveRoomNotifier` — click builder, idle notice and role swap

**What**: `RoomRehearsals` takes the `ClickTrackBuilder`; inactivity end sets the exit notice "A sala fechou depois de 30 min sem atividade."; on P: an offer creates the host controller + adopted host, answers accepted/cancelled, swaps `ActiveRoom` to host; on M: `handOver(to)` swaps to a new joiner controller + adopted member; same `RoomListening`; `roomRoleNoticeProvider` gets "Você agora é o Mestre." / "<nome> agora é o Mestre.".
**Where**: `lib/presentation/providers/active_room_notifier.dart`
**Depends on**: T24, T26, T28
**Reuses**: `host()`, `close()`
**Requirement**: CTL-29, CTL-34, CTL-36, CTL-37

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Loopback tests (two notifiers): after the swap P's `ActiveRoom.role == host` and M's `== member`, same room id and code, listening state kept, no engine `pause`; P failing to create the room → M stays host; idle close → exit notice text.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: full
**Commit**: `feat(rehearsal-room-controls): swap the room roles on a master handover`
**Status**: ✅ Done

---

### T30: `MasterRoomNotifier` — loop and metronome

**What**: State and actions: loop button label/caption/disabled phrase ("Inicie a música para marcar o loop."), "Trecho recusado" banner, metronome label "Metrônomo ♩ 72", disabled phrase "Esta música não tem andamento.", toasts "Metrônomo ligado/desligado para todos", "Metrônomo desligado" banner, click row values.
**Where**: `lib/presentation/providers/master_room_notifier.dart`
**Depends on**: T29
**Reuses**: `room.listening`
**Requirement**: CTL-01, CTL-02, CTL-03, CTL-04, CTL-07, CTL-08, CTL-14, CTL-15, CTL-17, CTL-18, CTL-19

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: every label and phrase per state; caption "Repetindo trecho 0:41–1:12"; toasts on toggle.
- [x] Gate: `flutter test test/presentation/providers/master_room_notifier_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): drive the loop and metronome from the master room`
**Status**: ✅ Done

---

### T31: `MasterRoomNotifier` — inactivity and handover

**What**: `closingSoon` banner + `keepOpen()`; approve/reject call `noteActivity()`; eligible people for "Passar mestre", empty text, `passMasterTo(id)`, "Passando o mestre para Pedro…" lock, "Não deu para passar o mestre." toast.
**Where**: `lib/presentation/providers/master_room_notifier.dart`
**Depends on**: T30
**Reuses**: `approve` / `reject`
**Requirement**: CTL-25, CTL-27, CTL-28, CTL-30, CTL-31, CTL-32, CTL-38, CTL-39

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: banner appears/clears; approve touches the clock; eligibility list and empty text; lock phrase; failure toast.
- [x] Gate: `flutter test test/presentation/providers/master_room_notifier_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): keep the room open and pass the master from the master room`
**Status**: ✅ Done

---

### T32: `SingerRoomNotifier` — loop, metronome and role swap

**What**: Loop region + caption "Repetindo trecho 0:41–1:12 · Mestre: Marina"; metronome row while on; click failure banner; a role swap is not a departure (`goToMaster` flag); "<nome> agora é o Mestre." toast and `masterLine` updated.
**Where**: `lib/presentation/providers/singer_room_notifier.dart`
**Depends on**: T29
**Reuses**: `room.listening`
**Requirement**: CTL-08, CTL-18, CTL-19, CTL-37

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: caption and region; row only while on; swap to host sets the flag without `inRoom: false`; toast and new master name.
- [x] Gate: `flutter test test/presentation/providers/singer_room_notifier_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): show the loop, the click and the new master to the singer`
**Status**: ✅ Done

---

### T33: `RoomNowPlayingBridge` follows the role

**What**: Listens to `activeRoomProvider`; after a swap the notification says "Sala de <novo Mestre>" and Tocar/Pausar = para todos only on the new master.
**Where**: `lib/presentation/providers/room_now_playing_bridge.dart`
**Depends on**: T29
**Reuses**: current mapping
**Requirement**: CTL-43

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: role swap both ways updates title and command meaning.
- [x] Gate: `flutter test test/presentation/providers/room_now_playing_bridge_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): update the lock screen after a master handover`
**Status**: ✅ Done

---

### T34: `PassMasterSheet`

**What**: Bottom sheet "Passar mestre" listing eligible people (name + naipe badge), empty text "Ninguém pode receber agora. Só quem já carregou a música."
**Where**: `lib/presentation/widgets/pass_master_sheet.dart`
**Depends on**: None
**Reuses**: `ConfirmSheet` scrim/radius, `RoomPersonRow`
**Requirement**: CTL-31, CTL-32

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: list and empty variants, dark theme, radio/button semantics, ≥ 44 dp, 130 % font.
- [x] Gate: `flutter test test/presentation/widgets/pass_master_sheet_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): add the pass master sheet`
**Status**: ✅ Done

---

### T35: `MasterRoomControls`

**What**: Row of two `TonalButton`s (loop with its three labels, metronome positive/disabled) with the disabled phrase above; fits 360 dp at 130 %.
**Where**: `lib/presentation/widgets/master_room_controls.dart`
**Depends on**: None
**Reuses**: `TonalButton`, `MonoNumbersText`
**Requirement**: CTL-01, CTL-04, CTL-14, CTL-17

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget tests: each label, positive state, disabled with phrase, dark theme, semantics, 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/widgets/master_room_controls_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): add the master room controls row`
**Status**: ✅ Done

---

### T36: Sala do Mestre screen

**What**: Controls row, loop region/caption on `PlaybackProgress`, metronome `MixTrackRow` in the panel, inactivity `Banner` with "Manter aberta", "Passar mestre" in the "Pessoas" tab → `PassMasterSheet` → `ConfirmSheet`, lock phrase, toasts, navigation to the singer screen on a swap.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T31, T34, T35
**Reuses**: existing screen structure
**Requirement**: CTL-01, CTL-08, CTL-18, CTL-27, CTL-28, CTL-31, CTL-33, CTL-37, CTL-38

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-routing`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests: every new state with its text, confirmation texts, swap navigation, both themes, 360 dp at 130 %, one primary action.
- [x] Gate: `flutter test test/presentation/screens/room_master`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): show the loop, metronome, idle warning and pass master in the master room`
**Status**: ✅ Done

---

### T37: Tela do Cantor screen

**What**: `PlaybackProgress` with the loop region and caption, metronome `MixTrackRow` while on, click failure banner, navigation to the master room on a swap with "Você agora é o Mestre.".
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T32
**Reuses**: existing screen structure
**Requirement**: CTL-08, CTL-18, CTL-19, CTL-37

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-routing`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests: loop caption, row only while on, swap navigation and toast, both themes, 360 dp at 130 %.
- [x] Gate: `flutter test test/presentation/screens/room_singer`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): show the loop, click and master change to the singer`
**Status**: ✅ Done

---

### T38: "A sala mudou de Mestre" on Entrar em sala

**What**: `joinOutcomeFor` maps `session.master-changed` to a new outcome; Entrar em sala shows "A sala mudou de Mestre. Peça para entrar de novo."
**Where**: `lib/domain/session/room_entry_rules.dart` (+ room join screen text)
**Depends on**: None
**Reuses**: outcome → text mapping
**Requirement**: CTL-41

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Tests: mapping unit test; join screen shows the text.
- [x] Gate: `flutter test test/domain/session test/presentation/screens/room_join`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room-controls): tell a waiting person the room changed master`
**Status**: ✅ Done

---

### T39: E2E — loop, metronome and idle close

**What**: Two phones (real controllers, loopback TCP, recording engines, test clock): mark 0:10–0:20, three repetitions with identical jump instants on both engines and no new network message; "Desligar loop" continues from the room position; metronome on reaches both engines with the same `playAt`; click volume on one does not change the other; stopped room warns at 25 min and closes at 30 min. Prints `[controls-e2e]` lines.
**Where**: `test/e2e/rehearsal_room_controls_flow_test.dart`
**Depends on**: None
**Reuses**: `room_phones.dart`, `room_loopback.dart`
**Requirement**: CTL-05, CTL-07, CTL-10, CTL-16, CTL-18, CTL-22, CTL-27, CTL-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Every assertion prints its `[controls-e2e]` line.
- [x] Gate: `flutter test test/e2e/rehearsal_room_controls_flow_test.dart`

**Tests**: e2e
**Gate**: full
**Commit**: `test(rehearsal-room-controls): add the loop, metronome and idle close flow`
**Status**: ✅ Done

---

### T40: E2E — master handover

**What**: Three phones (Marina, Pedro, Ana) with the song playing in a loop: Marina passes to Pedro; Ana returns to Pedro without a request; no engine gets `pause`; the next loop jump keeps its instant; Pedro pauses for everyone and Marina (now singer) pauses too; a pending request is refused with the new text; a forged offer from Ana is ignored. Prints `[handover-e2e]` lines.
**Where**: `test/e2e/master_handover_flow_test.dart`
**Depends on**: None
**Reuses**: `room_phones.dart`
**Requirement**: CTL-34, CTL-35, CTL-36, CTL-37, CTL-41, CTL-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Every assertion prints its `[handover-e2e]` line.
- [x] Gate: `flutter test test/e2e/master_handover_flow_test.dart`

**Tests**: e2e
**Gate**: full
**Commit**: `test(rehearsal-room-controls): add the master handover flow`
**Status**: ✅ Done

---

### T41: Docs and device script

**What**: UI_SPEC §6.9 / §6.10 / §6.10b (controls row, loop states, metronome row, idle banner, Passar mestre, "e loops" back in the no-network card), COMPONENTS.md (`PassMasterSheet`, `MasterRoomControls`), `docs/device-test-rehearsal-room-controls.md` (loop jump audible alignment, breath on a slow phone, handover time to controls back, lock screen after a swap).
**Where**: `docs/design/UI_SPEC.md` (+ `docs/design/COMPONENTS.md`, `docs/device-test-rehearsal-room-controls.md`)
**Depends on**: None
**Reuses**: `docs/device-test-rehearsal-room.md` format
**Requirement**: CTL-05, CTL-08, CTL-27, CTL-34

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Docs match the screens; build gate passes.
- [x] Gate: build

**Tests**: none
**Gate**: build
**Commit**: `docs(rehearsal-room-controls): document the room controls and their device script`
**Status**: ✅ Done

---

## Phase Execution Map

One chain per line, phases in order:

```
T1 → T2
T1 → T3
T4
T5
T6
T1 → T7
T4 → T7 → T8 → T9
T10
T3 → T11 → T13
T2 → T13
T7 → T13
T12 → T13 → T16
T5 → T16
T12 → T14
T15
T7 → T17
T18
T19 → T20 → T21
T6 → T20
T10 → T20
T8 → T22 → T23 → T24
T21 → T22 → T25 → T26
T21 → T25
T27 → T28 → T29 → T30 → T31
T24 → T29
T26 → T29
T29 → T32
T29 → T33
T34 → T36
T35 → T36
T31 → T36
T32 → T37
T38
T39
T40
T41
```

Batches (~7 tasks, whole consecutive phases): A = Phase 1 (6) · B = Phase 2 (4; adding Phase 3 would make 12) · C = Phase 3 (8) · D = Phases 4 + 5 (8) · E = Phase 6 (7) · F = Phases 7 + 8 (8). Six workers, run one after another.

---

## Requirement → Task map

| Req | Tasks | Req | Tasks | Req | Tasks |
| --- | --- | --- | --- | --- | --- |
| CTL-01 | T13, T30, T35, T36 | CTL-17 | T30, T35 | CTL-33 | T36 |
| CTL-02 | T2, T13, T30 | CTL-18 | T27, T30, T32, T36, T37, T39 | CTL-34 | T8, T10, T20, T22, T24, T29, T40, T41 |
| CTL-03 | T2, T13, T30 | CTL-19 | T12, T13, T14, T30, T32, T37 | CTL-35 | T6, T8, T10, T19, T21, T25, T40 |
| CTL-04 | T30, T35 | CTL-20 | T27 | CTL-36 | T26, T28, T29, T40 |
| CTL-05 | T3, T11, T39, T41 | CTL-21 | T2, T13 | CTL-37 | T25, T29, T32, T36, T37, T40 |
| CTL-06 | T1, T3 | CTL-22 | T14, T39 | CTL-38 | T23, T31, T36 |
| CTL-07 | T2, T13, T30, T39 | CTL-23 | T14 | CTL-39 | T23, T31 |
| CTL-08 | T30, T32, T36, T37, T41 | CTL-24 | T18 | CTL-40 | T19, T21, T25 |
| CTL-09 | T2, T11 | CTL-25 | T5, T16, T31 | CTL-41 | T20, T23, T38, T40 |
| CTL-10 | T14, T39 | CTL-26 | T5, T16 | CTL-42 | T6, T8, T20, T22, T23, T40 |
| CTL-11 | T2, T13 | CTL-27 | T5, T16, T31, T36, T39, T41 | CTL-43 | T33 |
| CTL-12 | T7, T14 | CTL-28 | T16, T31, T36 | CTL-44 | T13 |
| CTL-13 | T4, T7, T13, T15 | CTL-29 | T5, T7, T16, T17, T29, T39 | CTL-45 | T1, T3, T11 |
| CTL-14 | T30, T35 | CTL-30 | T16, T31 | CTL-46 | T9 |
| CTL-15 | T13, T30 | CTL-31 | T23, T31, T34, T36 | CTL-47 | T7, T11 |
| CTL-16 | T12, T13, T14, T39 | CTL-32 | T31, T34 | CTL-48 | T24 |

**Coverage:** 48 total, 48 mapped, 0 unmapped.
