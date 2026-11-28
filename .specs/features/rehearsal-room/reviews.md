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
