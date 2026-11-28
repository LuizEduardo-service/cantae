# rehearsal-room — Ponytail reviews

Método: `ponytail-review` (correto → seguro → carga → testado → rápido → enxuto). O plugin está instalado, mas não registrado nesta sessão; o método foi lido de `~/.claude/plugins/cache/ponytail/ponytail/5.3.3/skills/ponytail-review/SKILL.md`. Carga esperada: até 9 aparelhos numa sala local, um processo por aparelho.

---

## Fases 1 e 2 — domínio (`896c037..d99e449`)

**What this change does:** Adds the pure rules of the rehearsal room: the room playback state and the master's transitions, the plan that tells each device what its engine must do, the clock and connection-quality rules, the song manifest and its validation, which tracks a singer still needs, how a received song is kept, the per-device mix and the reconnect pace. No I/O; about 560 lines of code and 1330 of tests.

**Must fix**

1. **A late pause held the room past the song end** (`lib/domain/rehearsal_room/room_playback_authority.dart` `pause`)
   - **What this is:** `pause` stores the position the room reached at the tap.
   - **Problem:** It did not know the song length and used a `1 << 52` cap. A pause tapped at 3:01 of a 2:58 song, before the end is processed, held the room at 3:01.
   - **Fix:** `pause(nowMs, {required durationMs})` clamps with the real length; the artificial cap is gone.
   - **Status:** fixed in `1bc1559`, regression test first.

2. **A manifest with a repeated track id passed** (`lib/domain/rehearsal_room/room_song_manifest.dart` `validate`)
   - **What this is:** `validate` is the gate for song data that comes from the network.
   - **Problem:** Two tracks with id `t1` passed. The local path map is keyed by track id, so one track overwrites the other and the engine loads only one.
   - **Fix:** refuse repeated track ids.
   - **Status:** fixed in `8f315ba`, regression test first.

**Carried to later tasks (no code here)**

- T16: decoding the manifest must not build a `LyricLine` with empty text or a negative onset (its constructor asserts); refuse the message instead.
- T17: plan only after the song is loaded; with an unknown duration (0) `PlaybackAlignment` says `Finished`.
- T18: `ManifestPlanner.toSong` gives custom naipes the name key as id; `ReceivedSongStore` must match the device's existing custom naipe by name key before saving.
- T22: two tracks may share a hash (requested once); the path map must cover every track id with that hash.

Verdict: fixed 1 and 2. Ship.
Lean: nothing to delete.
Not checked: behaviour against a real engine (phase 4+).

---

## Fases 3 e 4 — sessão e protocolo (`1147e6f..2dc0888`)

**What this change does:** A dropped singer now keeps its slot and key for 2 min (`away`) and can return by proving the previous key, then a fresh handshake. The Phase 4 playback commands are gone. The room now speaks the new message set (manifest, track request, ready, naipe, room state, clock probes, ended, leave), decoded without exceptions. `PlaybackApplier` maps the room state to the engine, and `ReceivedSongStore` keeps the received song. About 1000 lines added, 770 removed.

**Must fix**

1. **A Wi‑Fi drop without a close blocked the return** (`room_session_state_machine.dart` `beginRejoin`/`acceptRejoin`, `room_session_controller.dart` `_checkRejoinProof`)
   - **What this is:** the master accepts a return only from a participant it marked `away`.
   - **Problem:** when a phone loses Wi‑Fi, the master's TCP socket often gets no close and stays half-open. The master still saw the singer `connected` and refused the return until it noticed the drop, which can take minutes.
   - **Fix:** a return that proves the **current** key is also accepted. The stale socket leaves the maps before it closes, so its close does not mark the device `away`. User approved; T11 test at line 132 updated; AD-017 amended.
   - **Status:** fixed in `bfaee53`, regression tests first (state machine + loopback with a half-open connection).

**Should fix (carried to T23/T24, user approved as REH-72)**

2. **The singer never notices a silent drop either** (`RehearsalMember`, not written yet)
   - **Problem:** without a close, the singer would stay on "Conexão fraca" forever and never start the return.
   - **Fix:** after 10 s with nothing from the master (5 missed probes), the singer closes the connection itself and takes the REH-45/46 path.

**Carried to later tasks**

- T22: `PlaybackApplier` ignores revisions ≤ the last one applied, so it must be one per room (a new room counts from 0).
- T19–T24: `TcpSessionTransport.destroy()` does not emit `closedConnections` on the side that calls it; tests that need both sides to see a drop use the cutting proxy in `room_rejoin_singer_test.dart`.
- T20: probe ids must be non-negative numbers (decode refuses anything outside 0..2^53).

**Checked and fine:** proof compared in constant time; nonce from `Random.secure` by default; new key and sequence counters reset on every return; a wrong proof leaves the participant `away` (the real device can still return); `tryDecode` validates lyric lines before building them; voluntary leave forgets the room and key.

