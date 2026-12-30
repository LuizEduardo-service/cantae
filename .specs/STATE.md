# Cantaê — Project State

## Decisions

### AD-001 — Clean Architecture 4-layer split with domain purity rule
**Decision:** The project is structured as four strict layers: `presentation/`, `domain/`, `data/`, `infrastructure/`. The `domain/` layer must have zero imports of `package:flutter`, any plugin, or any network library.
**Enforced by:** `scripts/check_layers.py --root .` — exits 1 on any violation.
**Rationale:** Domain logic must be independently testable without the Flutter SDK. This is the core architectural invariant that makes the audio business rules portable and verifiable.

---

### AD-002 — Result<S, F> as domain error pattern; no throw in domain
**Decision:** All domain functions return `Result<S, F extends Failure>`. No `throw` statements anywhere under `lib/domain/`. Failures carry a typed `Failure` subclass with a non-empty `code` string.
**Rationale:** Exceptions cross layer boundaries invisibly. `Result` makes error paths explicit in the type system, forcing callers to handle failures at compile time.

---

### AD-003 — pyenv local 3.12.3 for Python scripts
**Decision:** The project pins Python 3.12.3 via `.python-version`. All Python scripts (layer check, spec validation) are invoked as `python scripts/check_layers.py` from the project root.
**Rationale:** Consistent Python version prevents `pyenv: no version set` errors across environments.

---

### AD-004 — All MVP dependencies declared in pubspec.yaml from Phase 0
**Decision:** `pubspec.yaml` declares all runtime and dev dependencies from Phase 0, including dependencies not used until Phase 4 (`just_audio`, `audio_service`, `nsd`).
**Rationale:** Late dependency additions risk version conflicts after the lock file is established. Declaring everything up front catches incompatibilities early, when they're cheap to fix.
**Amended (Phase 2):** `sqflite` was replaced by `drift` + `sqlite3_flutter_libs` (runtime) and `drift_dev` + `build_runner` (dev) — see AD-009/AD-010. The "declare up front" principle still holds; the local-database package choice changed before any schema code was written.

---

### AD-005 — E2E tests preferred; unit tests only failure-first before code
**Decision:** E2E tests are the primary verification mechanism. Unit tests are only written when testing a system in isolation, and only when: (1) failure modes are listed first, (2) tests are written before the implementation.
**Rationale:** Post-hoc unit tests are low-signal — they describe existing behavior rather than guarding against regressions that E2E tests would catch. Failure-first isolation tests prevent testing the wrong thing.

---

### AD-006 — const constructors on all domain entities
**Decision:** All domain entity constructors are `const`. Assert conditions use `field.length > 0` (integer comparison) rather than `field.isNotEmpty` for compile-time const compatibility.
**Rationale:** `const` entities allow fixtures and tests to be evaluated at compile time, and is required for the `prefer_const_constructors` lint rule to pass. Tests that intentionally trigger invalid-input asserts omit `const` and add `// ignore: prefer_const_constructors`.

---

### AD-007 — Flutter SDK path: D:\flutter\bin
**Decision:** Flutter SDK lives at `D:\flutter\bin` (user-level PATH, not system PATH). Automation shells must prepend this to PATH before invoking `flutter`.
**Rationale:** Flutter is installed under the user profile, not a system-wide location, so it is absent from the automation shell's inherited PATH.

---

### AD-008 — `Unit` type for void-like `Result` success values
**Decision:** `lib/domain/core/unit.dart` defines a single-value `Unit` type. Repository/use-case methods with nothing to return on success use `Result<Unit, F>` instead of `Result<void, F>`.
**Rationale:** `void` is not a usable generic type argument in the existing sealed `Result<S, F>` pattern; `Unit` is the smallest addition that fits it without changing `Result` itself.

---

### AD-009 — `drift` as the local database ORM, with additive-only migrations
**Decision:** The project uses `drift` (not raw `sqflite`) for all local persistence. Tables are declared as Dart `Table` classes under `lib/infrastructure/database/tables/`; the generated database class lives in `lib/infrastructure/database/app_database.dart` (`part 'app_database.g.dart'`, built via `build_runner`). Schema evolution uses drift's `MigrationStrategy` with a hand-written `onUpgrade: (Migrator m, int from, int to)` callback that calls `Migrator.addColumn`/etc. directly, versioned by `from` — each step is additive only (new tables/columns), never edits a prior step.
**Rationale:** Superseded the original raw-`sqflite` plan (see AD-004 amendment) after comparing both: `drift` gives compile-time-checked queries, generated row classes, reactive `watch()` streams (useful for the Phase 5 library UI), and built-in, testable migration tooling (`verifySelf`) — all of which a hand-rolled `Map<String, Object?>` mapper + SQL-string migration list would have to rebuild manually. The trade-off (an extra `build_runner` codegen step) was judged worth it before any schema code existed.
**Amended (library-screen feature, first real migration):** The originally-planned `stepByStep(from1To2: ...)` free-function helper no longer exists as a hand-callable API in the installed drift version (`2.35.x`) — it is now generated-only (`VersionedSchema.stepByStepHelper`), requiring a `drift_dev schema generate` snapshot-export workflow this project has never adopted. `Migrator.addColumn` called directly inside a plain `onUpgrade` callback is the stable, non-deprecated equivalent and is what's actually implemented in `app_database.dart`. The additive-only guarantee is unchanged; only the specific API name is corrected here to match reality.

