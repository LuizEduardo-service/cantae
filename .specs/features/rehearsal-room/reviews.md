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
