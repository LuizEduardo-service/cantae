# Visitante na sala — Ponytail reviews

Method: `ponytail-review` (correct → safe → load → tested → fast → lean; every finding has a concrete case). One section per phase. Must/Should findings are applied before the next phase.

---

## Phase 1

**Range:** `3668f83..3047917` (T1–T2). Load assumed: one room, up to 8 phones; the access rule runs once per message the master receives.

**What this change does:** The master's session now keeps a room role per person: the role asked for while pending, and the role approved afterwards. A Visitante request is always approved as Visitante, and a Cantor request can be approved as Visitante. The role survives the drop-and-return path and the handover seeding. A pure domain rule decides, from role, audio access and message kind, what the master accepts.

### Should fix

1. **The Build gate's analyzer fails on the new role test** (`test/domain/session/room_session_state_machine_role_test.dart`)
   - **What this is:** Two tests passed `memberRole: MemberRole.singer` and one passed `asVisitor: false`, all equal to the defaults.
   - **Problem:** `avoid_redundant_argument_values` makes `flutter analyze` exit 1, so the phase gate is red.
   - **Fix:** Drop the two redundant `memberRole` arguments (the "no role means Cantor" test already covers the default). Keep `asVisitor: false` with an `ignore` line, because the failure mode "a Visitante request with `asVisitor: false` never becomes Cantor" is named in T1's Done-when.
   - **If we skip it:** CI blocks the branch.
   - **Applied:** see the `refactor(room-visitor)` commit that records this review.

Checked and not findings:
- `approve` passes `memberRole: null` to `copyWith` when `asVisitor` is false, so a Visitante request keeps `visitor` (VIS-10); tested both ways.
- `requestJoin` from an `away` device builds a fresh session with the newly asked role. That path needs a new approval, so the master decides the role again (VIS-12).
- `RoomAccessRules` lets a Visitante without audio send `ready`. A forged `ready` only marks a person the ready count ignores (T7), and no track goes out without `granted`.
- Codes the spec does not name: a Cantor's audio request or cancel gives `room.not-a-visitor`; a cancel with no pending request gives `room.no-audio-request`. Both are dropped without effect.

Verdict: Ship (finding 1 applied).
Not checked: nothing runs the rule yet; T7 wires it into the host.

---

## Phase 2

**Range:** `d2ef1b6..1066d6c` (T3–T6 + one lint cleanup, `f346b88`). Load assumed: one room, up to 8 phones; a join request is decoded once per knock, an access message once per change.

**What this change does:** The join request carries the asked role as one byte after the name, and the protocol is version 4, so a v3 app gets the existing "incompatible" refusal. Three new room messages carry the master's access answer (0x1A) and the Visitante's request and cancel (0x1B, 0x1C). Each person in a handover offer carries its role and grant. The controller sends the role, the master stores it, `approve(asVisitor:)` admits a Cantor as Visitante, and the new master seeds the role from the offer.

No Must or Should findings.

Checked and not findings:
- A v3 request (no role byte) decodes as Cantor, but the master refuses it on the version first, so the default only matters for tests and future versions.
- An unknown role byte asks as Cantor: the master decides the role on approval, so a forged byte cannot raise rights (VIS-12).
- A cut join request never throws out of `tryDecode` (every cut tested); a cut person in a handover offer gives `null` because the offer reader calls `end()` and `oneOf`/`flag` refuse bad bytes.
- `ReturningPerson` carries only the role, not the grant: the grant belongs to the rehearsal host and T9 seeds it through `RehearsalHost.adopt` from the same `HandoverPerson`.
- `ActiveRoomNotifier._takeOver` now maps `p.memberRole`; without it the new master would seed every Visitante as Cantor. The end-to-end check is T23.
- `f346b88` was a `prefer_const_constructors` info in the T3 test, caught before the phase gate.

Verdict: Ship.
Not checked: the role on a real phone pair (T22/T23 run it end to end on loopback).

---

## Phase 3

**Range:** `05a507f..c717783` (T7–T9). Load assumed: one room, up to 8 phones; every message a person sends passes the access rule once; grants and refusals happen a few times per rehearsal.

**What this change does:** The master keeps each person's room role and, for a Visitante, its audio (none, asked, granted). Everyone hears the role before the song data; a Visitante without audio gets the room state without sending "ready", and its forged track requests, naipe choices and handover answers are dropped by `RoomAccessRules`. The master grants or refuses audio (both count as activity), sees who asked, and "N de M prontos" counts only Cantores. On "Passar mestre" Visitantes are not eligible, a pending request is dropped and told, and the new master seeds role and grant.

