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

---

## Phase 3

**Range:** `3b639e9..HEAD` (T11–T18; T15 ran before T14). Load assumed: one room, up to 8 phones; one loop jump per repetition per phone, one idle check per 2 s probe tick on the master.

**What this change does:** Each phone repeats the room loop by its own timer (pause, seek to the loop start, play after the 500 ms breath), and `adopt` takes over a running engine with no engine call. The master marks the loop start and end, clears the loop and switches the metronome; every phone loads the click with the song at volume 0, and a received song keeps the master's tempo. The master warns at 25 min without activity and ends the room at 30 min with the reason, which the singer's view shows.

### Should fix

1. **"Desligar loop" on a paused room restarted the idle time with no test** (`lib/data/rehearsal_room/rehearsal_host.dart` `clearLoop`)
   - **What this is:** Every master action restarts the 30 min (CTL-25). Pause keeps the loop, so "Desligar loop" also works on a paused room.
   - **Problem:** It is the one loop action that matters while nothing plays (while playing, each tick already counts as activity). Deleting its `_touch()` left every test green, and the master would see the room close 30 min after the pause even though they just acted.
   - **Fix:** A test: loop set, paused, warning at 25 min, "Desligar loop" hides it and 24 min later there is no warning. Checked by hand that it fails without the `_touch()`.
   - **If we skip it:** A later refactor of the touches can drop this one silently.
   - **Applied:** `8df50d1 test(rehearsal-room-controls): guard that clearing the loop keeps a paused room open`.

### Nice to have

2. **The "song has a tempo but no click" rule is written twice** (`rehearsal_host.dart` and `rehearsal_member.dart` `_loadClick`)
   - **What this is:** Both sides skip the click with no builder or no tempo and set `clickFailed` when `RoomClickTrack.load` returns false.
   - **Problem:** Four identical lines; a change to when the banner shows must be made in both.
   - **Fix:** Move the rule into `RoomClickTrack` (for example a `failed` result next to `load`) when T27–T30 touch the click again.
   - **If we skip it:** Two small copies to keep in step.

Checked and not findings:
- A jump already queued when a newer state arrives does nothing: each loop run has a number, and `_jump` compares it before and after its engine calls.
- A loop that ends at the song end wraps: `positionAt` stays below the loop end, so the plan is never `Finished`, and the engine reaching the end sends no `finished` while a loop repeats.
- A loop past the loaded song (CTL-12) is dropped by the applier for the engine and by the member for the view; the decoder already refuses one end, `end ≤ start` and `start < 0`.
- At 30 min the idle check cancels the probe timer before anything else, so the room ends once.
- The T18 guard fails (the singer expires) when `verifyEnvelope` stops renewing `lastActivityAt`; checked by hand and reverted.

**Handoff to Phases 4–6:**
- `RehearsalHost` and `RehearsalMember` take an optional `clickBuilder`. `RoomRehearsals` passes none yet (T29), so in the app no phone loads the click and the metronome state only travels. The click stays at volume 0 until `RoomListening` sets it (T27).
- `RehearsalHostView.endedForInactivity` is the hook for T29's exit notice; nothing in presentation reacts to it yet. The singer reads `RehearsalMemberView.endReason`.
- `markLoopEnd` with no marked start fails with `room.no-loop-start` (not in the spec; the UI never offers it).
- `metronomeTrackId` moved to `lib/domain/audio/click_track_builder.dart` so the data layer can share it.
- Test pattern: timers on fake time use `testWidgets` with the object built inside the body (`playback_applier_test.dart` `loopTest`); objects built in `setUp` hang there.

**Flaky test seen (not this phase):** `rehearsal_member_test.dart` "10 s of silence … (REH-72)" failed 1 time in about 12 runs of that file; it passed on rerun.

Verdict: Ship (finding 1 applied).
Lean: -4 lines possible (finding 2).
Not checked: the loop jump and the click on real phones (no device in this run).

---

## Phase 4

**Range:** `e683457..HEAD` (T19–T21 + two fixes). Load assumed: one room, up to 8 phones; a handover happens a few times per rehearsal; every phone runs one mDNS scan while it returns.

**What this change does:** The new master's state machine seeds everyone who was in the room as `away` with their one-time key, so they return by proof in 2 min without a new approval. The controller hosts a room with a given id, code and generation, refuses pending requests with a reason, and derives, seals and opens the handover secrets per person. A singer told to expect a handover forgets the old master's address and returns only to a record of the expected generation or newer.

**mDNS same-name decision (Phase 2 handoff):** the old and the new master may announce the same room id at once, so nothing depends on their order.
- Test bus: one record per (room id, generation); the old master stopping removes only its own record. The lost event carries the generation of the record that left. That is what the nsd plugin does: `Discovery.remove` reports the record it found, TXT included.
- Real NSD: a handed-over room (generation > 0) also writes its id as TXT `r`. `discoveredRoomFrom` reads the id from `r` when present, so a record the system renamed (`room-1 (2)`) is still room `room-1`. Generation-0 rooms write no `r`, so the NET-01 test that pins `{m, v}` is unchanged.
- Return path: `expectHandover` skips the last address and takes only `available && g ≥ expected`; the old master's record and its lost event are skipped.
- Tests: `room_handover_host_test.dart` "stays on the Wi‑Fi after the old master stops announcing", `room_handover_singer_test.dart` "with the old and the new master on the Wi‑Fi, the return reaches only the newer generation" and "the old master leaving the Wi‑Fi first …", `nsd_room_discovery_test.dart` "a handed-over room keeps its id in TXT r even if renamed".

