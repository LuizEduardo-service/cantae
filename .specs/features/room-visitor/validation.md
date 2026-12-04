# Visitante na sala Validation

**Date**: 2026-12-04
**Spec**: `.specs/features/room-visitor/spec.md`
**Diff range**: `0877b49..dea6cd4` (46 commits, including validation and lessons commits). Iteration 2 re-verifies the fixes in `6b72b96..dea6cd4`.
**Verifier**: independent sub-agent (author ≠ verifier)
**Iteration**: 2 of 3 (fix → re-verify loop)
**Verdict**: FAIL ❌

The fixes close every iteration 1 gap: VIS-34, VIS-21, the early-request race, the bridge switch and VIS-42. All 53 ACs now have spec-anchored evidence. The verdict is still FAIL because the fix for the early-request race (`a5e0c0b`) adds two behaviors that no test exercises. Mutants R3 and R4 both survived.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T26 | ✅ Done | No open box in `tasks.md` |
| Fix tasks (iteration 1) | ✅ Done | `c061f52` VIS-34, `e91b6ab` VIS-21, `a5e0c0b` early request, `e5c9a4b` bridge switch, `dea6cd4` VIS-42 wording (user-approved) |

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/`. Lines are at `dea6cd4`.

### P1: Entrar como Visitante

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-01 | "Entrar como" Cantor/Visitante, Cantor selected; footer gone | `presentation/screens/room_join/room_join_screen_test.dart:213` - `isSelected == Tristate.isTrue`; `:209` - footer `findsNothing` | ✅ PASS |
| VIS-02 | Visitante sentence shown | `presentation/screens/room_join/room_join_screen_test.dart:229` | ✅ PASS |
| VIS-03 | Request carries the chosen role | `e2e/visitor_flow_test.dart:133` - `pending()!.memberRole == MemberRole.visitor`; `presentation/providers/join_room_notifier_test.dart:330`; `data/session/room_session_controller_role_test.dart:84` | ✅ PASS |
| VIS-04 | Control disabled while waiting | `presentation/screens/room_join/room_join_screen_test.dart:249` - `isEnabled == Tristate.isFalse`; `presentation/providers/join_room_notifier_test.dart:343` | ✅ PASS |
| VIS-05 | Approved as Visitante opens the Tela do Visitante | `e2e/visitor_flow_test.dart:161` - `find.byType(VisitorRoomScreen), findsOneWidget`; `presentation/screens/room_member/room_member_screen_test.dart:79` | ✅ PASS |
| VIS-06 | Toast "<Mestre> aprovou você como Visitante." | `presentation/screens/room_member/room_member_screen_test.dart:109`; `presentation/providers/visitor_room_notifier_test.dart:383` - once | ✅ PASS |
| VIS-07 | Approved as Cantor opens the Tela do Cantor | `presentation/screens/room_member/room_member_screen_test.dart:95` | ✅ PASS |

### P1: Mestre aprova e vê Visitantes

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-08 | "quer entrar como Cantor/Visitante" | `presentation/widgets/join_request_row_test.dart:182`; `presentation/screens/room_master/master_room_screen_test.dart:1186` | ✅ PASS |
| VIS-09 | Three actions for a Cantor request, each ≥ 44 dp | `presentation/widgets/join_request_row_test.dart:174` - `['reject','approve','visitor']`; `:222-223` - `>= CantaeSpacing.minTouchTarget` | ✅ PASS |
| VIS-10 | Visitante request: only Recusar/Aprovar; Aprovar admits as Visitante | `presentation/widgets/join_request_row_test.dart:183`; `domain/session/room_session_state_machine_role_test.dart:93` | ✅ PASS |
| VIS-11 | "Aprovar como visitante" admits as Visitante | `domain/session/room_session_state_machine_role_test.dart:72`; `data/session/room_session_controller_role_test.dart:112`; `presentation/providers/master_room_notifier_visitor_test.dart:111` | ✅ PASS |
| VIS-12 | Role is the one the Mestre approved | `data/rehearsal_room/rehearsal_host_visitor_test.dart:152`; `domain/session/room_session_state_machine_role_test.dart:105` | ✅ PASS |
| VIS-13 | "V" + "Visitante · <estado>", six states | `presentation/widgets/participant_row_test.dart:243`, `:247` | ✅ PASS |
| VIS-14 | "N de M prontos" counts only Mestre and Cantores | `data/rehearsal_room/rehearsal_host_visitor_test.dart:260`; `presentation/providers/master_room_notifier_visitor_test.dart:182`; `presentation/screens/room_master/master_room_screen_test.dart:1240` | ✅ PASS |
| VIS-15 | "Na sala · N de 8" and the limit include Visitantes | `presentation/screens/room_master/master_room_screen_test.dart:1258`; `domain/session/room_session_state_machine_role_test.dart:150` | ✅ PASS |
| VIS-16 | `PassMasterSheet` lists no Visitante | `presentation/providers/master_room_notifier_visitor_test.dart:181`; `data/rehearsal_room/rehearsal_host_handover_visitor_test.dart:119`; `e2e/visitor_handover_flow_test.dart:146` | ✅ PASS |

### P1: Tela do Visitante

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-17 | "Sair" + `StatusPill` "Visitante" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:203-204` | ✅ PASS |
| VIS-18 | "Conexão fraca" / "× Sem rede" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:419`, `:423` | ✅ PASS |
| VIS-19 | "Sala de <Mestre>" + "Aguardando o Mestre escolher a música" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:207` | ✅ PASS |
| VIS-20 | tocando/pausado/parado, Geist Mono, follows the room | `presentation/screens/room_visitor/visitor_room_screen_test.dart:234`, `:241`; `e2e/visitor_flow_test.dart:189` | ✅ PASS |
| VIS-21 | "Repetindo trecho 0:41–1:12", times in Geist Mono | `presentation/screens/room_visitor/visitor_room_screen_test.dart:255`; `:267` - `fontFamily == 'Geist Mono'` for `0:41` and `1:12` (killed F1) | ✅ PASS |
| VIS-22 | Lyrics follow the room, no "Próxima é sua" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:280` | ✅ PASS |
| VIS-23 | "Esta música não tem letra sincronizada." | `presentation/screens/room_visitor/visitor_room_screen_test.dart:291` | ✅ PASS |
| VIS-24 | Fixed sentence | `presentation/screens/room_visitor/visitor_room_screen_test.dart:210` | ✅ PASS |
| VIS-25 | No naipe, mix, metronome, loop or playback control | `presentation/screens/room_visitor/visitor_room_screen_test.dart:308-322` | ✅ PASS |
| VIS-26 | `ConfirmSheet` texts; confirm leaves to the Biblioteca | `presentation/screens/room_visitor/visitor_room_screen_test.dart:434`, `:441` | ✅ PASS |
| VIS-27 | Room end: Biblioteca with the Cantor's toasts | `presentation/providers/visitor_room_notifier_test.dart:404`; `:169-177`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:459` | ✅ PASS |

