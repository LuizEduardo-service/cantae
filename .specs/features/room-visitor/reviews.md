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