### Must fix

1. **A renamed new master stayed listed after the room ended** (`lib/infrastructure/network/nsd_room_discovery.dart` `discoveredRoomFrom`)
   - **What this is:** A lost mDNS event turns into "room X is gone".
   - **Problem:** The lost branch used the service name as the id. With T20's `r`, a renamed record is found as `room-1` but lost as `room-1 (2)`, so `room-1` stays on Entrar em sala after Pedro ends it, and tapping it fails.
   - **Fix:** The lost branch reads `r` and `g` from the TXT the plugin passes along.
   - **If we skip it:** A dead room on the list after every renamed handover.
   - **Applied:** `4679e71 fix(rehearsal-room-controls): lose a renamed handed-over room by its room id` (red first through `Discovery.add/remove`).

2. **The room vanished from Entrar em sala during the handover** (`lib/data/session/room_session_controller.dart` `discoverRooms`)
   - **What this is:** `discoverRooms` keeps the rooms by id and forwards found and lost events to the join screen.
   - **Problem:** Caio has Entrar em sala open. Marina passes to Pedro, Pedro announces room `r1` at generation 1, then Marina stops and her lost event (generation 0) removes `r1`. Caio no longer sees the room, and `requestJoin` answers `session.room-not-found` although Pedro hosts it.
   - **Fix:** A lost event older than the known record is dropped.
   - **If we skip it:** People joining during a handover must leave and reopen the screen.
   - **Applied:** `bfad888 fix(rehearsal-room-controls): keep a handed-over room listed when the old master leaves` (red first).

Checked and not findings:
- **Is the new master authenticated on return?** No. A device on the Wi‑Fi could announce the same room id with a higher `g` and relay the proof (active man-in-the-middle). This is not new: the X25519 handshake has always been unauthenticated, so the first join can be relayed the same way, and AD-017's address fallback already trusts any record with the room id. Closing it needs channel binding (the proof covering the handshake keys), which is a protocol decision for the security checklist (Phase 6 in CLAUDE.md), not this feature.
- `seedReturning` refuses a 9th person and an id already in the room. `createRoom` ignores those failures, but the offer decoder already caps people at 8.
- `handoverKey` reads the current session key, which the controller clears when the master's socket closes. T25 must derive the key when `MasterChanged` arrives, before any close.
- `refusePending` removes each connection from the maps before it sends the refusal, so a tick cannot close the socket mid-send.
- `expectHandover` takes an optional `roomId` (marked `SPEC_DEVIATION`): the old master's new joiner controller never joined.

**Handoff to Phases 5–8:**
- T23 must stop announcing only after `HandoverAccepted`. Order does not matter for discovery any more.
- T25: derive `handoverKey(nonce, newMaster)` inside the `MasterChanged` handler, then `expectHandover`, then the return loop.
- The join list in `JoinRoomNotifier._onRoom` (presentation) only sees what `discoverRooms` forwards, so it inherits finding 2's fix.
- T41 device script: check that two registrations of the same name coexist (Android renames, iOS conflicts) and that Entrar em sala keeps the room during a handover.

**REH-72 flaky test:** failed 1 time in 4 full runs this phase; passed 5 of 5 alone.

Verdict: Ship (findings 1 and 2 applied).
Not checked: mDNS name conflicts on real phones (no device in this run).

---

## Phase 5

**Range:** `3448157..HEAD` (T22–T26 + one fix and one test). Load assumed: one room, up to 8 phones; a handover happens a few times per rehearsal; during a handover each phone makes one return.

**What this change does:** The old master builds a sealed offer for the chosen person: the room, the next generation, the state in that person's clock, and every other connected person with a one-time key derived from a fresh 16-byte nonce. It locks its controls, waits up to 10 s for "accepted", then refuses pending requests, tells each person to return to the new master, stops hosting and reports the swap. The new master's host adopts the playing room with no engine call. Each singer returns with its one-time key while its audio keeps playing, and the old master becomes a singer in the same way.

### Must fix

1. **One frozen phone stopped the handover for everyone** (`lib/data/rehearsal_room/rehearsal_host.dart` `_completeHandover`)
   - **What this is:** After "accepted", the old master sends `MasterChanged` to each person, then stops hosting and fires `handovers`.
   - **Problem:** It sent to one person after the other and waited for each write to flush. Bia's phone froze with its socket open, so her send buffer is full and the write never finishes. Ana, told after Bia, never hears of Pedro. The old master never ends its room, stays locked, and the screen never swaps. Pedro already hosts, so the room is split.
   - **Fix:** All messages go out together, and the wait is bounded by the handover timeout.
   - **If we skip it:** One phone with bad Wi‑Fi during a handover strands the whole room.
   - **Applied:** `053efd6 fix(rehearsal-room-controls): tell everyone of the new master at once`. Red first: the test uses a transport whose writes to one connection never finish.

### Should fix