Verdict: fixed 1; 2 goes into T23/T24. Ship.
Lean: nothing to delete; T15 already removed ~770 lines.
Not checked: a real Wi‑Fi drop on devices (device script, T38).

---

## Fases 5 e 6 — orquestração do Mestre e do Cantor (`99eab53..abf0ce2`)

**What this change does:** `RehearsalHost` runs the master's side: it hashes and loads the song, sends the song data to each person, answers track requests one by one, follows who is ready, plays and pauses the room for everyone in each person's clock, probes every connection every 2 s and ends the room. `RehearsalMember` runs the singer's side: it requests only the missing tracks, keeps and loads the song, follows the room state, shows weak after 5 s of silence and, after 10 s or a closed socket, keeps the audio going while it tries to return for 2 min. About 1100 lines of code, 1600 of tests. The batch also fixed the receiver writing after a cancel (`93832c5`).

**Must fix**

1. **A singer ready before the first probe played off by the whole clock difference** (`rehearsal_host.dart` `_onParticipant`, `ReadyMessage`)
   - **What this is:** the master shifts the room state into each singer's clock with the offset measured by the probes.
   - **Problem:** the first periodic probe left up to 2 s after the connection. A singer who already had the song got ready first and received the playing state with offset 0. With phones 300 ms apart she played 300 ms off until the next state change, possibly the whole song.
   - **Fix:** probe as soon as a person connects; hold a playing state until the first sample arrives, or send it unshifted if that probe misses.
   - **Status:** fixed in `4573d73`, regression test first (Ana 7 s ahead, no periodic probe).

2. **A cancelled reception left a `.partial` behind** (`chunked_file_receiver.dart` chunk handler)
   - **What this is:** on a song change the singer cancels its receptions and deletes their `.partial` files (REH-66).
   - **Problem:** a chunk write already running at the cancel finished after the delete, and the default writer created the file again. It showed up as a flaky "partial kept" failure in `rehearsal_member_test` (1 run in 3).
   - **Fix:** the receiver deletes the `.partial` itself after a write that finishes once cancelled. Same listener now decodes with `tryDecode`, so a malformed payload cannot throw there.
   - **Status:** fixed in `f2d019a`, regression test first with a held writer; the member test then passed 6 of 6.

**Accepted shortcut (not fixed)**

- A track send already in flight when the master changes song cannot be cancelled by `ChunkedFileSender`. After fix 2 the singer stops acknowledging, so the send gives up after its ACK retries (5 × 2 s): the new song reaches that person up to ~10 s later. Fixing it means a cancel path through the sender, which the feature does not need yet.

**Carried to later tasks**

- T28: production wiring must build each singer's `ChunkedFileReceiver` with `maxWholeTrackRetries: 0` (the member asserts it and asks the master again itself) and create the `RehearsalMember` before the join completes (the song data arrives right after the handshake).
- T30/T31: neither view carries a ticking position; compute it with `state.positionAt(now, durationMs)` on a UI ticker.

**Checked and fine:** master-only messages from a singer ignored (REH-15); requests and ready for an old revision ignored; hash cache per file path (library files are content-addressed); the return loop stops on leave, end and dispose; "Reconectar agora" ends the wait; a dropped singer's engine is never touched; same revision after a return answers ready at once.

Verdict: fixed 1 and 2. Ship.
Lean: nothing to delete.
Not checked: audible start difference on two phones (device script, T38).

---

## Fases 7 e 8 — componentes e estado da aplicação (`780ee81..85d6062`)

**What this change does:** Adds the `StatusPill` weak/offline variants, `ParticipantRow` and `MixSlider`. `ActiveRoom` now owns the `RehearsalHost` or `RehearsalMember` (created before the join completes, receiver without whole-track retries) and ends or leaves through them. `RoomListening` applies naipe, mix and silence to the engine; `MasterRoomNotifier` and `SingerRoomNotifier` turn the rehearsal views into screen state with a 250 ms position ticker that runs only while playing; `RoomNowPlayingBridge` puts the room on the lock screen; `openSoloPlayer` keeps the Modo solo closed while in a room. About 1300 lines of code. The batch also fixed `e0d9595`: a room closed during a track send left an uncaught `StateError` from the sender's waits; both now treat a closed stream as "no answer" (regression test ran red first).

**Must fix:** none found.

**Should fix**

1. **A flaky playback test** (`test/data/rehearsal_room/rehearsal_member_test.dart` "start, pause and continue…")
   - **Problem:** under full-suite load the stopped state that answers Ana's "ready" was applied after the first step cleared the engine log, so an extra `pause`/`seekAllTo:0` failed the exact call list. Not a production bug: TCP and the applier queue keep the order.
   - **Fix:** wait for that state before the steps. 4 of 4 runs green afterwards.
   - **Status:** fixed (test only). The same race hit `singer_room_notifier_test` "a drop keeps the audio…" under the build gate (it asserts no engine call while offline); same fix. Full suite green afterwards (1482).