---

### AD-010 — `NativeDatabase.memory()` for repository-layer tests
**Decision:** Repository implementations that use `drift` are tested under plain `flutter test` by constructing the generated database with `NativeDatabase.memory()` (from `drift/native.dart`), not mocked and not deferred to integration tests.
**Rationale:** Unlike raw `sqflite`, `drift`'s native/FFI backend runs an in-memory SQLite instance with no platform channel, so real SQL (real constraint/cascade/transaction behavior) is exercised at unit-test speed — consistent with the project's failure-first isolation-testing rule (AD-005). No `sqflite_common_ffi` dependency is needed.

---

### AD-011 — `cryptography` package added for X25519 ECDH + HKDF handshake
**Decision:** The project adds the `cryptography` pub package (pure Dart, no platform channel) as a runtime dependency, used only inside `lib/domain/session/` for the ephemeral X25519 key exchange and HKDF-SHA256 session-key derivation in the Session & Networking feature. HMAC-SHA-256 for envelope authentication continues to use the already-declared `crypto` package — `cryptography` is not a replacement for it, only an addition for the asymmetric/KDF primitives `crypto` doesn't provide.
**Enforced by:** `check_layers.py` (domain-purity rule, AD-001) — `cryptography` has no Flutter/plugin/`dart:io` surface, so importing it in `domain/` does not trip the layer-purity check.
**Rationale:** Amends AD-004's "all MVP dependencies declared in `pubspec.yaml` from Phase 0" — this need was not foreseen when that list was written, the same way AD-009 amended it for `drift`. Confirmed with the user during Session & Networking's Discuss step (ECDH X25519 ephemeral handshake chosen over a PSK derived from the 4-digit code).

---

### AD-012 — `go_router` adopted as the project's router, named routes only
**Decision:** `go_router` (`^18.1.4`) is the project's router from the `library-screen` feature onward. One `GoRouter` instance, exposed via a Riverpod `Provider<GoRouter>` (`routerProvider`), created once and never rebuilt per navigation. Routes are always named (`context.goNamed(...)`), never raw path strings. `main.dart`'s `MaterialApp` becomes `MaterialApp.router`.
**Rationale:** The project's own `flutter-routing` skill already documented this exact shape before any screen existed to use it; adopting it now (at the first screen) avoids re-plumbing navigation when the second screen lands. Room-code "deep links" are a 4-digit code typed by the user, not a URL scheme, so no `app_links`/platform-channel URI handling is added alongside this.

---

### AD-013 — `file_picker` added for choosing audio files, behind a domain port
**Decision:** The project adds `file_picker` (`^13.4.1`) as a runtime dependency. It is used only in `lib/infrastructure/files/`, behind the domain port `TrackFilePicker`; screens and notifiers never import the plugin.
**Rationale:** Amends AD-004 the same way AD-009 and AD-011 did: creating a song (RF13) needs the system file chooser, which was not foreseen in the Phase 0 list. The user chose `file_picker` over writing a platform channel. The port keeps tests free of the plugin.

### AD-014 — One-row `local_profile` table holds the device id and the room name
**Decision:** Schema v6 adds `local_profile` (always `id = 1`) with `device_id` (UUID v4 created on the first read and never changed), `display_name` (1–40 characters) and `created_at`. It is read through the domain port `LocalProfileRepository`. The future Perfil screen extends this row instead of adding a second identity store.
**Rationale:** Rooms need a stable `deviceId` for transport identity (PRD §2.1) and a name for visual approval (RF27). The project has no key-value store; drift is already the local persistence (AD-009), so a single additive table avoids a new dependency.

### AD-015 — Room protocol version travels in the join request; the master refuses a mismatch
**Decision:** The domain constant `roomProtocolVersion` (now 1) goes at the end of `JoinRequestMessage` and in the mDNS TXT record `v`. The master's state machine refuses a different version with `session.protocol-mismatch` before checking the code. A request without the field decodes as version 0. Any change to the session wire format bumps the constant.
**Rationale:** PRD §12 asks the UI to tell an incompatible app apart from other failures. The master is the authority for admission (PRD §6.3), so the check lives there; appending fields keeps old bytes decodable, so an older app gets a clear refusal instead of a broken connection.