### P1: Pedir e liberar áudio

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-28 | "Você está sem áudio" + primary "Pedir áudio" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:331` | ✅ PASS |
| VIS-29 | One request sent; "Pedido enviado" + "Cancelar pedido" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:443` - one request after two taps; `:508-509` - an early tap: card and master row both `requested`, one request (killed R1, R2); `presentation/screens/room_visitor/visitor_room_screen_test.dart:340` | ✅ PASS (see gap 1, gap 2) |
| VIS-30 | Cancel: card and master row back to "sem áudio" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:456`; `presentation/providers/visitor_room_notifier_test.dart:278` | ✅ PASS (see gap 1) |
| VIS-31 | Row "pediu áudio" + toast "<nome> pediu áudio." | `presentation/providers/master_room_notifier_visitor_test.dart:136`; `presentation/screens/room_master/master_room_screen_test.dart:1208` | ✅ PASS |
| VIS-32 | Grant loads; "Áudio liberado" + "Carregando a música…" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:274`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:356`; `e2e/visitor_flow_test.dart:253` | ✅ PASS |
| VIS-33 | Refusal: "sem áudio" + "<Mestre> não liberou o áudio." | `presentation/providers/visitor_room_notifier_test.dart:295`; `data/rehearsal_room/rehearsal_member_visitor_test.dart:388` | ✅ PASS |
| VIS-34 | Same volume, in sync (start, pause, loop), room click when the metronome is on | `e2e/visitor_flow_test.dart:274` same start instant; `:288` Ana's engine pauses; `:311-312` loop seek and same `playAt` on both; `data/rehearsal_room/rehearsal_member_visitor_test.dart:288` volumes 1.0; `presentation/providers/visitor_room_notifier_test.dart:346` click on, `:353` click off (killed M10) | ✅ PASS |
| VIS-35 | Toggle + toasts | `presentation/providers/visitor_room_notifier_test.dart:323`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:377` | ✅ PASS |
| VIS-36 | Next song without a new request | `data/rehearsal_room/rehearsal_member_visitor_test.dart:310`; `e2e/visitor_flow_test.dart:326` | ✅ PASS |
| VIS-37 | "Não deu para carregar a música." + "Tentar de novo" | `presentation/providers/visitor_room_notifier_test.dart:366`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:412` | ✅ PASS |
| VIS-38 | Audio plays through a network loss | `data/rehearsal_room/rehearsal_member_visitor_test.dart:531` | ✅ PASS |
| VIS-39 | Lock screen: song + "Sala de <Mestre>"; Pausar/Tocar this phone only | `presentation/providers/room_now_playing_bridge_test.dart:267`, `:273`; `:309-310` - a Cantor request approved as Visitante: silenced, master still playing (killed B1) | ✅ PASS |

### P1: Visitante não controla nem baixa sem liberação

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-40 | No track request without a grant | `data/rehearsal_room/rehearsal_member_visitor_test.dart:219`; `e2e/visitor_flow_test.dart:196` | ✅ PASS |
| VIS-41 | 0 track bytes; `room.visitor-not-allowed` | `data/rehearsal_room/rehearsal_host_visitor_test.dart:207`; `domain/rehearsal_room/room_access_rules_test.dart:36` | ✅ PASS |
| VIS-42 | (reworded in `dea6cd4`) Dropped, room state unchanged; naipe and handover answer refused with `room.visitor-not-allowed` by the access rule; control/room-state messages dropped without a code (REH-15) | `data/rehearsal_room/rehearsal_host_visitor_test.dart:232-240` - naipe null, phase, `stateRevision`, loop, metronome unchanged; `e2e/visitor_flow_test.dart:228-230`; `domain/rehearsal_room/room_access_rules_test.dart:39-40` - naipe/handover `notAllowed` | ✅ PASS (wording now matches the observable behavior) |
| VIS-43 | Repeat ignored, one request shown | `data/rehearsal_room/rehearsal_host_visitor_test.dart:305` | ✅ PASS |
| VIS-44 | Request with a grant ignored | `data/rehearsal_room/rehearsal_host_visitor_test.dart:395` | ✅ PASS |
| VIS-45 | Nothing saved without a grant | `data/rehearsal_room/rehearsal_member_visitor_test.dart:222`; `e2e/visitor_flow_test.dart:198` | ✅ PASS |
| VIS-46 | Received song read-only in the Biblioteca | `data/rehearsal_room/rehearsal_member_visitor_test.dart:290` - `SongOrigin.received` | ✅ PASS |

### P2: Música que o Visitante já tem

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-47 | Every file here: plays, no request | `data/rehearsal_room/rehearsal_member_visitor_test.dart:236-237` | ✅ PASS |
| VIS-48 | "Áudio liberado" + "Você já tem esta música." | `presentation/screens/room_visitor/visitor_room_screen_test.dart:398` | ✅ PASS |
| VIS-49 | Next song not here, no grant: "sem áudio" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:341`, `:350` | ✅ PASS |
| VIS-50 | Partial files = no song | `data/rehearsal_room/rehearsal_member_visitor_test.dart:256` | ✅ PASS |

