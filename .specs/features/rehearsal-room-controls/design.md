# Controles da sala de ensaio Design

**Spec**: `.specs/features/rehearsal-room-controls/spec.md`
**Context**: `.specs/features/rehearsal-room-controls/context.md` (D1, D2)
**Status**: Approved

User choices in Design (2026-11-30):
- **D3 — volta do loop:** each repetition ends with a 0.5 s breath. Every phone holds at the loop start for 500 ms, then all start the section again at the same instant of the room timeline. No phone accumulates drift.
- **D4 — passar mestre:** reuse the return to the room (AD-017). Each person proves a one-time key to the new master and then makes a fresh key exchange. No new admission path.

---

## Architecture Overview

Everything rides on the AD-016 room state:

- **Loop and metronome** become fields of `RoomPlaybackState`. Each phone computes the same position from the state, and schedules its own loop jumps from that.
- **Inactivity** is a pure clock owned by the master's `RehearsalHost`.
- **Passar mestre** is the only new flow. The new master's phone opens a host controller for the same room (same id, same code, next *generation*) and pre-registers everyone as `away`, each with a one-time key. Everyone else, the old master included, then returns through the existing `rejoin()` path.

```mermaid
sequenceDiagram
    participant M as Mestre (M)
    participant P as Novo Mestre (P)
    participant A as Cantor (A)
    M->>P: HandoverOffer (sealed: people, one-time keys, state, generation g+1)
    P->>P: createRoom(same id/code, g+1, returning = people) + RehearsalHost.adopt
    P->>M: HandoverAccepted
    M->>A: MasterChanged(P, nonce)  (A derives its key from its session key)
    M->>M: stop announcing, close host, become member (key k_M)
    A->>P: RejoinRequest → Challenge → Proof(k_A) → X25519 handshake (AD-017)
    M->>P: same return with k_M
    P->>A: SongManifest (same revision) → A: Ready → P: state (same revision, skipped)
    Note over A,P: engines never paused: the state revision did not change
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `RoomPlaybackState` / `RoomPlaybackAuthority` | `lib/domain/rehearsal_room/` | Add loop + metronome fields and the `setLoop` / `clearLoop` / `setMetronome` transitions |
| `PlaybackAlignment.plan` | `lib/domain/rehearsal_room/playback_alignment.dart` | Also plans the breath, and gains `nextLoopJumpAt` |
| `PlaybackApplier` | `lib/data/rehearsal_room/playback_applier.dart` | Schedules the loop jump timer; gains `adopt(state)` for the handover |
| `LoopController` | `lib/domain/audio/loop_controller.dart` | Its `isValid` rule (start ≥ 0, end > start, end ≤ max) validates the room loop |
| `ClickTrackBuilder` + provider | `lib/domain/audio/click_track_builder.dart`, `click_track_builder_provider.dart` | Builds the click file on every phone when the song loads |
| `AudioPlaybackEngine.addTrack(exemptFromSolo)` | engine | Click loaded at volume 0 with the song, so on/off is a volume change and never needs a seek |
| `RoomListening` | `lib/presentation/providers/room_listening.dart` | Adds the click volume (room on × local volume × mute × "Silenciar"). Moves into `ActiveRoom` so it survives the role swap |
| `RoomSessionController.rejoin()` + `_connectToRoom` discovery fallback | `lib/data/session/room_session_controller.dart:250-315` | The handover return, with the key and the room generation set by `expectHandover` |
| `RoomSessionStateMachine.beginRejoin/acceptRejoin` (`away` + `previousSessionKey`) | `lib/domain/session/room_session_state_machine.dart:241-280` | The new master seeds returning people as `away` with their one-time key: no new admission code |
| `rejoinProof`, `constantTimeEquals` | session | Unchanged proof |
| `cryptography` (AD-011) | pubspec | HKDF + AES-GCM to seal the key list for the new master |
| `RehearsalMember._onManifest` same-revision path | `rehearsal_member.dart:363-378` | After the handover the same manifest just answers `Ready`, with no reload |
| `MixTrackRow(showSolo: false)`, `PlaybackProgress(loopStartMs/loopEndMs/caption)`, `TonalButton`, `Banner`, `ConfirmSheet` | `lib/presentation/widgets/` | Room loop, metronome row, inactivity banner and the "Passar mestre" sheet |
| `roomExitNoticeProvider` | `lib/presentation/providers/room_exit_notice.dart` | "A sala fechou depois de 30 min sem atividade." on the Biblioteca |

### Integration Points

| System | Integration Method |
| --- | --- |
| Wire protocol | `roomProtocolVersion` 2 → 3. New app messages 0x16–0x19. 0x11 state and 0x0C manifest gain fields. 0x14 `RoomEnded` gains a reason byte |
| mDNS | TXT `g` (room generation, default 0). A handover return accepts only records with `g ≥` the expected generation |
| Library | `ReceivedSongStore` saves the manifest tempo as the received song's `MetronomeConfig` |
| Routing | The master and singer screens follow `ActiveRoom.role`. A swap goes to the other room screen and shows the handover toast there |

---

## Components

### Room loop and metronome in the state (domain)

- **Purpose**: one value that every phone turns into the same position, loop included.
- **Location**: `lib/domain/rehearsal_room/room_playback_state.dart`, `room_playback_authority.dart`, `playback_alignment.dart`
- **Interfaces**:
  - `RoomPlaybackState.loopStartMs / loopEndMs` (both null or both set), `metronomeOn`, `static const loopBreathMs = 500`
  - `positionAt(nowMs, durationMs)`. Before reaching the loop end it behaves as today. After that, with `e = time since the end was reached` and `C = (end − start) + 500`:
    - `k = e mod C`;
    - the position is `start` while `k < 500` (the breath);
    - otherwise it is `start + (k − 500)`.
    This makes CTL-06 hold with the breath: the formula is the same on every phone.
  - `RoomPlaybackAuthority.setLoop(startMs, endMs, nowMs, durationMs)`:
    - only while playing;
    - refuses `room.loop-invalid` (the `LoopController.isValid` rule) and `room.not-playing`;
    - re-anchors at `nowMs` with position `end`, so the breath starts at once.
  - `clearLoop(nowMs, durationMs)`: re-anchors at `positionAt(nowMs)` and keeps the phase (CTL-07).
  - `setMetronome(bool on)`: keeps the anchor and bumps the revision.
  - `changeSong(songId, {bool metronomeOn})`: clears the loop, with the metronome from "ligar ao abrir" (CTL-11/21).
  - `PlaybackAlignment.plan`: inside a breath, returns `PlayFrom(start, breathEndEpoch)`.
  - `PlaybackAlignment.nextLoopJumpAt(state, nowMs, durationMs) → int?`: this phone's epoch of the next arrival at the loop end.
- **Dependencies**: none (pure domain).
- **Reuses**: `LoopController.isValid`.

### PlaybackApplier — loop jumps and adopt

- **Purpose**: repeat the loop locally with no network (CTL-05), and take over a running engine without touching it (handover).
- **Location**: `lib/data/rehearsal_room/playback_applier.dart`
- **Interfaces**:
  - After every `PlayFrom` with a loop, one `Timer` fires at `nextLoopJumpAt`. It does `pause`, then `seekAllTo(start)`, then `playAt(jump + 500)`, then reschedules. The timer is cancelled by a new state, `HoldAt`, or `dispose`.
  - `finished` is not sent while a loop is active (CTL-45: the end of the song wraps).
  - `adopt(RoomPlaybackState state)`:
    - records the revision and the playing flag;
    - schedules the next jump;
    - sends **no** engine call.
- **Reuses**: `plan`, the queue, `realign` (unchanged for REH-49).

### Click track on every phone

- **Purpose**: the metronome follows start, pause, loop and the handover for free (CTL-16/22).
- **Location**:
  - `RehearsalHost._prepareHere` and `RehearsalMember._loadSong`;
  - a shared helper `lib/data/rehearsal_room/room_click_track.dart`.
- **Interfaces**:
  - `RoomClickTrack.load(engine, builder, song) → bool`:
    - builds the click from the song's `MetronomeConfig`;
    - runs `addTrack(id: 'metronome', exemptFromSolo: true)` at volume 0;
    - `false` on any failure (CTL-19), and the voices stay loaded.
  - Views expose `clickReady` / `clickFailed`.
- **Dependencies**: `ClickTrackBuilder` (injected into `RoomRehearsals`).
- **Reuses**: the Modo solo click (`metronomeTrackId`).

### RoomListening — click volume, owned by the room

- **Purpose**: one place for what this phone hears, kept across the role swap (CTL-18/20/36).
- **Location**: `lib/presentation/providers/room_listening.dart`
- **Interfaces**:
  - `setRoomMetronome(bool on)`, `setClickVolume(double)`, `setClickMuted(bool)`.
  - The click volume is `on && !muted && !silenced ? volume : 0`, starting at 1.0.
  - The `RoomListening` instance moves into `ActiveRoom`, and `MasterRoomNotifier` / `SingerRoomNotifier` use `room.listening` instead of building their own.
- **Reuses**: `RoomMixPlan.volumes` (voices unchanged).

### RoomIdleClock (domain) + host wiring

- **Purpose**: the room's own 30 min rule (CTL-25–29, CTL-48).
- **Location**: `lib/domain/rehearsal_room/room_idle_clock.dart`
- **Interfaces**:
  - `RoomIdleClock(nowMs)`;
  - `touch(nowMs)`;
  - `status(nowMs, {required bool playing}) → RoomIdleStatus.active | warning | expired`. Playing counts as active and resets the clock. `warning` starts at 25 min, `expired` at 30 min.
- **Host**:
  - `RehearsalHost` checks it on the probe timer (every 2 s) and touches it on start, pause, loop, metronome, song change and handover;
  - `noteActivity()` covers approve / reject and "Manter aberta";
  - `RehearsalHostView.closingSoon`;
  - when it expires, `end(reason: inactivity)`.
- **Reuses**: `end()` (REH-54). `RoomEndedMessage` carries the reason, and `ActiveRoomNotifier` sets the exit notice text.

### Handover (sealed offer + one-time keys)

- **Purpose**: move the room to another phone without new approvals and without stopping audio (CTL-31–43).
- **Location**:
  - domain `lib/domain/session/handover_secrets.dart` (pure, `cryptography`);
  - data `lib/data/rehearsal_room/room_handover.dart`;
  - `RoomSessionController` additions;
  - `RehearsalHost` / `RehearsalMember` additions.
- **Interfaces (domain)**:
  - `HandoverSecrets.personKey(sessionKey, nonce, newMasterId) = HMAC-SHA-256(sessionKey, "cantae-handover" ‖ nonce ‖ newMasterId)`. M and each person compute it independently, so it never travels.
  - `seal(sessionKeyWithP, bytes)` / `open(...)`: AES-GCM with an HKDF-derived key; it fails closed.
- **Interfaces (controller)**:
  - Host: `createRoom({RoomId? id, String? code, int generation = 0, List<ReturningPerson> returning = const []})`. Each returning person is seeded `away` with `previousSessionKey = their one-time key` (2 min, AD-017).
  - Host: `refusePending(reason)`.
  - Host: `handoverKeyFor(ParticipantId, nonce, newMasterId)`.
  - Host: `seal/openFor(ParticipantId, bytes)`.
  - Member: `expectHandover({required int generation, required Uint8List key})`. It forgets the last address, so discovery runs, and accepts only `g ≥ generation`.
  - Member: `handoverKey(nonce, newMasterId)`, from `_visitorSessionKey`.
- **Interfaces (rehearsal)**:
  - `RehearsalHost.handOver(ParticipantId to) → Future<Result<Unit, RoomFailure>>`:
    - locks the controls;
    - sends `HandoverOffer`;
    - waits ≤ 10 s for `HandoverAccepted`;
    - otherwise fails with `room.handover-failed` (CTL-39).
  - `RehearsalHost.handovers`: a stream that tells `ActiveRoomNotifier` to swap.
  - `RehearsalHost.adopt(...)`: a named constructor. It takes the song already loaded, the manifest, the state (revision kept), the people with naipe, and a fresh `RoomIdleClock`, and calls `PlaybackApplier.adopt`.
  - `RehearsalMember.handoverOffers`: the sealed offer opened.
  - On `MasterChanged`, the member:
    - calls `expectHandover`;
    - enters a `changingMaster` return. This uses the same loop as `_returnToRoom`, but `session.rejoin-refused` is retried, the UI stays "Sincronizado", and there is no `realign()`.
    - shows the toast "Pedro agora é o Mestre.".
  - `RehearsalMember.adopt(...)`: the old master's new member, built from its loaded song, manifest and state.
- **Interfaces (presentation)**:
  - `ActiveRoomNotifier.handOver(to)` swaps `ActiveRoom`:
    - **new master:** host controller + adopted host;
    - **old master:** new joiner controller + adopted member;
    - in both cases the same `RoomListening`.
  - `roomRoleNoticeProvider` carries "Você agora é o Mestre." / "Pedro agora é o Mestre." to the screen that opens.
  - `RoomNowPlayingBridge` re-reads the role on change (today it reads it once, `room_now_playing_bridge.dart:21`).
- **Reuses**: `rejoin()`, `_connectToRoom`, `beginRejoin/acceptRejoin`, `rejoinProof`, `ReconnectPolicy` (2 min), `JoinRejectedMessage` with `session.master-changed` (CTL-41).

### Screens

- **Sala do Mestre** (`master_room_screen.dart`, notifier):
  - controls row above the footer: loop (`TonalButton`, three labels, caption, disabled phrase), "Metrônomo ♩ 72" (positive when on, disabled phrase when there is no tempo);
  - "Passar mestre" (`TonalButton`) at the top of the "Pessoas" tab, then the `PassMasterSheet` → `ConfirmSheet`;
  - the inactivity `Banner` with "Manter aberta";
  - "Passando o mestre para Pedro…" lock;
  - the metronome `MixTrackRow` in the master's panel.
  - The notifier is already 325 lines. The loop and handover parts go into small helpers (`MasterLoopControl`, `HandoverProgress`) rather than growing it.
- **Tela do Cantor**: `PlaybackProgress` with the loop region and the "· Mestre: Marina" caption, and the metronome `MixTrackRow` in the bottom panel while the room metronome is on.
- **Both** follow `ActiveRoom.role` (go to the other room screen on a swap).
- **Docs**: UI_SPEC §6.9/§6.10/§6.10b and COMPONENTS.md (`PassMasterSheet`) are updated.

---

## Data Models

```dart
// RoomPlaybackState (0x11 gains 3 fields at the end)
int? loopStartMs; int? loopEndMs;   // both or neither
bool metronomeOn;