---

### AD-016 — Room playback is state-based, sent in each receiver's clock
**Decision:** The master owns one `RoomPlaybackState` (song + revision, phase, anchor position, anchor epoch, state revision). Every change sends the full state to each ready participant, with the anchor epoch shifted by that participant's clock offset. The offset comes from NTP-style probes every 2 s (`ClockOffsetEstimator`: lowest round trip of the last 5 samples). Every device, the master included, maps the state to engine actions with the pure `PlaybackAlignment.plan`. A start is anchored ≥ 2 s ahead (PRD §7.2). The Phase 4 command family (`PlaybackCommandBroadcaster`/`Handler`, messages 0x05–0x0B, `SongSyncCoordinator`) is retired. `roomProtocolVersion` becomes 2.
**Rationale:** User choice in rehearsal-room Design. One idempotent message covers start, pause, resume, late join, past instants and the return after a network drop. The Phase 4 code assumed equal wall clocks and had no start margin.

---

### AD-017 — Return to the room within 2 min by proving the previous session key
**Decision:** A dropped connection moves the participant to `away`, keeping its previous session key for 2 min and holding its slot. The device returns with `RejoinRequest` → `RejoinChallenge(nonce)` → `RejoinProof(HMAC-SHA-256(previousKey, nonce ‖ deviceId))`, then a fresh X25519 handshake with new keys and sequence counters reset. Leaving on purpose (`LeaveRoom`) and the master ending the room (`RoomEnded`) are explicit authenticated messages; neither allows a return.
**Amended (rehearsal-room ponytail review, phase 3, user decision 2026-11-28):** a device the master still sees `connected` may also return by proving its **current** key: a Wi‑Fi drop often leaves the master's socket half-open, and waiting for the master to notice could take minutes. The stale socket is dropped without marking the device `away`.
**Rationale:** rehearsal-room context D3 (no new approval within 2 min). The proof keeps the bypass limited to the device that held the key. A key is never reused across connections.

---

### AD-018 — Passar mestre: the new master hosts the same room; everyone returns with a one-time key
**Decision:** On "Passar mestre" the old master sends the chosen person a `HandoverOffer` sealed with AES-GCM (key from HKDF over their session key). It holds the room id, code, next mDNS generation (TXT `g`), the state in the new master's clock and, per person, a one-time key. Each person's key is `HMAC-SHA-256(sessionKey, "cantae-handover" ‖ nonce ‖ newMasterId)`, computed by the old master and by the person, never sent in clear. The new master opens a host controller with the same id and code and seeds everyone as `away` with that key. The others (old master included) return through the AD-017 `rejoin()` path, accepting only announcements with `g ≥` the expected generation. The state revision is kept and appliers `adopt` it, so no engine pauses.
**Rationale:** User choices in rehearsal-room-controls (context D1, design D4). Reuses the tested return path instead of a new admission path; envelopes are signed but not encrypted, so raw keys must not travel.

---

### AD-019 — Loop and metronome live in the room state; loop repetitions end with a 500 ms breath
**Decision:** Amends AD-016. `RoomPlaybackState` gains `loopStartMs`/`loopEndMs` and `metronomeOn`. After the loop end, the position follows `start + max(0, (e mod C) − 500)` with `C = (end − start) + 500`; each device schedules its own jump (pause, seek to start, `playAt` at the room instant), with no network message per repetition. The click track loads with the song at volume 0 on every device; the metronome toggles volume only. `roomProtocolVersion` becomes 3.
**Rationale:** User choice D3 (rehearsal-room-controls Design): re-anchoring every repetition keeps all phones aligned; a gapless local seek accumulates drift.

---

### AD-020 — Room role (Cantor / Visitante) is approved by the master and sent in a signed access message
**Decision:** The join request carries the requested room role (1 byte at the end, missing = Cantor). The master's state machine stores the approved role in `ParticipantSession.memberRole`; a Visitante request is never approved as Cantor, and a Cantor request may be approved as Visitante. After the handshake the master sends `RoomAccessMessage(role, audio)` (0x1A) on connect and on every access change; the Visitante asks with `AudioRequestMessage` (0x1B) and withdraws with `AudioRequestCancelledMessage` (0x1C). What the master accepts from each person is decided by the pure domain rule `RoomAccessRules.check(role, audio, kind)`. `HandoverPerson` carries role and grant. `roomProtocolVersion` becomes 4. `ParticipantRole.visitor` keeps its old meaning ("not the master").
**Rationale:** User choice in room-visitor Design (2026-12-04): one source of truth for role and audio access, authenticated like every other room message, and a testable gate for RF34.

---