### P2: Visitante na troca de Mestre e na volta

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-51 | Back to the new Mestre, role and grant kept | `e2e/visitor_handover_flow_test.dart:181-182`; `data/rehearsal_room/rehearsal_member_handover_visitor_test.dart:196` | ✅ PASS |
| VIS-52 | Pending request dropped, card "sem áudio" | `data/rehearsal_room/rehearsal_host_handover_visitor_test.dart:148`; `data/rehearsal_room/rehearsal_member_handover_visitor_test.dart:212` (M12 killed again at `dea6cd4`) | ✅ PASS |
| VIS-53 | Return within 2 min: no approval, same role and grant | `e2e/visitor_handover_flow_test.dart:218-219`; `data/rehearsal_room/rehearsal_member_visitor_test.dart:538`; `data/session/room_session_controller_role_test.dart:128` | ✅ PASS |

**Status**: ✅ All 53 ACs are covered by spec-anchored assertions. The two gaps below are untested behavior in the race fix, not uncovered ACs.

---

## Discrimination Sensor

### Iteration 2 (scratch worktree `D:\tmp_cantae_verify` at `dea6cd4`)

| # | File | Fault | Tests run | Killed? |
| --- | --- | --- | --- | --- |
| M10 | `lib/presentation/providers/visitor_room_notifier.dart` | `setRoomMetronome` removed: no click on the Visitante | visitor notifier, visitor screen, visitor E2E | ✅ Killed (survived in iteration 1) |
| R1 | `lib/data/rehearsal_room/rehearsal_member.dart` `_onAccess` | The held request is never sent on the first access message | member visitor, visitor notifier, visitor E2E | ✅ Killed |
| R2 | `lib/data/rehearsal_room/rehearsal_member.dart` `requestAudio` | No hold: an early request is sent at once and the access message's `none` resets the card | member visitor, visitor notifier, visitor E2E | ✅ Killed |
| R3 | `lib/data/rehearsal_room/rehearsal_member.dart` `cancelAudioRequest` | A cancel before the first access message leaves the request held, so it is still sent | member visitor, visitor notifier, member handover | ❌ Survived |
| R4 | `lib/data/rehearsal_room/rehearsal_member.dart:592` `_returnToRoom` | The hold is not re-armed after a drop or a handover (`_accessKnown` stays true) | member visitor, member handover, visitor notifier | ❌ Survived |
| M12 | `lib/data/rehearsal_room/rehearsal_host.dart` `handOver` | A pending request travels through the handover (VIS-52) | host/member handover, handover E2E | ✅ Killed |
| B1 | `lib/presentation/providers/room_now_playing_bridge.dart` | The bridge does not switch to the Visitante notifier after the role arrives | bridge | ✅ Killed |
| F1 | `lib/presentation/screens/room_visitor/visitor_room_screen.dart` | The loop caption is plain `Text`, not `MonoNumbersText` | visitor screen | ✅ Killed |