### Should fix

1. **"Recusar" answered a request the Visitante had already withdrawn** (`lib/data/rehearsal_room/rehearsal_host.dart` `_answerAudio`)
   - **What this is:** `refuseAudio` sets the Visitante back to no audio and sends `RoomAccessMessage(refused)`, which shows "<Mestre> não liberou o áudio." on the Visitante's phone.
   - **Problem:** It ran from any state but `granted`. The Visitante taps "Cancelar pedido" while the Mestre taps "Recusar": the cancel lands first, the row is already "sem áudio", and the refusal still goes out. The Visitante sees a "não liberou" toast for a request it withdrew.
   - **Fix:** A refusal needs an open request; otherwise `room.no-audio-request` and nothing is sent. One guard in the switch.
   - **If we skip it:** A confusing toast in a race the spec calls out (Edge Case cancelar × liberar).
   - **Applied:** see the `fix(room-visitor)` commit that records this review (regression test "Recusar after the cancel sends nothing", red first).

### Nice to have

2. **A cancelled handover still drops pending audio requests** (`rehearsal_host.dart` `handOver` → `_dropAudioRequests`)
   - **What this is:** Before the offer goes out, every pending request is closed and the Visitante told "sem áudio" (VIS-52).
   - **Problem:** If the chosen Cantor refuses or the 10 s pass, the room stays with this master but the requests are gone. The Visitante taps "Pedir áudio" again.
   - **Fix:** Drop the requests in `_completeHandover` instead, and send the new master's state from there. Not done: the design says "antes da oferta", and the cost is one extra tap in a rare case.
   - **If we skip it:** One repeated tap after a failed handover.

Checked and not findings:
- A Visitante with audio who is loading waits for "ready" like a Cantor, so it never gets a playing state before its song loads (`getsState`).
- A forged "ready" from a Visitante without audio only changes a row "N de M prontos" ignores.
- Granting an offline Visitante sets `granted`; the access message goes out on its return (`_sendAccessTo` on connect).
- `room_handover_test.dart` record literals gained the two new `HandoverMember` fields (compile-only, same assertions).

**Handoff to T14/T16:** `MasterRoomNotifier.summaryAt` lists every person with status `loading` as "ainda carregando". A Visitante without audio stays `loading` forever, so the header would read "1 de 1 prontos · Ana ainda carregando". The summary must skip Visitantes (VIS-14). Not reachable yet: no screen admits a Visitante before T12–T16.

Verdict: Ship (finding 1 applied).
Lean: -0 lines possible.
Not checked: behavior on real phones.

---

## Phase 4

**Range:** `d686f90..7a557c2` (T10–T11). Load assumed: one room, up to 8 phones; a Visitante checks its files once per song and sends a request or a cancel a few times per rehearsal.

**What this change does:** A Visitante's phone follows the room without audio: it keeps the song data (for the lyrics) and the room state, but asks for no track, loads nothing and saves nothing. With every file already here it plays the song for that song only; a grant loads the song and every next one at full choir. The phone asks for audio and withdraws the request, and keeps its grant through a drop or a master change.

### Should fix

1. **A request open across a drop showed two different answers** (`lib/data/rehearsal_room/rehearsal_host.dart` `_onParticipant`, connected)
   - **What this is:** On every (re)connect the master sends `RoomAccessMessage`, whose audio is only none, granted or refused.
   - **Problem:** Ana asks for audio, her Wi‑Fi drops for 10 s and she returns. The master still has her as "pediu áudio", but the access message says none, so her card shows "Você está sem áudio". The Mestre sees "Liberar áudio" for a request Ana no longer sees; a "Recusar" then shows a "não liberou" toast for it.
   - **Fix:** On connect, a pending request closes on the master too (same rule as the handover, VIS-52). Four lines.
   - **If we skip it:** The row and the card disagree until someone taps something.
   - **Applied:** see the `fix(room-visitor)` commit that records this review (regression test "a request open when the Visitante drops is closed on both sides on the return", red first).

