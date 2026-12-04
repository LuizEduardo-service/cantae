# Visitante na sala (room-visitor) Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

**Ponytail review (same as rehearsal-room-controls):** at the end of each phase, review the phase's diff with the `ponytail-review` method (correct → safe → load → tested → fast → lean; every finding needs a concrete case). "Must fix" and "Should fix" findings are applied before the next phase: a bug gets a red-first regression test in the same commit as its fix (`fix(room-visitor): ...`); a cleanup gets `refactor(room-visitor): ...`. The report goes into `.specs/features/room-visitor/reviews.md`, one section per phase.

**Superseded tests:** a test that encodes behavior this feature changes is changed only after asking the user (memory rule). Known one: `test/domain/session/room_entry_rules_test.dart` pins `roomProtocolVersion` 3; T3 moves it to 4 (approved by the user 2026-12-04). Approved 2026-12-04 for T12: `test/presentation/screens/room_join/room_join_screen_test.dart:182` replaces the footer "Você entra como Cantor." check with the "Entrar como" control check (VIS-01); `SegmentedControl` may gain a disabled state for VIS-04, documented in `COMPONENTS.md`. Any other superseded test still needs asking.

---

**Design**: `.specs/features/room-visitor/design.md`
**Status**: Approved (2026-12-04)

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute. Guidelines found:
> - `AGENTS.md` §5/§7: a widget test per component (states, dark theme, semantics); every screen state; 130 % font; ≥ 44 dp.
> - `CLAUDE.md`: failure-first for isolated systems (failure modes listed in the test file header before the code); E2E for features with a reviewable artifact.
> - AD-005, AD-010; memory: every bug gets a failing regression test in the same commit as its fix.
>
> Sampled (same as rehearsal-room-controls): `test/domain/session/*_test.dart`, `test/data/session/room_rehearsal_message_test.dart`, `test/data/rehearsal_room/rehearsal_host_test.dart`, `test/data/rehearsal_room/rehearsal_member_test.dart`, `test/presentation/providers/master_room_notifier_test.dart`, `test/presentation/screens/room_singer/singer_room_screen_test.dart`, `test/e2e/rehearsal_room_controls_flow_test.dart`, fixtures `room_loopback.dart`, `room_phones.dart`, `recording_audio_engine.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`session/`, `rehearsal_room/`) | unit (failure modes first) | All branches; 1:1 to the VIS ACs the class owns; every role × access × message kind | `test/domain/session/*_test.dart`, `test/domain/rehearsal_room/*_test.dart` | `flutter test test/domain` |
| Data (wire codecs) | unit | Round-trip of every new/extended message, truncated bytes, unknown value, v3 bytes → no exception | `test/data/session/*_message_test.dart` | `flutter test test/data/session` |
| Data (controller, host, member) | integration (loopback TCP + `InMemoryRoomDiscovery` + `RecordingAudioEngine` + injected clock; DB in memory) | Every VIS AC the class owns on the wire, incl. forged / wrong-role / repeated / race paths; bytes sent counted | `test/data/session/*_test.dart`, `test/data/rehearsal_room/*_test.dart` | `flutter test test/data` |
| Presentation (notifiers, bridge) | unit (fake streams or loopback controllers) | Every state, transition, action and toast | `test/presentation/providers/*_test.dart` | `flutter test test/presentation/providers` |
| Presentation (widgets) | widget | Every variant, dark theme, semantics, ≥ 44 dp, 130 % font | `test/presentation/widgets/*_test.dart` | `flutter test test/presentation/widgets` |
| Presentation (screens) | widget (e2e-equivalent) | Every spec state with its text and action, confirmations, role-based routing, both themes, 360 dp at 130 % | `test/presentation/screens/room_*/*_test.dart` | `flutter test test/presentation/screens` |
| Feature flow | widget e2e (real controllers on loopback TCP, in-memory discovery, recording engines, test clock) | Visitante flow (two phones) and handover with a Visitante (three phones); artifact = printed `[visitor-e2e]` / `[visitor-handover-e2e]` lines | `test/e2e/*_test.dart` | `flutter test test/e2e` |
| Docs / device script | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (session, messages, controller, host, member, routing) | `flutter test` |
| Build | After phase completion (before the ponytail review) | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |

Flutter lives at `D:\flutter\bin` (AD-007). C: is nearly full: export `TEMP`/`TMP` to `D:\tmp_cantae_flutter` before `flutter test`.

---

## Execution Plan

Phases run in order; tasks within a phase run in order. Each phase ends with the Build gate and the ponytail review. Every arrow is a direct dependency (cross-phase ones start the line).

### Phase 1: Domain — role and access rules

```
T1
T2
```

### Phase 2: Protocol v4 and session

```
T3
T4
T5
T1 → T6
T3 → T6
T5 → T6
```

### Phase 3: Rehearsal host

```
T2 → T7
T4 → T7
T6 → T7
T7 → T8 → T9
```

### Phase 4: Rehearsal member

```
T7 → T10 → T11
```

### Phase 5: Presentation — entry and the master

```
T6 → T12
T13
T8 → T14
T9 → T14
T15
T14 → T16
T13 → T16
T15 → T16
T13 → T17
T14 → T17
```

### Phase 6: Presentation — the Visitante

```
T11 → T18 → T19 → T20
T18 → T21
T20 → T22
T16 → T22
T22 → T23
```

### Phase 7: Docs

```
T24
T25
T26
```

---

## Task Breakdown

### T1: Member role in the session state machine ✅ Done

**What**: `enum MemberRole { singer, visitor }` and `ParticipantSession.memberRole` (default `singer`, kept by `copyWith`); `requestJoin(..., memberRole)` stores the requested role; `approve(id, now, {asVisitor = false})` admits as `visitor` when `asVisitor` or the request was for Visitante (a Visitante request never becomes Cantor); `seedReturning(..., memberRole)`; a one-line comment on `ParticipantRole` that `visitor` there means "not the master".
**Where**: `lib/domain/session/room_session_state_machine.dart`
**Depends on**: None
**Reuses**: current `requestJoin` / `approve` / `seedReturning`; room-full rule unchanged (Visitantes count, VIS-15)
**Requirement**: VIS-10, VIS-11, VIS-12, VIS-15

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes listed in the test header first: Cantor request approved plain → singer; Cantor request approved as Visitante → visitor; Visitante request approved plain → visitor; Visitante request with `asVisitor: false` never singer; role survives `away` and return; `seedReturning` keeps the role; full room counts Visitantes.
- [x] Gate: `flutter test test/domain/session`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): keep the approved room role in the session`

---

### T2: `RoomAccessRules` ✅ Done

**What**: Pure rule `RoomAccessRules.check(MemberRole, AudioAccess, RoomRequestKind) → Result<Unit, RoomFailure>` with `enum AudioAccess { none, requested, granted }` and `enum RoomRequestKind`, as in the design: Visitante may `ready`, `loadFailed`, `leave`, `probeReply`; `trackRequest` only with `granted` (else `room.visitor-not-allowed`); `naipeChoice` and `handoverAnswer` → `room.visitor-not-allowed`; `audioRequest` → `room.audio-request-pending` / `room.audio-already-granted`; `audioRequestCancel` only with `requested`; a Cantor may all but the audio kinds.
**Where**: `lib/domain/rehearsal_room/room_access_rules.dart`
**Depends on**: None
**Reuses**: `Result`, `RoomFailure`; pattern of `room_entry_rules.dart`
**Requirement**: VIS-41, VIS-42, VIS-43, VIS-44

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes listed first, then the full role × access × kind table asserted (every cell, codes exact).
- [x] `python scripts/check_layers.py` clean (no Flutter import).
- [x] Gate: `flutter test test/domain/rehearsal_room/room_access_rules_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): decide what a Visitante may send`

---

### T3: Role in the join request, protocol v4 ✅ Done

**What**: `JoinRequestMessage.memberRole` as 1 byte after the name (0 = Cantor, 1 = Visitante; missing or unknown → Cantor); `roomProtocolVersion` = 4.
**Where**: `lib/data/session/session_wire_message.dart`
**Depends on**: None
**Reuses**: AD-015 append-at-end pattern
**Requirement**: VIS-03

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip both roles; v3 bytes (no role byte) decode as Cantor; unknown byte → Cantor; truncated bytes → no exception.
- [x] `room_entry_rules_test.dart` version pin moved 3 → 4 (user-approved).
- [x] Gate: `flutter test test/data/session test/domain/session`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): carry the requested role in the join request`

---

### T4: Access and audio-request messages ✅ Done

**What**: `0x1A RoomAccessMessage(MemberRole role, AudioAccessGrant audio)` with `enum AudioAccessGrant { none, granted, refused }`, `0x1B AudioRequestMessage`, `0x1C AudioRequestCancelledMessage` in the room message codec.
**Where**: `lib/data/session/room_application_message.dart`
**Depends on**: None
**Reuses**: `_Writer` / `_Reader`, `oneOf`
**Requirement**: VIS-29, VIS-30, VIS-32, VIS-33

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip each message; out-of-range enum byte, truncated and trailing bytes → `tryDecode` null.
- [x] Gate: `flutter test test/data/session/room_rehearsal_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): add the room access and audio request messages`

---

### T5: Role and grant in the handover offer ✅ Done

**What**: `HandoverPerson.memberRole` and `audioGranted`, written at the end of each person (`_writePerson` / `_readPerson`).
**Where**: `lib/data/session/room_application_message.dart`
**Depends on**: None
**Reuses**: current `HandoverOffer` codec
**Requirement**: VIS-51

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip an offer with a Cantor, a Visitante with and without grant, and the former master; truncated person → null.
- [x] Gate: `flutter test test/data/session/room_rehearsal_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): pass role and audio grant in the handover offer`

---

### T6: Controller — request and approve with a role ✅ Done

**What**: `requestJoin(room, code, {displayName, memberRole})` sends the role; the master's join handling passes it to the state machine; `approve(id, {asVisitor})`; `seedReturning` from a handover offer passes `memberRole`.
**Where**: `lib/data/session/room_session_controller.dart`
**Depends on**: T1, T3, T5
**Reuses**: current join/approve/handover seeding
**Requirement**: VIS-03, VIS-11, VIS-12, VIS-53

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: a Visitante request shows `memberRole: visitor` in the master snapshot; `approve(asVisitor: true)` on a Cantor request → visitor; a return within 2 min keeps the role; a seeded returning person keeps the role.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): request and approve a room role`

---

### T7: Host — role, access and the access gate ✅ Done

**What**: `_Person.role` / `audio`; on connect send `RoomAccessMessage` then the manifest; a Visitante without audio gets the room state without `Ready`; every incoming message goes through `RoomAccessRules.check` (drops logged with the code, no content); `RehearsalPerson.role` / `audio`; "N de M prontos" counts only Mestre and Cantores.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T2, T4, T6
**Reuses**: `_sendManifestTo`, `_sendStateOnTime`, `_onMessage`
**Requirement**: VIS-13, VIS-14, VIS-15, VIS-20, VIS-40, VIS-41, VIS-42, VIS-45

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: Visitante gets access + manifest + state with no Ready; forged track request from a Visitante without grant → 0 track bytes sent; forged naipe, start/pause/loop/metronome and handover answer → state unchanged; ready count ignores Visitantes; "Na sala" counts them.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): follow each person's role and audio on the master`

---

### T8: Host — grant, refuse and the audio request ✅ Done

**What**: Handle `AudioRequestMessage` / `AudioRequestCancelledMessage`; `grantAudio(id)` / `refuseAudio(id)` (`Result`, count as activity, send `RoomAccessMessage`); `audioRequests` stream with the name; a cancel arriving at `granted` is ignored.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T7
**Reuses**: `_departures` stream pattern, `_touch`
**Requirement**: VIS-30, VIS-31, VIS-32, VIS-33, VIS-43, VIS-44

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: request → `requested` + one stream event; repeat → still one; cancel → `none`; grant → access `granted` and track request served; refuse → access `refused` then `none`; grant then late cancel → `granted`; grant resets the idle clock.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): let the master grant or refuse audio`

---

### T9: Host — handover with Visitantes ✅ Done

**What**: Passar mestre lists only Cantores; `RoomHandover` copies `role` and `audio == granted` into `HandoverPerson`; before the offer the old master sends `RoomAccessMessage(none)` to a Visitante with a pending request; `RehearsalHost.adopt` seeds `_Person.role` / `audio` (pending → none).
**Where**: `lib/data/rehearsal_room/room_handover.dart`
**Depends on**: T8
**Reuses**: AD-018 handover path
**Requirement**: VIS-16, VIS-51, VIS-52

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback (three devices): a Visitante is not eligible; after the handover the Visitante with grant is `granted` on the new host and its track request is served; a pending request ends as `none` on both sides.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): keep Visitantes and their audio across a handover`

---

### T10: Member — follow the room as a Visitante ✅ Done

**What**: `_role` (requested, corrected by `RoomAccessMessage`) and `_audio` (`VisitorAudio`); `MemberLoad.noAudio`; `_startPreparing` for a Visitante without grant: all files here → load as `ownSong`, else `noAudio` with no `TrackRequest`; `RoomAccessMessage(granted)` re-prepares; `refused` → `none` + one-shot signal; a Cantor approved as Visitante sets the one-shot signal; a new song resets `ownSong` to `none` and keeps a grant; `RehearsalMemberView.visitor` / `audio`.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T7
**Reuses**: `_receiveMissing`, `_loadSong`, `ReceivedSongStore`
**Requirement**: VIS-05, VIS-06, VIS-32, VIS-34, VIS-36, VIS-37, VIS-40, VIS-45, VIS-46, VIS-47, VIS-49, VIS-50

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: Visitante without files → `noAudio`, 0 track requests, nothing in the library; with all hashes on disk → plays, 0 requests; with some → `noAudio`; grant → loads and stores read-only; next song loads without a request; engine gains all 1 (coro completo); Cantor never reaches `noAudio`.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): follow the room as a Visitante without audio`

---

### T11: Member — ask for audio, return and handover ✅ Done

**What**: `requestAudio()` / `cancelAudioRequest()` (send 0x1B/0x1C, state changes at once); after a return within 2 min or a master change the access message from the (new) master restores role and grant.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T10
**Reuses**: `_send`, `_returnToRoom`, `_onMasterChanged`
**Requirement**: VIS-29, VIS-30, VIS-38, VIS-51, VIS-52, VIS-53

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: request → `requested`; cancel → `none`; drop + return keeps `granted` and keeps playing while offline; handover keeps `granted`, pending → `none`.
- [x] Gate: `flutter test` (full)

**Tests**: integration
**Gate**: full
**Commit**: `feat(room-visitor): ask the master for audio`

---

### T12: Entrar em sala — "Entrar como" ✅ Done

**What**: `JoinRoomNotifier.memberRole` (default Cantor, passed to `requestJoin`); `RoomJoinScreen` replaces "Você entra como Cantor." with the `SegmentedControl` "Entrar como" (Cantor / Visitante), the Visitante sentence, disabled while waiting.
**Where**: `lib/presentation/screens/room_join/room_join_screen.dart`
**Depends on**: T6
**Reuses**: `SegmentedControl`, `JoinRoomNotifier`
**Requirement**: VIS-01, VIS-02, VIS-03, VIS-04

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget: default Cantor; Visitante shows the sentence; the request carries the role; disabled while waiting; both themes; 130 % font; semantics as radio/tab.
- [x] Gate: `flutter test test/presentation`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): choose Cantor or Visitante when joining`

---

### T13: `JoinRequestRow` with the role ✅ Done

**What**: Prop `memberRole` ("quer entrar como Cantor/Visitante") and `onApproveAsVisitor` ("Aprovar como visitante", only for Cantor requests; three buttons wrap on narrow width, each ≥ 44 dp).
**Where**: `lib/presentation/widgets/join_request_row.dart`
**Depends on**: None
**Reuses**: `TonalButton`
**Requirement**: VIS-08, VIS-09, VIS-10

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget: both roles; Visitante request has no "Aprovar como visitante"; 360 dp at 130 % no overflow; ≥ 44 dp; semantics "Aprovar Marina como visitante"; dark theme.
- [x] Gate: `flutter test test/presentation/widgets/join_request_row_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): show the requested role and approve as Visitante`

---

### T14: Master notifiers — approve as Visitante, grant and refuse ✅ Done

**What**: `HostRoomNotifier.approve(id, {asVisitor})`, `MasterRoomNotifier.approve(id, {asVisitor})`, `grantAudio(id)`, `refuseAudio(id)`, toast "<nome> pediu áudio." from `audioRequests`, Passar mestre candidates without Visitantes.
**Where**: `lib/presentation/providers/master_room_notifier.dart`
**Depends on**: T8, T9
**Reuses**: current approve / toast plumbing
**Requirement**: VIS-11, VIS-16, VIS-31, VIS-32, VIS-33

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Provider tests: each action reaches the host/controller; toast once per request; candidates exclude Visitantes; `HostRoomNotifier` approve as Visitante.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): let the master approve as Visitante and answer audio requests`

---

### T15: `ParticipantRow` — Visitante variant ✅ Done

**What**: `role` visitor: `VoicePartBadge.visitor`, "Visitante · sem áudio / pediu áudio / carregando / pronto / falha ao carregar / sem rede"; with "pediu áudio", "Recusar" and "Liberar áudio" below; semantics "Ana, Visitante, pediu áudio".
**Where**: `lib/presentation/widgets/participant_row.dart`
**Depends on**: None
**Reuses**: `VoicePartBadge`, `TonalButton`
**Requirement**: VIS-13, VIS-31

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget: every Visitante state text; buttons only with "pediu áudio"; ≥ 44 dp; dark theme; 130 % font; Cantor rows unchanged.
- [x] Gate: `flutter test test/presentation/widgets/participant_row_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): show Visitantes in the people list`

---

### T16: Sala do Mestre — Visitantes and audio requests ✅ Done

**What**: "Pedidos para entrar" sheet uses the role and "Aprovar como visitante"; "Pessoas" shows Visitante rows with grant/refuse; the toast; summary counts only singers.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T13, T14, T15
**Reuses**: existing sheet and tab
**Requirement**: VIS-08, VIS-09, VIS-11, VIS-13, VIS-14, VIS-31

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: approve as Visitante from the sheet; Visitante row grant/refuse; toast; "N de M prontos" without Visitantes; dark theme.
- [x] Gate: `flutter test test/presentation/screens/room_master`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): handle Visitantes in the Sala do Mestre`

---

### T17: Criar sala — approve as Visitante ✅ Done

**What**: The join requests on Criar sala use the role and "Aprovar como visitante"; the people list shows " · Visitante".
**Where**: `lib/presentation/screens/room_create/room_create_screen.dart`
**Depends on**: T13, T14
**Reuses**: `JoinRequestRow`, `RoomPersonRow`
**Requirement**: VIS-08, VIS-09, VIS-11

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: both request roles; approve as Visitante; "Ana · Visitante".
- [x] Gate: `flutter test test/presentation/screens/room_create`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): approve as Visitante while creating the room`

---

### T18: `VisitorRoomNotifier` ✅ Done

**What**: State (`view`, `listening` with naipe `null`, `masterName`, `ended`), position tick, actions `requestAudio`, `cancelAudioRequest`, `toggleSilence`, `leave`; toasts VIS-06, VIS-33, VIS-35; exit notices as the singer.
**Where**: `lib/presentation/providers/visitor_room_notifier.dart`
**Depends on**: T11
**Reuses**: `SingerRoomNotifier` shape, `RoomListening`, `roomExitNoticeProvider`
**Requirement**: VIS-06, VIS-27, VIS-29, VIS-30, VIS-33, VIS-35

**Tools**: MCP: NONE · Skill: `flutter-widget-performance`

**Done when**:
- [x] Provider tests on loopback controllers: every action, every toast once, exit notices, position follows the room without a loaded song.
- [x] Gate: `flutter test test/presentation/providers`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): add the Visitante room state`

---

### T19: `VisitorRoomScreen` ✅ Done

**What**: Top (Sair, `StatusPill`), header (song, "Sala de <Mestre> · tocando/pausado/parado m:ss", "Aguardando o Mestre escolher a música", "Repetindo trecho"), audio card (sem áudio / pedido enviado / liberado + carregando / já tem / falha + "Tentar de novo" / Silenciar), `LyricView` without own naipe, no-lyrics text, fixed footer sentence, leave `ConfirmSheet`.
**Where**: `lib/presentation/screens/room_visitor/visitor_room_screen.dart`
**Depends on**: T18
**Reuses**: `StatusPill`, `LyricView`, `InlineBanner`, `PrimaryButton`, `TonalButton`, `ConfirmSheet`, `MonoNumbersText`
**Requirement**: VIS-17, VIS-18, VIS-19, VIS-20, VIS-21, VIS-22, VIS-23, VIS-24, VIS-25, VIS-26, VIS-28, VIS-29, VIS-32, VIS-35, VIS-37, VIS-48

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Screen tests: every state with its exact text; one primary action; no naipe/mix/loop/playback control; both themes; 360 dp at 130 %; ≥ 44 dp; status as live region.
- [x] Gate: `flutter test test/presentation/screens/room_visitor`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(room-visitor): add the Tela do Visitante`

---

### T20: `room-member` picks the screen by role ✅ Done

**What**: `RoomMemberScreen` shows `VisitorRoomScreen` when `view.visitor`, else `SingerRoomScreen`; the router builds it.
**Where**: `lib/presentation/screens/room_member/room_member_screen.dart`
**Depends on**: T19
**Reuses**: `activeRoomProvider`
**Requirement**: VIS-05, VIS-06, VIS-07

**Tools**: MCP: NONE · Skill: `flutter-routing`

**Done when**:
- [x] Screen tests: Visitante → Tela do Visitante; Cantor → Tela do Cantor; Cantor approved as Visitante switches with the toast.
- [x] Gate: `flutter test` (full)

**Tests**: widget
**Gate**: full
**Commit**: `feat(room-visitor): open the screen of the approved role`

---

### T21: Lock screen for a Visitante with audio ✅ Done

**What**: `RoomNowPlayingBridge` follows `visitorRoomProvider` for a Visitante: song + "Sala de <Mestre>" while audio plays; Pausar/Tocar silence or restore here; nothing without audio.
**Where**: `lib/presentation/providers/room_now_playing_bridge.dart`
**Depends on**: T18
**Reuses**: current member branch
**Requirement**: VIS-39

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Provider tests: Visitante with audio shows the notification and toggles silence; without audio none; Cantor unchanged.
- [x] Gate: `flutter test test/presentation/providers/room_now_playing_bridge_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(room-visitor): show the room on the lock screen for a Visitante`

---

### T22: E2E — Visitante flow ✅ Done

**What**: Two phones on loopback: join as Visitante, approve; song + start → Visitante header/lyrics follow, 0 track bytes; forged track request / naipe / command ignored; "Pedir áudio" → "Liberar áudio" → same `playAt` on both engines; next song loads without request; prints `[visitor-e2e]` lines.
**Where**: `test/e2e/visitor_flow_test.dart`
**Depends on**: T20, T16
**Reuses**: `room_phones.dart`, `room_loopback.dart`, `RecordingAudioEngine`
**Requirement**: VIS-01, VIS-05, VIS-20, VIS-32, VIS-34, VIS-36, VIS-40, VIS-41, VIS-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] E2E passes and prints the artifact lines.
- [x] Gate: `flutter test` (full)

**Tests**: e2e
**Gate**: full
**Commit**: `test(room-visitor): run the Visitante flow end to end`

---

### T23: E2E — handover with a Visitante ✅ Done

**What**: Three phones: Mestre, Cantor, Visitante with audio; Passar mestre to the Cantor; the Visitante keeps playing, returns without a request and shows as Visitante "pronto" on the new Mestre; prints `[visitor-handover-e2e]` lines.
**Where**: `test/e2e/visitor_handover_flow_test.dart`
**Depends on**: T22
**Reuses**: `master_handover_flow_test.dart` setup
**Requirement**: VIS-16, VIS-51, VIS-53

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] E2E passes and prints the artifact lines.
- [x] Gate: `flutter test` (full)

**Tests**: e2e
**Gate**: full
**Commit**: `test(room-visitor): pass the master with a Visitante in the room`

---

### T24: UI_SPEC ✅ Done

**What**: §6.8 "Entrar como"; §6.9 Visitante rows, audio request and "Aprovar como visitante"; §6.11 rewritten with every state and text.
**Where**: `docs/design/UI_SPEC.md`
**Depends on**: None
**Reuses**: -
**Requirement**: VIS-01, VIS-13, VIS-17

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Texts match the spec and the screens verbatim.
- [x] Gate: build

**Tests**: none
**Gate**: build
**Commit**: `docs(room-visitor): describe the Visitante screens in the UI spec`

---

### T25: COMPONENTS ✅ Done

**What**: `JoinRequestRow` (role, "Aprovar como visitante") and `ParticipantRow` (Visitante variant).
**Where**: `docs/design/COMPONENTS.md`
**Depends on**: None
**Reuses**: -
**Requirement**: VIS-08, VIS-13

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Props and texts match the widgets.
- [x] Gate: build

**Tests**: none
**Gate**: build
**Commit**: `docs(room-visitor): document the Visitante variants of the room rows`

---

### T26: Device test script ✅ Done

**What**: Steps for two/three physical phones: join as Visitante, 0 audio, grant, ≤ 100 ms start difference, lock screen, Wi‑Fi drop and return, handover.
**Where**: `docs/device-test-room-visitor.md`
**Depends on**: None
**Reuses**: `docs/device-test-rehearsal-room-controls.md` format
**Requirement**: VIS-34, VIS-38, VIS-39

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Script written with expected results per step.
- [x] Gate: build

**Tests**: none
**Gate**: build
**Commit**: `docs(room-visitor): add the Visitante device test script`

---

### T27: Fix — test the Visitante's room click, pause and loop ✅ Done

**What**: Validation Fix 1. A Visitante with audio hears the click while the master has the metronome on and stops hearing it when it is off; in the E2E, Ana's engine follows the master's pause and loop.
**Where**: `test/presentation/providers/visitor_room_notifier_test.dart`, `test/e2e/visitor_flow_test.dart`
**Depends on**: None
**Reuses**: `FakeClickTrackBuilder`, `RoomPhone`
**Requirement**: VIS-34

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] M10 (no `setRoomMetronome` in `VisitorRoomNotifier`) turns the new notifier test red.
- [x] Gate: `flutter test test/presentation/providers/visitor_room_notifier_test.dart test/e2e/visitor_flow_test.dart`

**Tests**: unit, e2e
**Gate**: quick
**Commit**: `test(room-visitor): assert the Visitante hears the click`

---

### T28: Fix — loop caption times in Geist Mono ✅ Done

**What**: Validation Fix 2. The `0:41` and `1:12` of "Repetindo trecho 0:41–1:12" use `fontFamily == 'Geist Mono'`.
**Where**: `test/presentation/screens/room_visitor/visitor_room_screen_test.dart`
**Depends on**: None
**Reuses**: the header's Geist Mono check in the same file
**Requirement**: VIS-21

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Gate: `flutter test test/presentation/screens/room_visitor`

**Tests**: widget
**Gate**: quick
**Commit**: `test(room-visitor): assert the loop times are in Geist Mono`

---

### T29: Fix — "Pedir áudio" before the first access message ✅ Done

**What**: Validation Fix 3. A request tapped before the master's access message after a (re)connect waits on the device and goes out with that message, so the card and the master's row agree; a cancel before it sends nothing. A request already sent and dropped on handover still returns to none (VIS-52).
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`, `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`
**Depends on**: None
**Reuses**: the host's access message on every connect
**Requirement**: VIS-29, VIS-30, VIS-52

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Regression test red first (card `none`, master row `requested`), green after the fix.
- [x] Gate: `flutter test test/data/rehearsal_room test/e2e`

**Tests**: integration
**Gate**: quick
**Commit**: `fix(room-visitor): hold an early audio request until the access`

---

### T30: Fix — lock screen for a Cantor request approved as Visitante ✅ Done

**What**: Validation Fix 4. The bridge follows Ana as a Cantor first and switches when she is approved as Visitante: with audio, Pausar silences this phone only while the master keeps playing. No bug found; a mutant that drops the switch turns the test red.
**Where**: `test/presentation/providers/room_now_playing_bridge_test.dart`
**Depends on**: None
**Reuses**: the "on a Visitante" group
**Requirement**: VIS-06, VIS-39

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Gate: `flutter test test/presentation/providers/room_now_playing_bridge_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `test(room-visitor): cover the lock screen after a role switch`

---

### T31: Fix — VIS-42 wording ✅ Done

**What**: Validation Fix 5, approved by the user. A forged control or room-state message from a Visitante is dropped and the room state is unchanged; `room.visitor-not-allowed` stays only for the naipe and handover answers (the domain rule). Traceability points at the tests that assert the unchanged state.
**Where**: `.specs/features/room-visitor/spec.md`
**Depends on**: None
**Reuses**: REH-15
**Requirement**: VIS-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Gate: build

**Tests**: none
**Gate**: build
**Commit**: `docs(room-visitor): reword VIS-42 to the observable outcome`

---

### T32: Fix — cancel before the first access message ✅ Done

**What**: Validation iteration 2, R3. "Pedir áudio" then "Cancelar pedido" before the master's first access message: the card and the master's row stay on none, and neither a request nor a cancel reaches the master.
**Where**: `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`
**Depends on**: T29
**Reuses**: the early-tap listener of the T29 test
**Requirement**: VIS-30

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] A mutant that keeps the held request on cancel turns the test red.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_visitor_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `test(room-visitor): cancel an audio request held before access`

---

### T33: Fix — the request hold re-arms after a drop ✅ Done

**What**: Validation iteration 2, R4. "Pedir áudio" while offline waits on the device and goes out after the return's access message: the card and the master's row are both on "requested", with one request.
**Where**: `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`
**Depends on**: T29
**Reuses**: the drop with the blocked proxy from the VIS-38 test
**Requirement**: VIS-29

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] A mutant that keeps `_accessKnown` across the return turns the test red.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_visitor_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `test(room-visitor): hold an audio request made while offline`

---

## Phase Execution Map

```
Phase 1 → Phase 2 → Phase 3 → Phase 4 → Phase 5 → Phase 6 → Phase 7

Phase 1:  T1, T2
Phase 2:  T3, T4, T5, T6
Phase 3:  T7, T8, T9
Phase 4:  T10, T11
Phase 5:  T12, T13, T14, T15, T16, T17
Phase 6:  T18, T19, T20, T21, T22, T23
Phase 7:  T24, T25, T26
```

Order inside each phase follows the phase diagrams above.

Batches (~7 tasks, whole phases): A = Phases 1–3 (T1–T9), B = Phases 4–5 (T10–T17), C = Phases 6–7 (T18–T26).

---

## Task Granularity Check

| Task | Scope | Status |
| --- | --- | --- |
| T1 | state machine (one file) + enum on the entity it owns | ✅ cohesive |
| T2 | one pure rule | ✅ |
| T3–T5 | one codec change each | ✅ |
| T6 | controller | ✅ |
| T7–T8 | host: gate, then grant/refuse | ✅ |
| T9 | handover + adopt seeding | ⚠️ 2 related files, one behavior |
| T10–T11 | member: follow, then ask | ✅ |
| T12 | join screen + its notifier field | ⚠️ cohesive |
| T13, T15 | one widget each | ✅ |
| T14 | master notifiers (host + master approve share the shape) | ⚠️ cohesive |
| T16, T17, T19, T20 | one screen each | ✅ |
| T18, T21 | one provider each | ✅ |
| T22, T23 | one E2E each | ✅ |
| T24–T26 | one doc each | ✅ |

---

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| --- | --- | --- | --- |
| T1 | None | — | ✅ |
| T2 | None | — | ✅ |
| T3 | None | — | ✅ |
| T4 | None | — | ✅ |
| T5 | None | — | ✅ |
| T6 | T1, T3, T5 | T1, T3, T5 → T6 | ✅ |
| T7 | T2, T4, T6 | T2, T4, T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | T8 | T8 → T9 | ✅ |
| T10 | T7 | T7 → T10 | ✅ |
| T11 | T10 | T10 → T11 | ✅ |
| T12 | T6 | T6 → T12 | ✅ |
| T13 | None | — | ✅ |
| T14 | T8, T9 | T8, T9 → T14 | ✅ |
| T15 | None | — | ✅ |
| T16 | T13, T14, T15 | T13, T14, T15 → T16 | ✅ |
| T17 | T13, T14 | T13, T14 → T17 | ✅ |
| T18 | T11 | T11 → T18 | ✅ |
| T19 | T18 | T18 → T19 | ✅ |
| T20 | T19 | T19 → T20 | ✅ |
| T21 | T18 | T18 → T21 | ✅ |
| T22 | T20, T16 | T20, T16 → T22 | ✅ |
| T23 | T22 | T22 → T23 | ✅ |
| T24–T26 | None | — | ✅ |
| T27 | None | — | ✅ |
| T28 | None | — | ✅ |
| T29 | None | — | ✅ |
| T30 | None | — | ✅ |
| T31 | None | — | ✅ |
| T32 | T29 | — | ✅ |
| T33 | T29 | — | ✅ |

---

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| --- | --- | --- | --- | --- |
| T1, T2 | Domain | unit | unit | ✅ |
| T3–T5 | Data (wire codecs) | unit | unit | ✅ |
| T6–T11 | Data (controller, host, member) | integration | integration | ✅ |
| T12 | Presentation (screen + notifier) | widget | widget | ✅ |
| T13, T15 | Presentation (widgets) | widget | widget | ✅ |
| T14, T18, T21 | Presentation (notifiers, bridge) | unit | unit | ✅ |
| T16, T17, T19, T20 | Presentation (screens) | widget | widget | ✅ |
| T22, T23 | Feature flow | e2e | e2e | ✅ |
| T24–T26 | Docs | none | none | ✅ |

---

## Requirement → Task map

| Requirement | Tasks |
| --- | --- |
| VIS-01–04 | T12, T3, T22, T24 |
| VIS-05–07 | T10, T20, T22, T30 |
| VIS-08–10 | T13, T16, T17, T1, T25 |
| VIS-11–12 | T1, T6, T14, T16, T17 |
| VIS-13–15 | T7, T15, T16, T1 |
| VIS-16 | T9, T14, T23 |
| VIS-17–27 | T19, T18, T7 (VIS-20), T28 |
| VIS-28–39 | T4, T8, T10, T11, T18, T19, T21, T22, T27, T29, T30, T32, T33 |
| VIS-40–46 | T2, T7, T8, T10, T22, T31 |
| VIS-47–50 | T10, T19 |
| VIS-51–53 | T5, T6, T9, T11, T23, T29 |