### Iteration 1 (at `238f27a`, on code the fixes did not touch)

| # | Fault | Killed? |
| --- | --- | --- |
| M1 | Access rule lets a Visitante without a grant request tracks | ✅ Killed |
| M2 | Host skips the access rule for track requests | ✅ Killed |
| M3 | A plain approve makes a Visitante request a Cantor | ✅ Killed |
| M4 | A refusal sends no refusal signal | ✅ Killed |
| M5 | Handover drops the grant | ✅ Killed |
| M6 | Handover drops the role | ✅ Killed |
| M7 | A Visitante with every file waits for a grant | ✅ Killed |
| M8 | "N de M prontos" counts Visitantes | ✅ Killed |
| M9 | The Visitante screen shows a playback control | ✅ Killed |
| M11 | The device ignores the master's role | ✅ Killed |

**Sensor depth**: P0-full (manual; auth/role boundary)
**Result**: iteration 2, 6/8 killed; iteration 1, 10/10 still valid on unchanged code. FAIL ❌ (R3, R4).

Isolation: one mutant at a time, each reverted with `git checkout`. The worktree was then removed with `--force` and pruned. The real tree's porcelain matched the baseline (empty).

---

## Code Quality

| Principle | Status |
| --- | --- |
| Minimum code | ✅ (the race fix is two flags in the member) |
| Surgical changes | ✅ |
| No scope creep | ✅ |
| Matches patterns | ✅ |
| Spec-anchored outcome check | ✅ |
| Per-layer Coverage Expectation met | ⚠️ The race fix's cancel and reconnect branches have no test (R3, R4) |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §7 | ✅ |