Checked and not findings:
- A grant that lands while the Visitante is still checking its files is not lost: the check re-reads the access after the file check (`_startPreparing`).
- A Visitante without audio keeps the older song in the engine; room states are not applied while `noAudio`, so the old song never plays with the new song's state (tested, mutation killed).
- `refused` and `none` keep `ownSong`: the master never granted it, and the song is already here.
- `adopt`/`resume` build a Cantor member: only a Cantor can receive or give back the room (VIS-16).
- `MemberLoad.noAudio` hits no exhaustive `switch` in presentation; the Cantor screen compares with `==` only.

Verdict: Ship (finding 1 applied).
Not checked: behavior on real phones.

---

## Phase 5

**Range:** `6e49100..2970071` (T13–T17; **T12 not done**, see below). Load assumed: one master screen, up to 8 rows; rows rebuild on each host view.

**What this change does:** The master sees which role each request asks for and can approve a Cantor request as Visitante, both in Criar sala and in the Sala do Mestre. "Pessoas" shows each Visitante with the "V" badge and its audio state, and answers an audio request from the row; a toast says "<nome> pediu áudio.". The header counts only the Mestre and Cantores, so a Visitante without audio is never "ainda carregando".

### Should fix

1. **A Visitante playing its own copy of the song read "sem áudio"** (`lib/presentation/widgets/participant_row.dart` `_word`)
   - **What this is:** The row word for a Visitante comes from its audio first, then from its load state.
   - **Problem:** Ana enters as Visitante with every file of the song already on her phone (VIS-47). She plays it and sends "ready", but the master never granted audio, so the row says "Visitante · sem áudio" while she hears the song. The Mestre may grant audio she already has.
   - **Fix:** "pronto" wins over the audio words, as "sem rede" does. Two lines.
   - **If we skip it:** The Mestre's list is wrong for everyone who already had the song.
   - **Applied:** see the `fix(room-visitor)` commit that records this review (regression test "a Visitante playing a song it already had reads pronto", red first).

Checked and not findings:
- A Visitante request in either screen offers only "Recusar" and "Aprovar"; the state machine approves it as Visitante (VIS-10).
- "Aprovar Ana" stays an exact screen-reader label next to "Aprovar Ana como visitante", so the existing request tests still find it.
- The grant/refuse results are ignored by the row: a refused grant (already granted, person gone) has nothing to show, and the row updates from the host view.
- `MemberRole` is imported with `show` in the screens: `participant_session.dart` also defines a `ParticipantState` that clashes with the row's enum.

**T12 blocked:** `test/presentation/screens/room_join/room_join_screen_test.dart:182` asserts the footer "Você entra como Cantor.", which VIS-01 replaces with the "Entrar como" control. That test encodes superseded behavior and needs the user's OK before it changes.

**Flaky under load:** `test/e2e/rehearsal_room_controls_flow_test.dart` (loop + 25/30 min) failed once in the full suite; it passed twice alone.

Verdict: Ship (finding 1 applied), after T12.
Not checked: real phones.

---

## Phase 5 (T12)

**Range:** `09b99c9..44f9a23` (T12). Load assumed: one join screen; the role changes a few times before "Entrar".

**What this change does:** Entrar em sala replaces the footer "Você entra como Cantor." with "Entrar como" (Cantor / Visitante), shows the Visitante sentence, and fixes the choice while the request waits. The chosen role goes to the master's join request and to the rehearsal member built for the join, so a Visitante never asks for a track before the master's access message arrives. `SegmentedControl` gets a disabled state (no `onChanged`).

No Must or Should findings.

Checked and not findings:
- "Procurar de novo" rebuilds the state but keeps the role; "Tentar de novo" and "Pedir para entrar de novo" reuse it, so a retry never flips a Visitante to Cantor.
- A Cantor request approved as Visitante starts the member as Cantor; it asks for tracks only after the manifest, and the master's `RoomAccessMessage` arrives before the manifest (T7), so the member is already a Visitante by then.
- `SegmentedControl` callers all pass a non-null `onChanged`; the nullable type changes nothing for them.

### Nice to have

1. **Segments are 36 dp tall** (`lib/presentation/widgets/segmented_control.dart`, height 42 − 2 × 3 padding). Below the 44 dp rule for every use of the shared control, not only "Entrar como". Pre-existing and documented as 38–42 in `COMPONENTS.md`; changing it is a design-system decision, not this feature's.

Verdict: Ship. Build gate green (1984 passed).
Not checked: real phones.

---

## Phase 6