2. **"Without a song, anyone connected can receive" had no test** (`rehearsal_host.dart` `canReceiveMaster`)
   - **What this is:** CTL-31 lists ready people, or every connected person when the room has no song.
   - **Problem:** Dropping `_song == null ||` left every test green, and the sheet would then be empty in a room with no song ("Ninguém pode receber agora").
   - **Fix:** A test with Caio still loading, then the song cleared. Checked by hand that it fails without the rule.
   - **Applied:** `fc1f656 test(rehearsal-room-controls): guard that anyone connected can take a room with no song`.

Fixed inside T25 (red first, same commit `d99faae`): after a refused return attempt, the controller kept the refusing host's address. A stale record of the room that still listened then kept the singer away from the new master for 2 min. The address is now trusted again only after a successful return.

### Nice to have

3. **The offer state is unshifted when the new master never answered a probe** (`rehearsal_host.dart` `handOver`)
   - **What this is:** The state goes in the new master's clock, shifted by that person's clock offset.
   - **Problem:** With no clock sample yet (every probe missed), the offset is 0. If Pedro's clock is 3 s ahead, his loop jumps 3 s away from everyone else's until the next start or pause.
   - **Fix:** Count a person as able to receive only once it has a clock sample, if the design owner agrees (CTL-31 does not say).
   - **If we skip it:** A rare drift right after a handover on a bad connection.

Checked and not findings:
- **Keys and authority:** the offer opens only with the old and new master's session key; a tampered offer, or one opened by another person, fails (`room_handover_test.dart`). One-time keys never travel in clear: each person derives its own from the nonce in its `MasterChanged`, and the old master's key is random. `MasterChanged`, offers and cancels are read only from the master's authenticated channel. A `MasterChanged` forged on the Wi‑Fi (bad HMAC) changes nothing (`rehearsal_member_handover_test.dart`). Answers from anyone but the chosen person neither complete nor cancel a handover (`rehearsal_host_handover_test.dart`).
- The nonce and key lengths are read from `HandoverSecrets` by the codec and by `RoomHandover`, so a `MasterChanged` always decodes (Phase 2 handoff).
- Same revision on both sides: the returning singer answers the same manifest with Ready, the new master's state has the same revision, and the member skips `realign` after a master change, so no engine call (tests in the adopt and handover files).
- `_lost` and the silence watchdog are off while changing master. The status stays "Sincronizado", and the old master closing its sockets does not start a second return.
- `end()` (Encerrar) still sends `RoomEnded` one person at a time, so a frozen phone can delay it the same way. That is not new in this phase, but it is the same pattern as finding 1.