### AD-021 — Profile preferences live on the `local_profile` row; "Apagar tudo" empties tables and folders
**Decision:** Schema v7 adds `photo_file`, `default_naipe`, `show_name_in_rooms` (default true) and `theme_choice` (default `system`) to the one-row `local_profile` table (AD-014); there is no second preferences store. The app counts as onboarded exactly when `display_name` is set. "Apagar perfil e tudo deste aparelho" leaves any active room, deletes every row of every table in one transaction and deletes `<docs>/library`, `<docs>/profile` and the temp directory's contents; the database file stays open, and a retry finishes a partial erase. The photo never leaves the device.
**Rationale:** User approval in profile-privacy Design (2026-12-04): one store is one thing to read at startup and one thing to erase, with no new dependency (RF55–RF62, RNF-SEC-09).

---

### AD-022 — `archive` and `share_plus` added for `.cantae` packages, behind domain ports
**Decision:** The project adds `archive` (`^4.7.1`, pure Dart) and `share_plus` (`^13.3.1`) as runtime dependencies. `archive` is used only in `lib/infrastructure/files/`, inside `Isolate.run`; `share_plus` only in `lib/infrastructure/`, behind the domain port `FileSharer`. A `.cantae` file is a ZIP holding `manifest.json` (format version 1, the `RoomSongManifest` fields) and `tracks/<sha256>.<ext>` stored uncompressed. On import the whole pack is validated in a staging folder before any library write. The reader uses `ZipDecoder().decodeStream(InputFileStream)`, which reads only the central directory, and extracts each entry with `ArchiveFile.writeContent` into a file sink capped at the manifest size plus one byte; the writer adds `ArchiveFile.stream(InputFileStream)` entries with `CompressionType.none` through `ZipEncoder.startEncode`.
**Rationale:** Amends AD-004 as AD-011 and AD-013 did. RF41, RF42 and RF60 need a ZIP format and the system share sheet, which the Phase 0 list did not foresee. The user chose the share sheet (cantae-package D1). The archive 4.7.1 docs (`doc/streaming.md`, `doc/security.md`) confirm the streaming read and write, so a pack is never held whole in memory.

---

### AD-023 — `ffmpeg_kit_flutter_new_audio` cuts Studio audio, behind the `AudioToolkit` port
**Decision:** The project adds `ffmpeg_kit_flutter_new_audio` `^2.6.2` (LGPL-3.0, audio-only build, no GPL parts). Only `lib/infrastructure/audio/` imports it, behind the domain port `AudioToolkit` (probe duration, waveform peaks, cancellable segment extraction). Arguments always go as a list (`executeWithArgumentsAsync`), never a concatenated command. Every segment is re-encoded to AAC-LC 192 kbps 44.1 kHz M4A. Version 3.0.0 is excluded because it requires iOS 15 and the project supports iOS 14. The package's license notice is registered in `LicenseRegistry`.
**Rationale:** User choice in studio Design (2026-12-13). Spike on the Android emulator: 0 ms duration error on four 5-minute cuts, ~48 s for 20 minutes of audio, cancel works (partial output, so extraction writes only to a temp folder), a renamed PNG is rejected. Cost: the arm64 APK grows by ~20.6 MB (universal APK +77 MB, all three ABIs). Phase 6 ships an App Bundle or `--split-per-abi` so each phone gets one ABI.

### AD-024 — Six standard naipes; a song is complete with one naipe track
**Decision:** Mezzo-soprano and Barítono join the standard naipes. `standardNaipes` (domain) holds the display order Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo; the enum appends the new values after `custom` so the wire indices do not move. `Song.isComplete` is true with at least one non-playback track (standard or custom). Screens list only the naipes a song has; the others are added from the "Adicionar naipe" sheet.
**Rationale:** Issue #5 (user, 2026-12-22). Not every arrangement uses every naipe, and six empty slots made the Detalhe and the editor long. The room protocol goes to version 5 and the `.cantae` format to 2 so older apps refuse instead of misreading (AD-015).

### AD-025 — A standard naipe is whole or divided in 1 and 2, never both
**Decision:** `SongTrack.division` (1, 2 or null) divides a standard naipe; extras and Playback never divide. `song_rules` refuses a division other than 1 or 2, a division on an extra or Playback, and a naipe that is both whole and divided. `NaipeKey` carries the division, so each division is its own room choice and mix voice; lyrics, the profile's default naipe and the voice part colors stay on the six naipes. `Song.naipeTracks` is the single display order (naipe order, then division). Schema v9 adds `song_tracks.division` and `studio_segments.target_division`; the room protocol goes to 6 and the `.cantae` format to 3 (AD-015).
**Rationale:** Issue #6 (user, 2026-12-22): arrangements split a naipe in two lines. Replacing the naipe (instead of adding divisions beside it) keeps one track per voice and the mix plan simple.

