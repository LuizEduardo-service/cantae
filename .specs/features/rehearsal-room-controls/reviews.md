# Controles da sala de ensaio — Ponytail reviews

Method: `ponytail-review` (correct → safe → load → tested → fast → lean; every finding has a concrete case). One section per phase. Must/Should findings are applied before the next phase.

---

## Phase 1

**Range:** `958a8fd..238cf3a` (T1–T6). Load assumed: one room, up to 8 phones, the master's state changes a few times per minute; the loop math runs once per state and once per loop jump on each phone.

**What this change does:** The room state now carries a loop (start, end) and a metronome flag, and every phone turns it into the same position with a 500 ms breath at each repetition. The master's authority sets and clears the loop and switches the metronome; the alignment plans the breath and the next jump. The song data can carry a tempo, the room has a pure 25/30 min inactivity clock, and the handover keys are derived per person and sealed with AES-GCM.

### Should fix

1. **The loop math lived in two places** (`lib/domain/rehearsal_room/playback_alignment.dart` `_sinceLoopEnd`/`_cycle`, `room_playback_state.dart` `_loopedPosition`)
   - **What this is:** `positionAt` says where the room is; `nextLoopJumpAt` and the breath plan say when each phone jumps. Both need the cycle length `(end − start) + 500` and the position without the loop.
   - **Problem:** Each file computed them on its own. A change to the breath or the cycle in one file only makes a phone jump at an instant where `positionAt` reports a different place, so the singer and the master screen disagree.
   - **Fix:** `RoomPlaybackState.loopCycleMs` and `unloopedPositionAt` are the single source; the alignment reads them.
   - **If we skip it:** A later tweak of the breath splits audio and progress bar.
   - **Applied:** `66986e3 refactor(rehearsal-room-controls): keep the loop cycle math in the room state`.

2. **Tempo bounds copied from `MetronomeConfig`** (`lib/domain/rehearsal_room/room_song_manifest.dart` `ManifestTempo`)
   - **What this is:** The manifest refuses a tempo outside 30–300 bpm or 2–16 beats.
   - **Problem:** The numbers were copied, not read from `MetronomeConfig` (T4 said "Reuses: `MetronomeConfig` bounds"). If the library widens a bound, a song saved with, say, 320 bpm makes the whole manifest `room.manifest-invalid`: no singer can load that song.
   - **Fix:** Constants on `MetronomeConfig`, used by its asserts and by `ManifestTempo`.
   - **If we skip it:** A silent "song never loads" in the room after an unrelated library change.
   - **Applied:** `924d394 refactor(rehearsal-room-controls): read the tempo bounds from MetronomeConfig`.

### Nice to have

3. **`nextLoopJumpAt` takes a `durationMs` it never reads** (`playback_alignment.dart`)
   - **What this is:** The design signature is `nextLoopJumpAt(state, nowMs, durationMs)`.
   - **Problem:** A valid loop ends at or before the duration, so the jump never depends on it; callers pass a value that does nothing.
   - **Fix:** Drop the parameter when T11 wires the applier, if the design owner agrees.
   - **If we skip it:** One unused argument.

Checked and not findings:
- `clearLoop` during the 2 s start lead re-anchors at "now", so the start comes earlier than scheduled; every phone gets the same anchor and the late path keeps them together. Behavior, not a bug.
- `personKey` uses the session key that also signs envelopes. Envelope bytes start with the sender id, and the person's own id or the master's id never starts with `cantae-handover`, so no envelope tag equals a handover key.
- `HandoverSecrets.open` catches every error and fails closed (`session.handover-sealed-invalid`); tests cover wrong key, flipped nonce/body/tag bytes and truncation.

**Handoff to T7:** `RoomPlaybackState` trusts its loop fields. A decoded 0x11 with `end = start − 500` makes the cycle 0, and `%` by zero throws inside `positionAt`. T7's decoder must refuse `end ≤ start` and a single loop end (its Done-when already lists the second); CTL-12's duration check stays with the receiver.

Verdict: Ship (findings 1 and 2 applied).
Lean: -0 lines possible (finding 3 is one parameter).
Not checked: behavior on real phones (no device in this run).