**Carried to later tasks**

- T35/T36: the "O Mestre encerrou a sala." toast is emitted while the singer screen leaves; show it where the person lands (Biblioteca), as T36 already says, or it can be lost with the closing screen. Same for "Não deu para voltar à sala." after "Sair".
- T35: "Pedir para entrar de novo" (REH-50) has no notifier action: close the room and open Entrar em sala.
- T34/T35: bind `position` with `ValueListenableBuilder` only around `PlaybackProgress`, the header summary and `LyricView`; watch `roomNowPlayingBridgeProvider`; `ConfirmSheet` for Encerrar/Sair stays in the screens.
- T38: COMPONENTS.md for `StatusPill` (weak/offline), `ParticipantRow`, `MixSlider`; the SPEC_DEVIATION "Pedro e mais N ainda carregando" goes into UI_SPEC §6.9.

**Accepted**

- The host view is re-emitted on every probe reply (up to 4 per second with 8 people), so the master screen state rebuilds that often. Fine at this size; latency must update anyway.
- `RemoteStop` from the lock screen is ignored in a room, like a seek (not in the spec; leaving needs the in-app confirmation).
- `chunked_file_receiver_test` "a write failure… insufficient-storage" timed out once under full-suite load (pre-existing 5 s timeout); passed alone and on later runs. Left as is.

**Checked and fine:** `ActiveRoom.close()` ends through the host (room-ended first) or leaves through the member, then disposes rehearsal and controller; a join cancelled mid-way disposes the pending member; the bridge publishes only on discrete changes and never runs with the Modo solo (REH-71); Modo solo guard on both entry points; naipe outside the song ignored; silence survives a song change, naipe and mix reset (REH-33).

Verdict: no blocking finding. Ship.
Lean: `MemberRoomNotifier` and the temporary screens go in T36.
Not checked: screens (T34–T35).

---

## Fase 9 — telas, rotas, E2E e docs (`04875e6..cd39770`)

**What this change does:** Adds the Sala do Mestre (`MasterRoomScreen`) and the Tela do Cantor (`SingerRoomScreen`), the `NaipeSelector`, `MonoNumbersText` and a read-only `PlaybackProgress`; "Próxima é sua" in `LyricView`; the two routes open the real rooms and the temporary screens and `MemberRoomNotifier` are gone (20 tests removed with them, counts in the T36 commit). The Biblioteca shows the exit notice from `roomExitNoticeProvider`. The E2E covers start, pause, a drop and return, forged messages and the end. Two fixes ran red first: every button and segment label was read twice by the screen reader (`423c785`), and a received song only showed in the Biblioteca after a restart (`e27db8c`, found by the E2E). About 1200 lines of code.

**Must fix:** none found.

**Should fix**

1. **Duplicated layout constant** (`lib/presentation/widgets/naipe_selector.dart:26`)
   - **Problem:** the selector repeated the `SegmentedControl` track padding as a literal `3 * 2`; a change there would make the names-fit check wrong without any test failing.
   - **Fix:** `SegmentedControl.trackPadding` is public and the selector derives from it.
   - **Status:** fixed (refactor, no behavior change; existing `naipe_selector` tests cover it).

**Suggestions for the user (spec text, not changed)**

- REH-43 banner says "O áudio **dele** já carregou…" for any name ("Ana está com conexão fraca. O áudio dele…"). A neutral wording ("O áudio já carregou…") would need a spec change.
- `NaipeSelector` letters: two naipes with the same initial (custom "Solista" next to Soprano) both show "S" at narrow width; the screen reader still says the names.

**Checked and fine:** position rebuilds limited to the summary, the progress and the lyrics; both screens watch `roomNowPlayingBridgeProvider`; Encerrar/Sair and system back go through `ConfirmSheet`, and the "Sair" after a failed return skips it because the room is already gone; the end toast is not shown twice (the room screen drops toasts once out of the room, the Biblioteca shows the notice once); "Pedir para entrar de novo" closes the room and opens Entrar em sala; the requests sheet follows the state live and refuses approvals with the room full; buttons keep `onTap` in their semantics after excluding the child text.

Verdict: no blocking finding. Ship to the Verifier.
Lean: nothing to delete.
Not checked: the device script (`docs/device-test-rehearsal-room.md`) on real phones.
Gate: green (1526). `rehearsal_member_test` "the attempts stop after 2 min with rejoinFailed" failed once under full-suite load; passed 3 of 3 alone and on the next full run. Left for the Verifier to watch; no test changed.