### AD-026 — Three tabs in a StatefulShellRoute; second-level screens nest under their opener
**Decision:** The router (AD-012) is a `StatefulShellRoute.indexedStack` with three branches: Biblioteca (`/`), Ensaiar (`/rehearse`), Perfil (`/profile`). Second-level routes are child routes of the screen that opens them (`/songs/:id`, `/songs/:id/studio`, `/rehearse/create`, `/profile/edit`…) with `parentNavigatorKey` = the root navigator, so they cover the bar and system back pops to their parent even when opened directly. Route names did not change; screens keep `goNamed`, except Criar sala from the Detalhe, which is pushed so leaving returns there. `AppShell` sends system back at the Ensaiar or Perfil root to the Biblioteca and turns the tabs' tickers off while a screen covers them (the Ensaiar search stops). Onboarding and the room screens stay top-level.
**Rationale:** Issues #9 and #10 (user, 2026-12-22). Before, every route was flat: system back at any screen closed the app, and the Biblioteca was the only way to reach rooms and Perfil.


### AD-027 — All tracks play through one mixer output (`flutter_soloud`); M4A and AAC play from a WAV copy
**Decision:** The project adds `flutter_soloud` `^5.6.1` (MIT; built without the Ogg/FLAC libraries through `hooks: user_defines`). `MultiTrackAudioEngine` plays every track through the infrastructure port `AudioMixer`, and only `SoloudMixer` imports the package. Resumes and jumps act on all voices in one mixing step; a track with a start delay is scheduled on the mixer's clock. M4A and AAC tracks are decoded once to WAV in `<temp>/playback/` (`PlayableAudioCache`, 1 GB, least recently used first); if that fails the original file plays. `just_audio` stays only for the Studio segment preview. The domain port `AudioPlaybackEngine` did not change.
**Rationale:** User choice (2026-12-30). With one `just_audio` player per track, Android could start two tracks one hardware packet (21 ms) apart on each play, below what the players report, so no correction in the app could see it. The old engine also started delayed tracks at once instead of at their entry. Measured on a Redmi Note 11 from the mixed output, the new one stays on the same sample over pauses and jumps. M4A streamed from disk came back 46-93 ms late after some jumps, even with a wait, hence the WAV copy. Cost: +1.9 MB in the arm64 APK, 52 MB of temporary space per 5 min stereo track, about 1 s to convert it, and a C++ build in `flutter test`. Raw AAC files keep the 23 ms their encoder adds; Alinhar entradas compensates it.
**Pending:** iOS build and sound (CI had no runner on 2026-12-30).
**Device tests:** always with `flutter test --no-uninstall`: without it Flutter removed the installed Cantaê, with its songs, from the test phone.

---

## Handoff

Snapshot 2026-12-19. Phase 5 (UI): every feature below is verified (`validate_state.py` PASS) and merged to `develop`: **theme-tokens**, **library-screen**, **song-detail-screen**, **track-align-screen**, **lyrics-editor**, **solo-player**, **solo-metronome**, **background-audio**, **stabilize-flaky-tests**, **rehearsal-history**, **track-upload**, **fix/phase-5-state-debts**, **room-entry**, **rehearsal-room**, **rehearsal-room-controls**, **room-visitor**, **profile-privacy**, **cantae-package** (pushed up to `9afb077`) and **studio** (merged locally, **not pushed**).

