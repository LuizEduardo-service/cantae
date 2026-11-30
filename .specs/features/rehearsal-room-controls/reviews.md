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

---

## Phase 2

**Range:** `140ed14..96a768a` (T7–T10 + a lint cleanup). Load assumed: one room, up to 8 phones; a room message is decoded once per envelope, a handover happens at most a few times per rehearsal.

**What this change does:** The room state on the wire (0x11) now carries the loop and the metronome, the song data (0x0C) carries the optional tempo, and "room ended" (0x14) says whether the master ended it or the room was idle for 30 min. Four new messages (0x16–0x19) and a sealed offer body carry "Passar mestre". The protocol is version 3, so a v2 app is refused, and the mDNS record carries the room generation as `g`.

### Nice to have

1. **Key and nonce lengths live only in the codec** (`lib/data/session/room_application_message.dart` `_handoverKeyLength`, `_handoverNonceLength`)
   - **What this is:** The decoder refuses a one-time key that is not 32 bytes and a `MasterChanged` nonce that is not 16 bytes.
   - **Problem:** Nothing makes the nonce yet (T22 will). The return challenge nonce in the same app is 32 bytes; if T22 copies that size, every `MasterChanged` decodes to `null` and every handover times out.
   - **Fix:** When T22 adds the nonce generator, put both lengths on `HandoverSecrets` and read them in the codec.
   - **If we skip it:** One wrong number in T22 breaks the handover with no error, only a timeout.

Checked and not findings:
- Every decoder path throws only `FormatException` (bounded `_take`, `utf8.decode`, enum index), which `tryDecode` / `HandoverOffer.tryDecode` turn into `null`; tests cut every v3 and handover message at every byte, add a trailing byte, and feed garbage.
- The Phase 1 handoff holds: 0x11 and the offer state refuse a loop with one end and `end ≤ start` (`end = start − 500` included), so `loopCycleMs` is never 0 after decoding.
- v2 bytes give `null`: a v2 0x11 lacks the loop flags, a v2 0x14 lacks the reason, a v2 0x0C lacks the tempo flag. Callers of `RoomEndedMessage` (`rehearsal_host.dart:366`, `rehearsal_member.dart:245`) still compile and send the default reason (master).
- `g` is written only above 0, so the NET-01 test that pins the TXT keys still holds; missing, garbage, negative or overflowing `g` reads as 0.
- The bump to 3 made two old round-trip tests pass the default value; their decoders read a missing version as 0, so they still prove the field travels (kept with an `ignore`, `96a768a`).

**Handoff to Phase 4 (T20, T22, T40):** the new master announces the **same service name** (room id) as the old one.
- In the test fake, `RoomBus` keys rooms by id: if P announces and then M calls `stopAdvertising`, `_current.remove(id)` drops P's record, so a person who starts scanning after that never sees P (`test/fixtures/room_fakes.dart:22-28`). The generation filter (`g ≥` expected) must also drop the "lost" event, which carries `g = 0`.
- On real phones, two mDNS registrations with the same name at the same time can make the system rename the second one (for example `room-7f3a (2)`), and `discoveredRoomFrom` uses the service name as the room id. Not checked on a device; the T41 device script should look at it.

**Flaky test seen in the build gate (not this phase):** `test/data/rehearsal_room/rehearsal_member_test.dart` "10 s of silence with the socket still open: the singer closes it and returns (REH-72)" failed once under the full suite ("condition not reached" in `room_loopback.dart:24` `until`). It passed 5 of 5 times alone and in the re-run of the full gate (1626 passed). It does not touch the Phase 2 codecs. Left for a stabilization task.

Verdict: Ship.
Not checked: mDNS behavior on real phones (no device in this run).