**Range:** `f347134..c235216` (T18–T23). Load assumed: one Visitante phone in a room of up to 8; the screen ticks the position every 250 ms; a few audio requests per rehearsal.

**What this change does:** A Visitante now has its own screen. It shows the room's song, state and time (moving even without a loaded song), the loop, the lyrics without the own-naipe highlight, and an audio card that asks for audio, withdraws the request, shows the grant, the loading, the failure and "Silenciar". The `room-member` route picks the Tela do Visitante or the Tela do Cantor from the role the master approved, and the lock screen shows a Visitante's room only while its audio plays, with Pausar/Tocar silencing this phone. Two end-to-end tests run the Visitante flow and a handover with a Visitante.

No Must or Should findings.

Checked and not findings:
- The card follows `member.current`, not the queued view: a view emitted before "Pedir áudio" can no longer flip the card back to "Você está sem áudio" (caught while writing T18).
- The lock-screen bridge can build the Visitante notifier before its screen listens; toasts wait for the first listener, so "Marina aprovou você como Visitante." is not lost (caught by the T20 test while writing T21).
- Leaving the room: `RoomMemberScreen` keeps the last screen once the room is gone, so the open screen sends its own exit notice; it never flips to the Tela do Cantor on the way out.
- A drop while playing keeps the audio; on the return the Visitante realigns like a Cantor (pause, seek 300 ms ahead, `playAt`), which is REH-49, not a stop.
- `test/presentation/providers/singer_room_notifier_test.dart` "Sair" (REH-56) failed once in the first phase gate with a socket write error under load and passed 3/3 alone and in the rerun (2029 passed). Not touched.

### Nice to have

1. **"Pedir áudio" in the first moments after joining can be undone by the first access message** (`lib/data/rehearsal_room/rehearsal_member.dart` `requestAudio` / `_onAccess`)
   - **What this is:** The master sends the role and audio on connect, before the song data.
   - **Problem:** If Ana taps "Pedir áudio" before that message lands, it arrives after her request and sets her card back to "Você está sem áudio", while Marina sees "pediu áudio". Ana's second tap is ignored as a repeated request until Marina answers.
   - **Fix:** Ignore `requestAudio` until the first access message of the connection arrives (one flag). Not done: the window is the time between the handshake and the next message, so the screen has barely opened.
   - **If we skip it:** A rare stuck "pediu áudio" that the Mestre's answer clears.
2. **The bridge's switch from the Cantor to the Visitante notifier has no test** (`room_now_playing_bridge.dart` `_visitorChanges`). It only runs when the access message lands after the room is active, which loopback cannot order on purpose. Without it the bridge would still work through the shared `RoomListening`, a beat late on the Visitante's card.
3. **`VisitorRoomState` repeats a few getters of `SingerRoomState`** (`timedLyrics`, the pill switch). Two short copies; merging them would tie the two screens together for no gain now.

Verdict: Ship. Build gate green (analyze, format, 2029 tests, layers).
Not checked: real phones.

---

## Phase 7

**Range:** `e050dec..506f410` (T24–T26), docs only.

**What this change does:** UI_SPEC describes "Entrar como" on Entrar em sala, the Visitante rows, audio requests and "Aprovar como visitante" on the Sala do Mestre, and rewrites the Tela do Visitante with every state and text. COMPONENTS documents the role line and "Aprovar como visitante" of `JoinRequestRow` and the `ParticipantRow.visitor` variant. A new device script walks three phones through entry, no audio, the grant, the ≤ 100 ms start, the lock screen, a Wi‑Fi drop and the handover.

Checked: every quoted text in the UI_SPEC and COMPONENTS changes is in `lib/` (the join sentence is split across two string literals); the documented props match `JoinRequestRow` and `ParticipantRow.visitor`.

### Should fix (fixed in `c811e75`)

1. **The device script asked for things the app does not promise** (`docs/device-test-room-visitor.md`, steps 4 and 12)
   - **Problem:** Step 4 held the Visitante's clock to "no máximo 1 s", a bound the spec never sets, so a tester would fail a correct build. Step 12 had Marina refuse audio she had already granted; the row only offers "Recusar" while the request is pending.
   - **Fix:** Step 4 records the difference; step 12 has Ana leave and come back without asking for audio.

Verdict: Ship. Build gate green (analyze, format, 2029 tests, layers).
Not checked: the script on real phones.
