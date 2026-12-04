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