// RoomSongManifest (0x0C gains an optional tempo at the end)
ManifestTempo? tempo;               // bpm 30..300, beatsPerMeasure 2..16, downbeatAccent

// 0x14 RoomEnded: reason byte (0 = master ended, 1 = inactivity)

// 0x16 HandoverOffer (M → P), body sealed with M–P session key:
//   generation, roomId, code, newMasterName,
//   state (in P's clock), people: [deviceId, name, naipe?, key32],
//   formerMaster: deviceId, name, key32
// 0x17 HandoverAccepted (P → M)        0x18 HandoverCancelled (both ways)
// 0x19 MasterChanged (M → each person): newMasterDeviceId, newMasterName,
//   generation, nonce16  (key derived locally, never sent)
```

`RoomIdleClock`: `lastActivityMs`, with `warnAfter = 25 min` and `closeAfter = 30 min`.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| End marked ≤ start | `room.loop-invalid`, the pending start is dropped | Banner "Trecho recusado" |
| Loop message out of range / not from the master | Decoder + `LoopController.isValid`; only the master connection is read | None (ignored) |
| Click file fails on one phone | `RoomClickTrack.load` returns `false`, the voices continue | Banner "Metrônomo desligado" on that phone only |
| Offer not accepted in 10 s / P refuses / P leaves | M sends `HandoverCancelled` and keeps the host. A late accept from P gets a cancel. After answering, P keeps reading cancels on the old connection until M closes it (the confirmation); on a cancel, or no close within 25 s, P closes its copy and returns to M as a singer through the AD-017 return, same naipe and mix (bug round) | Toast "Não deu para passar o mestre." |
| P's `createRoom` fails (advertise refused) | P answers `HandoverCancelled` | Same toast on M; P stays a singer |
| A person cannot reach P | Handover return for 2 min, then the existing `rejoinFailed` | "Não deu para voltar à sala." |
| Stale M record still on mDNS | Generation filter; `rejoin-refused` retried during a handover | None |
| Offer tampered with or opened with the wrong key | AES-GCM `open` fails, so the offer is ignored and M times out | Toast on M |
| Idle 30 min | `end(reason: inactivity)` | Everyone: Biblioteca + "A sala fechou depois de 30 min sem atividade." |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| Envelopes are signed, not encrypted: a raw handover key would be readable on the Wi‑Fi | `lib/data/session/room_session_controller.dart:395-470` | Someone on the network could return as another person within 2 min | The keys are derived locally (`personKey`); only the list for P travels, AES-GCM sealed. Covered by tests with a wrong key and a tampered offer |
| mDNS rediscovery on Android can take seconds | `room_session_controller.dart:288-315` | Controls unavailable for a few seconds after the handover (audio continues) | The return retries for 2 min; the device script measures it |
| Seeking 4–6 tracks inside the 500 ms breath on a slow phone | `multi_track_audio_engine.dart:244-253` | A late restart on that phone | `playAt` is scheduled at the room instant, so a slow seek only shortens the breath; `loopBreathMs` is one constant; device script step |
| Shared engine: host and member each own an applier on the same engine | `playback_applier.dart`, `rehearsal_host.dart:571`, `rehearsal_member.dart:553` | A double or missed loop jump during the swap | Dispose the old one before `adopt` on the new one in one synchronous step; test "exactly one jump per cycle across the swap" |
| `SingerRoomNotifier` treats any controller change as leaving | `singer_room_notifier.dart:145-149` | The old master's singer screen would close on the swap | Compare room identity plus role, not the controller; a role swap is not a departure |
| `RoomNowPlayingBridge` reads the role once | `room_now_playing_bridge.dart:21` | The lock screen keeps "para todos" on the old master | Listen to `activeRoomProvider` |
| Each notifier owns its `RoomListening` | `singer_room_notifier.dart:129-130` | Naipe and mix lost on the swap (CTL-36) | Move it into `ActiveRoom` (refactor with the current tests as guard) |
| Clock offsets after the handover come from M's estimate of P | AD-016 | Up to tens of ms of skew until the next transition | Same revision means no realign is forced; the next start/pause re-anchors with P's own probes. Accepted |
| `master_room_screen.dart` (584 lines) and its notifier grow | `lib/presentation/screens/room_master/` | Readability | New widgets in their own files (`master_room_controls.dart`, `pass_master_sheet.dart`) |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| --- | --- | --- |
| Loop restart | 500 ms breath in the room timeline (D3) | Each repetition is re-anchored like a start, so there is no drift |
| Metronome on/off | Click track always loaded with the song, volume 0 when off | Toggling never seeks or reloads, and stays in sync |
| Handover keys | Derived per person from the existing session key; list sealed AES-GCM for P | Envelopes are not encrypted |
| New master finding | Same room id + code, mDNS `g` generation, existing discovery fallback | No IP exchange; old records ignored |
| Handover state | P keeps M's state revision; appliers `adopt` | Same revision means no pause, seek or play on any phone (CTL-35) |
| Room inactivity | Pure `RoomIdleClock` in the host; per-person TTL untouched | Per-person activity is already renewed by every envelope |

Project-level decisions to record in `STATE.md` on approval:
- **AD-018:** handover via sealed one-time keys + the AD-017 return + mDNS generation.
- **AD-019:** loop and metronome live in `RoomPlaybackState`, with the 500 ms breath. This amends AD-016.
- **Protocol:** `roomProtocolVersion` becomes 3 (AD-015).