---

## Edge Cases

- [x] Room full refuses a Visitante request: `test/domain/session/room_session_state_machine_role_test.dart:150`
- [x] Protocol 3 is refused (version 4): `test/domain/session/room_entry_rules_test.dart:56`
- [x] A grant before any song holds: `test/data/rehearsal_room/rehearsal_member_visitor_test.dart:314-326`
- [x] A cancel crossing a grant keeps the grant: `test/data/rehearsal_room/rehearsal_host_visitor_test.dart:385-398`

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` at `dea6cd4`, run in the scratch worktree with the gitignored `app_database.g.dart` copied in
- **Result**: analyze 0 issues; format 0 changed (382 files); `flutter test` 2032 passed, 0 failed, 0 skipped; check_layers OK
- **Test count**: 2029 (iteration 1) → 2032 (+3; the E2E and the screen test grew in place)

---

## Fix Plans

### Fix 1 (Minor): a cancel before the first access message is untested (R3)

- **Root cause**: the regression test from `a5e0c0b` covers only "tap, then access". Dropping the `_requestHeld = false` in `cancelAudioRequest` makes the app send a request the Visitante withdrew, and the card jumps back to "Pedido enviado". No test sees it. The behavior is correct today but unguarded (VIS-30).
- **Fix task**: in `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`, next to the test at `:486`, tap "Pedir áudio" then "Cancelar pedido" before the first `RoomAccessMessage` is read. Assert `member.current.audio == VisitorAudio.none`, the master row is `AudioAccess.none`, and `atMaster.of<AudioRequestMessage>()` and `atMaster.of<AudioRequestCancelledMessage>()` are both empty.
- **Done when**: R3 is killed.

### Fix 2 (Minor): a request during a return is untested (R4)

- **Root cause**: `_returnToRoom` re-arms the hold so that a tap while away, or after a handover and before the access message, is sent once the master tells the role again. No test taps during a return. Without the reset, the tap goes out on a dead or fresh connection and the access message's `none` resets the card while the master may show "pediu áudio".
- **Fix task**: in `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`, block the proxy (as at `:526-528`) and tap "Pedir áudio" while offline. Unblock, wait for `synced`, then assert that the card is `requested`, the master row is `AudioAccess.requested`, and exactly one `AudioRequestMessage` arrived.
- **Done when**: R4 is killed.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| --- | --- | --- |
| VIS-01–VIS-53 | Implemented | ✅ Verified (AC evidence complete) |
| Race fix (VIS-29/30 window) | - | ❌ Needs tests (R3, R4) |

---

## Summary

**Overall**: ❌ Not Ready. Every AC is covered, but two branches of the race fix have no test.

**Spec-anchored check**: 53/53 ACs matched the spec outcome; no spec-precision gap is left (VIS-42 reworded)
**Sensor**: iteration 2, 6/8 killed (R3 and R4 survived); iteration 1 mutants on unchanged code, 10/10
**Gate**: 2032 passed, 0 failed

**What works**: everything iteration 1 verified. Also: the Visitante's click, pause and loop; the loop caption font; the early request reaching the master; the lock screen after a Cantor is approved as Visitante; the VIS-52 handover drop.

**Next steps**: add the two tests in Fix 1 and Fix 2. Both are test-only unless they expose a bug. Then re-verify (iteration 3 of 3).