**Handoff to Phase 6 (T29):**
- On the old master, dispose `RehearsalHost` (its applier still repeats the loop) and then build `RehearsalMember.adopt` in the same synchronous step. The design risk "double or missed loop jump across the swap" depends on it.
- On the new master, answer `handoverOffers` by creating the host controller (`createRoom` with the offer's id, code, generation and `returning` = people + former master) and `RehearsalHost.adopt`. Then call `answerHandover(accepted: true)` and dispose the old member, which otherwise starts a return of its own when the old master closes. On `handoverCancels`, close the new host.
- `handOver(to, myName:, myNaipe:)` needs the master's name and naipe from presentation (`ActiveRoom.masterName`, `RoomListening`).
- `RehearsalMemberView.masterName` and `masterChanges` drive "Pedro agora é o Mestre." and the singer caption.

**REH-72 flaky test:** no failure in the 3 full runs of this phase.

Verdict: Ship (findings 1 and 2 applied).
Not checked: the handover on real phones (mDNS rediscovery time, clock offsets). No device in this run.

---

## Phase 6

**Range:** `80db054..HEAD` (T27–T33, one fix before T29 and one review fix). Load assumed: one room, up to 8 phones; a handover happens a few times per rehearsal; the views change a few times per second while playing.

**What this change does:** The room's listening (naipe, mix, silence and now the click volume and M) lives on `ActiveRoom`, so it survives a screen rebuild and the role swap. `ActiveRoomNotifier` gives every phone the click builder, swaps the roles on "Passar mestre" (old master: host disposed and member adopted in one step; new master: same room id, code and next generation, host adopted, then "accepted"), sets "Você agora é o Mestre." / "Pedro agora é o Mestre.", and releases a room that closed for inactivity with "A sala fechou depois de 30 min sem atividade.". The master and singer notifiers expose the loop button and caption, the metronome button, toasts and click row, the idle banner with "Manter aberta", who can take the room, the handover lock and its failure toast; the lock screen follows the role.

Fixed before T29 (red first, `00fdcd5`): CTL-31 lets anyone connected take a room with no song, but `RehearsalHost.adopt` and `RehearsalMember.adopt` required a song. The new master could not keep the room's revisions (its next song would be dropped by the returning people as an old one) and the old master could not stay as a singer. Both now take a null song.

### Must fix

1. **The singer heard "O Mestre encerrou a sala." when the room closed for inactivity** (`lib/presentation/providers/singer_room_notifier.dart` `_onView`, `lib/presentation/screens/room_singer/singer_room_screen.dart` `_onRoomChange`)
   - **What this is:** When the room ends, the singer gets a toast and the Biblioteca shows a notice.
   - **Problem:** `ActiveRoomNotifier` set the inactivity text, then the singer screen, reacting to the same view, wrote "O Mestre encerrou a sala." over it. Ana, idle for 30 min, was told the master ended the room (CTL-29 says everyone sees the inactivity text).
   - **Fix:** `SingerRoomState.endedForInactivity` and `endedText`; the toast and the screen use it.
   - **If we skip it:** Every singer is told the wrong reason.
   - **Applied:** `60c4943 fix(rehearsal-room-controls): tell the singer the room closed for inactivity` (red first in the notifier and the screen test).

### Should fix (not applied: no deterministic red test in this phase)

2. **A singer still loading when the room ends throws an unhandled error** (`lib/data/rehearsal_room/rehearsal_member.dart` `_receive` → `_send`)
   - **What this is:** While the song downloads, the singer asks the master for each track.
   - **Problem:** If the room ends (Encerrar, idle close or a handover) in the middle, the next request is written to a socket the master already closed. `TcpSessionTransport.send` throws `SocketException` (errno 10053 on Windows) and nothing catches it, so it surfaces as an uncaught async error. Seen once in the full gate through the CTL-29 test, which then waited for the song (`d55b14c`).
   - **Fix:** Catch the send failure in `RehearsalMember._send` (or in the transport) and treat it as the connection being gone.
   - **If we skip it:** An error report or a debug-mode crash each time a room ends while someone is still loading.

### Nice to have

3. **An "accepted" that crosses the old master's 10 s timeout splits the room** (`lib/presentation/providers/active_room_notifier.dart` `_takeOver`)
   - **What this is:** Pedro hosts the room, answers "accepted" and drops his old member in one step (so only one applier repeats the loop).
   - **Problem:** If Pedro's answer leaves at 9.99 s and Marina's timeout fires first, Marina keeps the room and sends a cancel, but Pedro no longer listens for it: he hosts an empty copy of the room with the same code, while everyone stays with Marina.
   - **Fix:** Keep listening for a cancel on the old controller after the answer, until Marina closes the connection, and drop the new host if one comes.
   - **If we skip it:** A rare split room when creating the room takes almost 10 s; Pedro must leave and join again.

Checked and not findings:
- Shared engine: on both sides the old rehearsal is disposed and the adopted one built with no `await` in between, so only one applier repeats the loop. The handover test checks no `pause` and no `load` on either engine.
- `ActiveRoomNotifier` disposes the old host controller after `endRoom`, and the new master disposes its old controller after the answer is sent. `RoomSessionController.dispose` does not close the socket, so Marina still reads "accepted" before her `endRoom` closes it.
- Idle close: the room is released only when the controller's snapshot says ended **and** the host ended for inactivity, so the `RoomEnded` sends finish first; "Encerrar" and the handover's own `endRoom` do not trigger it.
- The click volume is set only for a song with a tempo (the click exists only then), so the existing voice-only volume maps are unchanged.
- `ActiveRoomNotifier` and the singer screen both set the same inactivity notice for the singer; the text is the same, so order does not matter.

**Existing test files whose setup changed (no `expect` changed):** `test/data/rehearsal_room/rehearsal_member_handover_test.dart` (an unneeded `!` after the adopt fix), `test/presentation/screens/room_master/master_room_screen_test.dart` and `test/presentation/screens/room_singer/singer_room_screen_test.dart` (the fake notifiers implement the new methods).

**Handoff to Phases 7–8:**
- T36: after a successful handover `MasterRoomNotifier` goes out of the room (`inRoom: false`), so today the old master's screen goes to the Biblioteca. It must go to the singer screen instead (`activeRoomProvider` role is member, same room id) and show `roomRoleNoticeProvider`.
- T37: `SingerRoomState.goToMaster` is the signal to open the master room; read and clear `roomRoleNoticeProvider` there ("Você agora é o Mestre."). Use `endedText` for the toast (the screen already uses it for the Biblioteca).
- New notifier API: master `loop` (`MasterLoopControl`), `loopAction()`, `loopRefused`/`loopRefusedText`, `metronomeLabel/On/Enabled/BlockedReason`, `toggleMetronome()`, `showClickRow`, `setClickVolume`, `toggleClickMuted`, `clickFailedText`, `closingSoonText`, `keepOpen()`, `passMasterCandidates`, `passMasterEmptyText`, `canPassMaster`, `handingOver`/`handingOverText`, `passMasterTo(id)`. Singer: `loopStartMs/EndMs`, `loopCaption`, `showClickRow`, `clickFailedText`, `setClickVolume`, `toggleClickMuted`, `goToMaster`, `endedText`.
- Strings are pt-BR literals in the notifiers, like the rest of the app (there is no localization file yet).

**Flaky tests:** REH-72 did not fail in the 6 full runs of this phase (last: 1763 passed). Another pre-existing `rehearsal_member_test.dart` test failed once in the full suite ("5 s without a message … Conexão fraca", REH-40/41) with a Windows file lock on rename (`PathAccessException`, errno 32 in `ChunkedFileReceiver.receiveTrack`), and REH-66 failed once in 9 runs of that file alone; both passed on rerun. Neither touches Phase 6 code.

Verdict: Ship (finding 1 applied; finding 2 left for a stabilization task).
Not checked: the swap on real phones (mDNS rediscovery time, lock screen after a swap). No device in this run.

## Phase 7

**Range:** `a578d8b..5342c6d` (T34–T38). Load assumed: one room, up to 8 phones; the screens rebuild on discrete state changes, and only the summary, the bars and the lyrics follow the position.

**What this change does:** The Sala do Mestre gets the controls row (`MasterRoomControls`: loop with its three labels, "Metrônomo ♩ 72" with the BPM in Geist Mono and read as on/off), the loop section on a read-only `PlaybackProgress` while the loop is on, "Trecho recusado", the "Metrônomo" row in the master's panel, "Metrônomo desligado", the 25 min warning with a tonal "Manter aberta", and "Passar mestre" at the top of "Pessoas" (`PassMasterSheet` → `ConfirmSheet`). While passing, every control is off with "Passando o mestre para Pedro…". After a handover the old master opens the Tela do Cantor and the new master the Sala do Mestre; each screen shows `roomRoleNoticeProvider` once and clears it. The Tela do Cantor shows the loop section and "Repetindo trecho 0:41–1:12 · Mestre: Marina", the "Metrônomo" row only while the room metronome is on, and the click failure. Entrar em sala maps `session.master-changed` to "A sala mudou de Mestre" / "Peça para entrar de novo." with "Pedir para entrar de novo".

Fixed inside the tasks (red first): `TonalButton` had a fixed 44 dp height, so "Marcar início do loop" at 130 % in half of 360 dp spilled out of the pill. It now grows (`9c4fa08`). The `PlaybackProgress` caption times were not in Geist Mono (CTL-08) (`47a3bea`).

Decisions:
- The master's `PlaybackProgress` shows only while the loop is on. UI_SPEC §6.9 has no bar, and the header already says "Tocando · 0:52 de 2:58".
- `InlineBanner.message` is optional, for the title-only warning.

### Should fix (not applied: needs the user)

1. **The `InlineBanner` action is a 21 dp touch target** (`lib/presentation/widgets/inline_banner.dart`, action `InkWell`)
   - **What this is:** The text action inside a banner, for example "Tentar de novo" (Tela do Cantor, load failed), "Alinhar faixas" (Editor de letra), "Escolher outra sala" and "Pedir para entrar de novo" (Entrar em sala).
   - **Problem:** The tap area is only the text line, 21 dp tall, under the 44 dp minimum (AGENTS.md §3). Seen while adding "Manter aberta", which now uses a `TonalButton` instead.
   - **Fix:** Give the action a 44 × 44 dp minimum (`ConstrainedBox` + `Align`). It was written red first and then reverted. The taller banner makes the existing `test/presentation/screens/lyrics_editor/lyrics_editor_screen_test.dart:327-328` tap "Acrescentar linha" right after `ensureVisible` without a pump, so the tap lands on the old position and the test fails. The fix needs `await tester.pump()` after `ensureVisible` there. That is a step change in an existing test, which needs the user's OK.
   - **If we skip it:** Banner actions stay hard to hit, mostly with a large font.

### Nice to have

2. **The two control pills can have different heights** (`lib/presentation/widgets/master_room_controls.dart` `Row`)
   - **What this is:** Loop and metronome side by side.
   - **Problem:** At 360 dp and 130 %, "Marcar início do loop" wraps to two lines and "Metrônomo ♩ 72" stays on one, so the pills differ in height.
   - **Fix:** `IntrinsicHeight` around the row with `CrossAxisAlignment.stretch`.
   - **If we skip it:** A small visual mismatch at large fonts.
3. **`RoomListeningPanel` click callbacks default to no-ops** (`master_room_screen.dart` `onClickVolume ?? (_) {}`)
   - **What this is:** The panel's "Metrônomo" row.
   - **Problem:** Both callers always pass them, so the defaults are dead code.
   - **Fix:** Make them required together with `showClickRow`.
   - **If we skip it:** Two unused fallbacks.

Checked and not findings:
- After a handover `MasterRoomNotifier` leaves because the controller changed; by then `activeRoomProvider` is already the member room, so `_onLeft` reads the new role. "Encerrar" and the idle close leave no active room and still go to the Biblioteca (the existing tests pass unchanged).
- `ActiveRoomNotifier` sets the role notice in the same synchronous step as the swap, so the screen that opens reads it in its first post-frame callback.
- "Pedir para entrar de novo" runs `retry()`, which looks the room up again by id in the current discovery list. After a handover that is the new master's record (same room id, same code).
- The `PassMasterSheet` list is a snapshot: a person who leaves before the confirmation makes `handOver` fail with "Não deu para passar o mestre." (CTL-39).

**Existing test files whose setup changed (no `expect` changed):** `test/presentation/screens/room_master/master_room_screen_test.dart` (view/state helpers take the new fields, a `room-member` route, the fake active room is kept), `test/presentation/screens/room_singer/singer_room_screen_test.dart` (state helper fields, a `room-host` route), `test/fixtures/room_fakes.dart` (`FakeActiveRoomNotifier.swapTo`). New test cases were added to `buttons_test.dart`, `inline_banner_test.dart`, `playback_progress_test.dart` and `room_entry_rules_test.dart`; none of their existing cases changed.

**Not applied (needs the user):** UI_SPEC §6.10b says "e loops" returns to the no-network sentence with this feature. Changing `SingerRoomState.offlineBody` would change the existing expects at `test/presentation/providers/singer_room_notifier_test.dart:89` and `test/presentation/screens/room_singer/singer_room_screen_test.dart:349`.

**Flaky tests:** `test/presentation/providers/active_room_handover_test.dart` "passing the master swaps the roles…" failed once in a full `test/presentation` run (no assertion output captured) and passed 3/3 alone. The Phase 7 build gate passed (1810).

Verdict: Ship (no Must fix; finding 1 waits for the user).
Not checked: the screens on real phones (no device in this run).

## Phase 8

**Range:** `6cf48ec..7bc16eb` (T39–T41). Test code, one fixture and docs; no app code changed.

**What this change does:** Two E2E flows on real controllers over loopback TCP, with in-memory discovery, recording engines and one test clock. `rehearsal_room_controls_flow_test.dart` covers Marina and Ana: loop 0:10–0:20, three repetitions at identical instants on both engines with no room message, "Desligar loop" going on from the room position, the metronome reaching both at one `playAt`, a click volume that stays on its phone, and the warning at 25 min and the close at 30 min. `master_handover_flow_test.dart` covers Marina, Pedro, Ana and Bia: the handover while looping, Ana returning without a request, no stop and no reload, the next jump on its instant, Bia refused with `masterChanged`, a forged offer ignored, and Pedro pausing everyone including Marina. The `room_phones.dart` fixture passes a click builder, and the host and member adopted after a handover read the test clock. UI_SPEC §6.8/§6.9/§6.10/§6.10b and the device script `docs/device-test-rehearsal-room-controls.md` describe what was built.

Artifacts (from the build gate run and two extra runs, all identical):
- `[controls-e2e] three repetitions: Marina starts the section at (…22500, …33000, …43500), Ana at (…22500, …33000, …43500); Ana received 0 room messages meanwhile`
- `[controls-e2e] "Desligar loop": Marina [pause, seekAllTo:11300, playAt:…44800], Ana [pause, seekAllTo:11300, playAt:…44800]`
- `[controls-e2e] metronome on: playAt Marina …46800, Ana …46800`; click 30 % on Ana, 100 % on Marina; 25 min warning; 30 min close with the inactivity text on both
- `[handover-e2e] during the swap: Marina [], Pedro [], Ana [] (no pause, no reload)`; next jump `[…33000]` on all three; Bia `masterChanged`; forged offer: Pedro still hosts; Pedro pauses: `[pause, seekAllTo:12000]` on all three

Decisions:
- The flows drive the notifiers the screens use (`MasterRoomNotifier`, `SingerRoomNotifier`), not a widget tree. The loop jumps are real `Timer`s armed from the test clock, and a widget test's fake timers would never fire them. The screens are covered by the Phase 7 widget tests.
- In the loop part the clock ticks with real time (each repetition is a real 10.5 s wait, about 22 s per run). Before comparing instants exactly, the test stops the clock and lets a few probe rounds pass, because the master shifts each singer's state by a probe offset that can be 1 ms off while the clock ticks.

### Nice to have

1. **The fixture copies `RoomRehearsals.adoptHost` / `adoptMember`** (`test/fixtures/room_phones.dart` `_ClockedRehearsals`)
   - **What this is:** The clocked phones need the adopted host and member on the test clock.
   - **Problem:** The two overrides repeat the bodies in `active_room_notifier.dart`. If an argument is added there, the fixture's handover misses it and the E2E tests a slightly different app.
   - **Fix:** Give `RoomRehearsals` an optional `nowMs` and drop the four overrides in the fixture.
   - **If we skip it:** A later change to adoption has to be made twice.

Checked and not findings:
- `_stops` counts a `pause` only when it is not followed by `seekAllTo:<loop start>` and `playAt`, so a loop jump that lands during a slow handover does not fail the test, and a real stop still does.
- The handover E2E keeps the clock frozen, so every jump instant comes from the room state alone; the adopted host's and member's timers wait the real remainder (about 10 s), within the 20 s `until`.
- `pendingOnPedro` subscribes after the swap returns; Ana's return arrives later (the `until` waits for it), so a pending-approval snapshot for her would be seen.

**Existing test files whose setup changed (no `expect` changed):** `test/fixtures/room_phones.dart` (optional `clickBuilder`, clocked `adoptHost` / `adoptMember`).

**Not applied (needs the user):** the "e loops" sentence in §6.10b (see Phase 7). UI_SPEC now marks it pending.

**Flaky tests:** `test/data/rehearsal_room/rehearsal_member_adopt_test.dart` "the same song data from the new master answers ready…" failed once in a full run ("no ReadyMessage #1", the 5 s `until`) and passed 3/3 alone. Together with Phase 7's `active_room_handover_test.dart` failure, that makes two Phase 6 loopback tests seen failing under full-suite load. Neither touches Phase 8 code. The known REH-72, REH-40/41 and REH-66 did not fail in this batch's runs. Build gate: 1812 passed.

Verdict: Ship.
Lean: -60 lines possible (finding 1).
Not checked: the device script (no phones in this run); feature-level Verifier not dispatched (batch worker, no sub-agents).

## Bug round

Run before the Verifier, approved by the user. Each app fix is red first and carries its regression test in the same commit. Flaky tests were looped with a scratch harness (`group('run$i', t.main)` × N, filtered with `--plain-name`, not committed).

Build gate after the fixes: analyze, format, `flutter test` (1817 passed, 0 failed, no flaky failure in that run), `check_layers` OK.

1. **REH-72 "10 s of silence…" (`rehearsal_member_test.dart`) — race in the test only; proposed diff awaits approval.**
   - **Root cause:** the test stalls the proxy right after Ana's row turns ready on the master. The state the master sends in answer to her `Ready` can still be on its way past the proxy. It reaches Ana after the stall, while the clock already reads `silentFrom + 9999`, so her last-heard time moves to that instant: she never sees 10 s of silence, and "weak" never comes. The app is right to count a message it really received.
   - **Evidence:** baseline 5/100 and 1/100 runs failed. A diagnostic copy logged the messages Ana received after the stall: the one failing run had `[RoomPlaybackStateMessage]`, and the 99 passing runs had `[]`. With the diff below: 0/300.
   - **Proposed diff** (`test/data/rehearsal_room/rehearsal_member_test.dart`, REH-72 test, no `expect` touched). The wait goes before `member.view.listen`; placed after it, the late state's view adds a `synced` entry to `seen` (tried: 26/300 failures).
     ```diff
          'and returns (REH-72)', () async {
            await readyInRoom();
     +      await until(() => member.current.state != null,
     +          reason: 'the state answering her ready never arrived');
            final seen = <MemberConnection>[];
     ```
2. **"Encerrar" with a frozen phone — app.** `RehearsalHost.end()` awaited each `RoomEnded` write in turn, so a phone with a full send buffer held everyone after it and the end itself. The sends now go out together, bounded by the handover timeout, as in `053efd6`. Test: `rehearsal_host_end_stall_test.dart` (the stalling transport from `053efd6`; Bia stalled, Ana joined after her, red: "no RoomEndedMessage #1"). Commit `fe9da98`.
3. **Room ends during the singer's download — app.** `RehearsalMember._send` passed through the transport's `SocketException` (errno 10053) for a write to a socket the master had closed, and nothing awaited it (`_onManifest` is unawaited). `_send` now takes a failed write as the connection being gone; the close or `RoomEnded` decides what happens next. Test: `rehearsal_member_closed_send_test.dart` (the singer's transport fails every write once the "master closed" flag is set, the song data arrives, then `end()`). Red with the same stack as the Phase 6 finding. Commit `6c44beb`.
4. **Split room on a late "accepted" — not fixed; needs a decision.** The design settles one half: "a late accept from P gets a cancel, and P drops its new host". The old master already sends `HandoverCancelled` on the timeout and on a late accept (`_cancelHandover`, `_onHandoverAnswer`). The missing half is on P: `ActiveRoomNotifier._takeOver` stops listening for cancels when `createRoom` returns and disposes the old member right after answering. The design does not say what P becomes after it drops its host, and the old member is gone by then (disposed on purpose, so only one applier repeats the loop). Options:
   - **A.** After answering, P keeps reading `HandoverCancelled` on the old controller until the old master closes it. On a cancel, P ends its host, releases the room and goes to the Biblioteca with a notice; P has to ask to join again. Small change, but it needs a new notice text.
   - **B.** As A, but P stays Marina's singer. It needs a new way to rebuild a member on the old, still connected, controller with the song already loaded, and the old master would have to send P the state again (it never saw P leave). This is new behaviour in two layers.
   - **C.** P swaps only after the old master confirms (its close of the old connection, or a new message). This is a protocol change, and the handover takes longer.
   The rule "P drops its own copy when nothing confirms within a deadline" is not in the design either.
5. **REH-40/41 (`PathAccessException`, errno 32 on rename) — app.** The sender resends a chunk whose ack came late (the member tests use a 200 ms ack timeout). The receiver dropped only resends of chunks already written. A resend of a chunk whose first write was still running started a second write. The first write finished the track, and the `.partial` was hashed and renamed while the second write still had it open. A chunk being written is now dropped like one already written. Test: `chunked_file_receiver_test` "a resent chunk still being written does not keep the file open when the track completes" (red with the same errno 32 on rename). Commit `3b92342`. REH-40/41 looped after the fix: 0/100.
6. **REH-66 — app.** Reproduced 3/100 alone: `PathNotFoundException` (errno 2) and `PathAccessException` (errno 5) from the receiver's cancel clean-up. Two chunk writes still running at the cancel both clean the `.partial` up when they finish. Both saw the file, the first deleted it, and the second delete threw as an uncaught error. The clean-up now treats a file already gone as done. Test: `chunked_file_receiver_test` "two chunk writes running at cancel both leave without an error" (red 20/20). Commit `c7d07a1`. REH-66 looped after both receiver fixes: 0/100.
7. **`active_room_handover_test` "passing the master swaps the roles…" — app.** Reproduced 1/1 in a `test/presentation` run ("condition not reached"); 0/100 alone and 0/40 with every core busy. A playing state waits for the first clock probe to answer or miss. When that probe had already missed before the start, the host kept waiting for the next periodic probe. That is up to 3 s with the defaults (the singer starts outside the 2 s lead) and an hour in this test, whose phones use a 1 h interval and a 200 ms probe timeout. A copy with a 1 ms probe timeout failed 3/3 on "Pedro never got the playing state", the only default-reason `until` it can be. The state now waits only for a probe still in flight. Test: `rehearsal_host_test` "a singer whose first probe already went unanswered gets the start at once, unshifted" (red). Commit `85e8118`. The 1 ms copy then passed 3/3, and `test/presentation` + `test/e2e` passed (904).
8. **`rehearsal_member_adopt_test` "the same song data from the new master…" — race in the app; not fixed, needs a decision (AD-017).** 0/100 alone. A copy with a 20 ms attempt timeout (the test uses 300 ms) failed 2/20 with the same "no ReadyMessage #1". There, Pedro's view of Marina went `approved → disconnected`. The mechanism: Pedro accepts her proof (`acceptRejoin` → `approved`, the previous key cleared), and Marina's attempt times out before the handshake ends and closes the socket. `disconnect` makes an `approved` person `disconnected`, so every later attempt is refused. During a handover that means 2 min of refusals and then "Não deu para voltar à sala."; on a normal return, `rejoinFailed` at once. The same path affects a real Wi‑Fi drop in the middle of a return. Options:
   - **A.** Master side: a person whose return drops before the handshake ends goes back to `away` with the same key and the original away time. This amends AD-017 ("a key is never reused across connections"); each proof still uses a fresh nonce, so it cannot be replayed.
   - **B.** Singer side: once the master has answered the proof, the attempt timeout no longer drops the connection; it waits for the handshake or a close. AD-017 is unchanged, but a real drop mid-handshake still locks the person out, and this needs a second bound.
   No test change is proposed: the test is right to expect the return to work.

### Bug round, second pass (user decisions)

The user approved the REH-72 diff, option B for #4 and the singer-side option for #8, plus two Phase 7 leftovers.

- **#1 REH-72:** the proposed 2-line wait is in `56e07cd` (test-only, approved; no `expect` changed).
- **#4 late "accepted" — fixed (`65c1161`).** After answering, the new master keeps reading `HandoverCancelled` on the old connection until the old master closes it, which confirms the swap. On a cancel, or no close within `RoomRehearsals.handoverConfirmTimeout` (25 s: the old master's handover timeout plus its bounded `MasterChanged` sends, plus a margin), it closes its copy of the room and returns to the old master as a singer. The return uses the AD-017 path with its previous key, through `RehearsalMember.resume` on the old controller. The song stays loaded, the engine is not touched, the naipe and mix (`RoomListening`) are kept, and no notice is set. The old master shows "Não deu para passar o mestre." and stays master. It already held the person as `away` (its socket closes when the return starts), so the state machine needed no change. Tests in `active_room_handover_test.dart`, group "an "accepted" that comes too late (CTL-39)": a cancel after the answer, and no confirmation before the deadline. Both hold Pedro's writes on a test transport. Red check: without the confirmation wait both fail with "Pedro kept hosting his copy of the room". After the fix: 0/40 looped. `design.md` error-handling row updated. Setup only: `room_phones.dart` takes `handoverTimeout` / `handoverConfirmTimeout`.
- **#8 half-done return — fixed on the singer side (`a597ec2`), AD-017 unchanged.** Once the singer has sent its proof, the attempt no longer stops at the first limit. It waits up to the master's own handshake TTL (`RoomSessionStateMachine.handshakeTtl`, 10 s), the time the master gives a handshake anyway. The extension starts when the proof is sent, not when the master's handshake reaches the singer: the master can accept the proof while its answer is still in transit, and that window is the race. Test: `room_rejoin_slow_handshake_test.dart` (the new master's handshake keys take 400 ms, the attempt limit is 200 ms; red: `session.rejoin-timeout`). The 20 ms-timeout copy of the adopt test went from 2/20 failures to 0/40.
  - **Residual risk:** a real network drop after the proof and before the handshake ends still makes the master mark the person `disconnected`. Every later attempt is then refused: 2 min of attempts and "Não deu para voltar à sala." after a handover, or `rejoinFailed` at once on a normal return. The person has to ask to join again. Closing that needs the master-side option, which amends AD-017.
- **InlineBanner action 44 dp (Phase 7 Should fix 1, `15c524f`).** The action grows to 44 × 44 with the text on the left. Red first in `inline_banner_test` (21 dp). The approved `await tester.pump()` was added between `ensureVisible` and `tap` in `lyrics_editor_screen_test.dart` (the test at lines 327–329); no `expect` changed. COMPONENTS.md names the touch area.
- **Offline singer text (`8149bc3`).** "A faixa já está no aparelho. Pausas e loops do Mestre chegam quando a rede voltar." The two approved expects were updated: `singer_room_notifier_test.dart:89`, and `singer_room_screen_test.dart` at line 367 (the brief said 349; it is the same offline-card expect). The UI_SPEC §6.10b pending note was removed and `docs/device-test-rehearsal-room.md` updated.

Build gate after the second pass: analyze, format, `flutter test` (1821 passed, 0 failed, no flaky failure in that run), `check_layers` OK.