- **room-low-screens** (epic #16, issue #17; merged to `develop` (`a8a81a8`) and pushed): 13 tasks (9 + 4 review fixes), inline.
  - Cantor: current line words kept in view; compact footer turns on when the regular one would scroll (measured); exceptions recorded in UI_SPEC §6.10. Mestre: primary + "Silenciar" in a fixed footer part, the 25-min warning before the requests button, "Trecho recusado" scrolled into view, the scrolling footer keeps one touch target. Network: a peer reset mid-send (Windows 10054) ends the connection quietly; 10/10 full suites green (`stability.log`). `NavPill` hugs its label.
  - User-accepted limits: RLS-02 (320/360×640 200 %, only the top of the words); with the 25-min warning at 200 %, on 320 dp wide screens up to ~760 dp tall and at 360×640 the people list and "Seu naipe" are out of reach until "Manter aberta" (UI_SPEC §6.9).
  - Verifier: 2 iterations, both PASS (report `.specs/features/room-low-screens/validation.md`); candidate lessons L-089, L-090. ui-reviewer round 2: approved, only severity 0–1.
  - Not run on a device: dragging a 33 dp footer, Android font curve, screen reader.

- **mute-listen** (epic #16 step 6, issue #4; merged to `develop` and pushed): 7 tasks (4 + 3 validation fixes), inline.
  - Alinhar entradas: the M/S buttons become one `ListenToggle` per track ("Ouvir"/"Mudo", switch "Som de {naipe}", fixed width); no solo in the row or `TrackAlignNotifier`; muted name in `text2`; delay and button drop below the name together; new instruction text. `MuteSoloToggle` stayed in `MixTrackRow` until 2026-12-30, when the user asked for the same `ListenToggle` in Modo solo; the metronome rows of Modo solo and the rooms share it, and `MuteSoloToggle` and the solo state are gone. `AudioPlaybackEngine.setTrackSolo` has no UI caller left.
  - Verifier: 3 iterations. 1: the all-muted edge case had no test (M14). 2: the fake's `pause()` recorded nothing (M15). 3: PASS, 12/12 requirements, 10/10 mutants, 3227 tests. Report: `.specs/features/mute-listen/validation.md`. ui-reviewer: approved, only severity 1 notes ("Ouvir" reads like an action; isolating one track now takes N−1 taps).

- **studio:** 32 tasks (27 + 5 validation fixes), executed inline in sequence on `feature/phase-5-studio`. Cuts one long recording into per-naipe tracks of a song (UI_SPEC Studio section).
  - Audio cutting via `ffmpeg_kit_flutter_new_audio` behind the `AudioToolkit` port (AD-023); extraction writes to a temp folder and lands in `library/` only when complete; leaving mid-extraction cancels it.
  - Draft per song (source, waveform, segments) persists across restarts, stays out of shares, and is discarded with its song; Detalhe shows a pending-cut banner; route `/studio/:id`; system back asks before leaving.
  - Limits: source ≤ 400 MB and ≤ 60 min (STU-06).
  - Verifier: 3 iterations. Iteration 1: M11/M17/M18 and M20 survived, plus the missing system-back prompt (T28–T30). Iteration 2: the gate was flaky (400 MB hash timeout, wall-clock playhead assertion; T31–T32). Iteration 3: PASS, 65/65 requirements, 10/10 mutants, 3 full runs 2628/2628. Report: `.specs/features/studio/validation.md`.
  - Not run on a device: `integration_test/studio_toolkit_test.dart` (real ffmpeg cut on a phone). Phase 6 must ship an App Bundle or `--split-per-abi` (AD-023, +20.6 MB per ABI).

- **rehearsal-room:** 38 tasks in 9 phases + phase fixes, executed in sequence on `feature/phase-5-rehearsal-room`; merged to `develop` (`73051bc`) and pushed. Replaces the temporary rooms with the Sala do Mestre (§6.9) and the Tela do Cantor (§6.10/§6.10b).
  - User decisions (context.md D1–D6, spec assumptions): start as soon as the master's phone is ready; a singer ready mid-song starts in sync; return within 2 min without approval by proving the previous key (AD-017, amended for half-open sockets); the singer closes a silent connection after 10 s (REH-72); the master sings too (own naipe and mix); change song only stopped or paused; received songs kept read-only; "Pessoas / Letra" tab in the Sala do Mestre.
  - Protocol v2 (AD-015/016): room state sent in each receiver's clock (clock probes every 2 s, 2 s start lead), song manifest, ready, naipe, track requests, room ended, leave; the phase-4 playback commands and `BackgroundAudioHandler` are gone (one `audio_service` handler, `PlaybackRemote`).
  - Presentation: `ActiveRoom` owns `RehearsalHost`/`RehearsalMember`; `MasterRoomNotifier`, `SingerRoomNotifier`, `RoomListening`, `RoomNowPlayingBridge` (lock screen: master = for everyone, singer = silence only); Modo solo closed while in a room; widgets `ParticipantRow`, `MixSlider`, `StatusPill` weak/offline, `NaipeSelector`, `MonoNumbersText`, read-only `PlaybackProgress`, "Próxima é sua" in `LyricView`; Biblioteca shows "O Mestre encerrou a sala." / "Não deu para voltar à sala." (`roomExitNoticeProvider`). UI_SPEC §6.7–6.10b and COMPONENTS.md updated.
  - Bugs fixed red-first in phase 9: every button, `NavPill` and `SegmentedControl` label was read twice by the screen reader (`423c785`); the received song showed in the Biblioteca only after restarting (`e27db8c`). Earlier phases: see `.specs/features/rehearsal-room/reviews.md`.
  - E2E `test/e2e/rehearsal_room_flow_test.dart`: two real controllers through a cutting proxy, shared test clock; prints `[rehearsal-e2e]` lines (same `playAt` on both engines, 2 s lead, same pause position, return without a request, forged messages ignored, end on the Biblioteca).
  - Verifier: PASS at iteration 3 of 3 (report: `.specs/features/rehearsal-room/validation.md`); spec traceability at Verified. Ponytail review of phase 9: `.specs/features/rehearsal-room/reviews.md` (Fase 9).
  - Not run on a device: `docs/device-test-rehearsal-room.md` (≤ 100 ms start difference on two phones, Wi‑Fi drop and return, lock screen).
  - Environment: drive C: had ~90 MB free and `flutter test` hung copying its temp files; runs used `TEMP=D:\tmp_cantae_flutter`. Under full-suite load `rehearsal_member_test` "the first room downloads every file once" timed out once (5 s wait); it passed alone and on the next runs.

- **room-entry:** 29 tasks, executed inline in sequence.
  - User decisions (context.md D1–D7): name asked once and kept on the device; temporary rooms until the full master/singer screens; no Visitante yet; song optional; extend the Phase 3 session (approach A); iOS permission hint in "Nenhuma sala"; **NET-01 kept: the room code is never announced** (tiles show master and song; the code is always typed).
  - Session: JoinRequest v2 with protocol version and name (AD-015); refusal and expiry carry a reason; joiner gets connect-failed / connection-lost / 75 s expiry instead of hanging; `cancelJoin`, `leaveRoom`, `masterConnectionLost`; TXT `m`/`s`/`v`; lost services forgotten; `securityIssue` → permission state.
  - Persistence: schema v6 `local_profile` (device id + room name, AD-014).
  - Platform: Android release manifest gains INTERNET + network/Wi‑Fi/multicast; iOS local network keys; `cantae/system_settings` channel for "Abrir ajustes" (Kotlin compiles; Swift not compiled on Windows).
  - UI: `ActiveRoomNotifier` (one room per device), host/join/member notifiers; `RoomCodeDisplay`, `CodeInput`, `RoomTile`, `JoinRequestRow`, `RoomPersonRow`, `StatusPill.synced`, `TonalButton.semanticLabel`; screens Criar sala, Entrar em sala, both temporary rooms, name sheet, song sheet; UI_SPEC §6.7/§6.8 and COMPONENTS.md updated.
  - Bugs fixed red-first: `TcpSessionTransport.close()` during a pending flush left the socket open (pre-existing, `b39e74d`); merged room-row semantics (`6733ec0`); `close()` on a disposed active room (`f67df1c`); refusal racing the room tick (inside T5).
  - Verifier: author fallback; 58/58 requirements, 73/73 mutants killed, 1177 tests (965 before). Report: `.specs/features/room-entry/validation.md`.
  - Not run on a device: `docs/device-test-room-entry.md` (mDNS, iOS prompt, "Abrir ajustes", release build).

- **track-upload:** 13 tasks, executed inline in sequence.
  - Domain:
    - `CustomNaipe`;
    - `SongTrack.customNaipe/fileName/fileSizeBytes`;
    - song and naipe name rules;
    - audio check by content signature (MP3/ADTS/M4A/WAV) and the 100 MB limit;
    - ports `TrackFilePicker` and `CustomNaipeRepository`.
  - Schema v5: `custom_naipes` table (unique `name_key`) and 3 nullable `song_tracks` columns. The repositories store custom naipes in the song transaction and load them in one batched query.
  - Files:
    - `TrackFileInspector` reads the size, header and streamed SHA-256 inside `Isolate.run`;
    - `TrackFileImporter` copies to `.part`, verifies the hash, renames, and reuses an identical file;
    - `SongTracksSaver` saves in one go and rolls back the copies it created.
  - `file_picker` 13.4.1 behind the port (AD-013); `releaseTemporaryFiles()` clears the Android cache copies after a save.
  - UI:
    - `naipe_labels.dart` is the single naipe → name/badge mapping;
    - `VoicePartBadge.custom` (neutral, initial) and `NaipeBadge`;
    - `SongEditorNotifier`;
    - "Nova música" / "Faixas" screen with the add-naipe sheet, UI_SPEC §6.4;
    - routes `song-create` (`/song-editor`) and `track-upload` (`/song-editor/:id?naipe=`);
    - Biblioteca, Detalhe, Modo solo and Alinhamento open it. Detalhe and Alinhamento list the custom naipes.
  - Verifier: author fallback; 23/23 requirements, 57/57 non-equivalent mutants (U20 re-run, U21 equivalent), 955 tests. Report: `.specs/features/track-upload/validation.md`.
  - Not run on a device: the real system file chooser.

- **rehearsal-history:** 8 tasks + 1 fix, executed inline in sequence.
  - Domain `RehearsalLog` + pure `RehearsalSessionTracker` (playing time only, loop jumps, 60 s minimum).
  - `rehearsal_logs` table (schema v4, FK cascade from songs), `DriftRehearsalRepository`, hand-rolled `uuidV4`.
  - App-scoped `RehearsalRecorder`: saves, marks the song rehearsed, refreshes the Library and the counts. `SoloPlayerNotifier` feeds it via a `state` setter override and records on dispose.
  - Ensaios screen (UI_SPEC §6.16) with `StatTile` (new `monoStat` token), route `/song-history/:id`, detail row "Ensaios anteriores (N)". A received song keeps that row in its own "Ensaios" section (PRD > UI_SPEC).
  - Verifier: author fallback; 19/19 requirements, 39/39 mutants (R8 re-run in generated code), 829 tests. Report: `.specs/features/rehearsal-history/validation.md`.
  - Bug found and fixed red-first: `StatTile` tiles merged into one screen-reader item inside a list item (`39541d9`).
  - Known limit: a rehearsal is lost if the OS kills the app before leaving Modo solo.

- **stabilize-flaky-tests:** the wall-clock "flaky" tests had four root causes; three were production bugs, each fixed with a red-first regression test:
  - `RoomSessionController.dispose()` left the transport subscriptions alive; late frames hit a closed stream (`a32a458`).
  - `TcpSessionTransport.close()/destroy()` kept reading the socket (`1f735b0`).
  - `PlaybackCommandHandler.dispose()` left scheduled Timers running: a handler that left the room still called `engine.playAt` (`ff34073`).
  - `ChunkedFileReceiver.receiveTrack` dropped messages that arrived during the dedup disk check, stalling the transfer (`c308cab`); the check is now injectable.
  - Test-only: two playback handler tests read the phase too early; they now await the published snapshot (`2931a81`, `02623a5`).
  - Evidence: before, 4 of 13 full runs failed; after, 15 of 15 passed (765 tests). Project follows **Gitflow**.

- **background-audio scope:** 9 tasks, executed inline in sequence.
  - **Engine:** `setDucked` (×0.5 on every track, click included); players built with `handleInterruptions: false` (`MultiTrackAudioEngine.defaultPlayer`).
  - **Contracts (domain):** `AudioInterruptions` (pause/duck/headphones) and `PlaybackRemote` (`NowPlaying` out, `RemoteCommand` in), each with a no-op default.
  - **Infrastructure:** `AudioSessionInterruptions`, `CantaeAudioHandler` (the single `audio_service` handler: title, "Modo solo", Tocar/Pausar + seek), `bootstrapBackgroundAudio` (session `.music()`, `AudioService.init`, never throws). `main.dart` runs it before `runApp`. iOS declares `UIBackgroundModes: audio`.
  - **Modo solo:** publishes on ready/play/pause/seek/loop jump/end; lock-screen commands run the in-app paths; stop and leaving clear the notification; interruptions and headphones pause all without auto-resume; duck lowers the volume; toast on return.
- **User decisions:** notification has Tocar/Pausar + the position bar; no device available now, so a device script and an integration test are delivered but not run.
- **Verifier:** standalone fallback by the author (sub-agent blocked by `context-mode`). 19/19 requirements, 34/34 mutants killed in iteration 1, 758 tests. Report: `.specs/features/background-audio/validation.md`.
- **Pending device run (BGA-17):** neither `docs/device-test-background-audio.md` nor `integration_test/background_audio_test.dart` has run on a device. They also cover the solo-metronome T1/T2 fixes, still unverified on a device. The Android 13+ notification permission exemption is an unconfirmed assumption (script step 2).
- **Known debt:**
  - two `audio_service` handlers in the code: only `CantaeAudioHandler` is registered; the phase-4 room `BackgroundAudioHandler` (used by its integration test) must fold into `PlaybackRemote` when the room screens land;
  - `handleInterruptions: false` is not observable under `flutter test`; only the device script (steps 8–9) guards it;
  - no l10n;
  - each `room_session_controller_test` test takes ~5 s when the file runs alone (also on `develop`; the join itself takes ~70 ms); cause not found, no failures.

- **ci-gates** (Phase 6 start; PR #18 merged to `develop`): `.github/workflows/ci.yml` runs format, drift codegen, analyze, layer check, l10n diff and `flutter test` on every PR and push to develop/master, plus osv-scanner and gitleaks. `integration_test/` stays out (needs a device).

- **layout-matrix-coverage** (branch `feature/layout-matrix-coverage`, PR to `develop`): 20 tasks, inline. The 9 screens without `expectLayoutMatrix` now run the 24-combination matrix; `ComingSoonScreen` removed. New `FooterButtonPair` (stacks when a label would be cut, primary below), `prepare` hook in the matrix helper, title caps as `CantaeTypography.titleMaxScale` (1.6) and `pageTitleMaxScale` (1.375). Modo solo error banners moved to the scroll area; a new error jumps the list to the top. Seven real layout cuts fixed red-first.
  - Verifier: 4 iterations (4th approved by the user), final PASS, 30/30 requirements, 3304 tests. ui-reviewer: approved, severity ≤ 1.
  - Known limit: a repeated loop refusal while its banner is open and scrolled away does not jump (T20).

**Next:** device scripts (background audio, file chooser, rooms, Studio toolkit) when a phone is available; Phase 6 remaining: security checklist, platform testing, release build (App Bundle or `--split-per-abi`, AD-023).
