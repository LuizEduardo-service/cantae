# Visitante na sala Validation

**Date**: 2026-12-04
**Spec**: `.specs/features/room-visitor/spec.md`
**Diff range**: `0877b49..HEAD` (HEAD = `238f27a`, 39 commits)
**Verifier**: independent sub-agent (author ≠ verifier)
**Verdict**: FAIL ❌

The feature works and the security ACs are well guarded. It fails on one P1 point: nothing asserts that a Visitante with audio hears the room click (VIS-34), and the mutant that removes the click survived. Two other ACs have untested parts (VIS-21, VIS-42), and the author's open items add three minor gaps.

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T26 | ✅ Done | `tasks.md` has no open box; every task has its commit in the range |

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/`.

### P1: Entrar como Visitante

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-01 | "Entrar como" Cantor/Visitante, Cantor selected; footer "Você entra como Cantor." gone | `presentation/screens/room_join/room_join_screen_test.dart:213` - `cantor.flagsCollection.isSelected == Tristate.isTrue` (+`:209` footer `findsNothing`); `e2e/visitor_flow_test.dart:122-123` starts on `MemberRole.singer` | ✅ PASS |
| VIS-02 | Visitante shows "Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar." | `presentation/screens/room_join/room_join_screen_test.dart:229` - `find.text(_visitorSentence), findsOneWidget` | ✅ PASS |
| VIS-03 | Request carries the chosen role | `e2e/visitor_flow_test.dart:133` - `pending()!.memberRole == MemberRole.visitor`; `presentation/providers/join_room_notifier_test.dart:330`; `data/session/room_session_controller_role_test.dart:84` | ✅ PASS |
| VIS-04 | Control disabled while waiting | `presentation/screens/room_join/room_join_screen_test.dart:249` - `isEnabled == Tristate.isFalse`; `presentation/providers/join_room_notifier_test.dart:343` | ✅ PASS |
| VIS-05 | Approved as Visitante opens the Tela do Visitante | `e2e/visitor_flow_test.dart:161` - `find.byType(VisitorRoomScreen), findsOneWidget`; `presentation/screens/room_member/room_member_screen_test.dart:79` | ✅ PASS |
| VIS-06 | Toast "<Mestre> aprovou você como Visitante." | `presentation/screens/room_member/room_member_screen_test.dart:109` - `find.text('Marina aprovou você como Visitante.')`; `presentation/providers/visitor_room_notifier_test.dart:348` once | ✅ PASS |
| VIS-07 | Approved as Cantor opens the Tela do Cantor | `presentation/screens/room_member/room_member_screen_test.dart:95` - `find.byType(SingerRoomScreen), findsOneWidget` | ✅ PASS |

### P1: Mestre aprova e vê Visitantes

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-08 | "quer entrar como Cantor/Visitante" | `presentation/widgets/join_request_row_test.dart:182` - `find.text('quer entrar como Visitante')`; `presentation/screens/room_master/master_room_screen_test.dart:1186-1187` | ✅ PASS |
| VIS-09 | Cantor request: Recusar, Aprovar, Aprovar como visitante, each ≥ 44 dp | `presentation/widgets/join_request_row_test.dart:174` - `calls == ['reject','approve','visitor']`; `:221-223` height `>= CantaeSpacing.minTouchTarget` | ✅ PASS |
| VIS-10 | Visitante request: only Recusar/Aprovar; Aprovar admits as Visitante | `presentation/widgets/join_request_row_test.dart:183` - `'Aprovar como visitante', findsNothing`; `domain/session/room_session_state_machine_role_test.dart:93` - approve with `asVisitor: false` stays `MemberRole.visitor` | ✅ PASS |
| VIS-11 | "Aprovar como visitante" admits as Visitante | `domain/session/room_session_state_machine_role_test.dart:72`; `data/session/room_session_controller_role_test.dart:112`; `presentation/providers/master_room_notifier_visitor_test.dart:111` | ✅ PASS |
| VIS-12 | Role is the one the Mestre approved | `data/rehearsal_room/rehearsal_host_visitor_test.dart:152` - access message `role == MemberRole.visitor` for a Cantor request approved as Visitante; `domain/session/room_session_state_machine_role_test.dart:105` | ✅ PASS |
| VIS-13 | `ParticipantRow` "V" + "Visitante · <estado>" for the 6 states | `presentation/widgets/participant_row_test.dart:243` - `textContaining('Visitante · $word')` for all six; `:247` `find.text('V')` | ✅ PASS |
| VIS-14 | "N de M prontos" counts only Mestre and Cantores | `data/rehearsal_room/rehearsal_host_visitor_test.dart:260` - `readyCount == 2` with a ready Visitante; `presentation/providers/master_room_notifier_visitor_test.dart:182` - `'2 de 2 prontos'`; `presentation/screens/room_master/master_room_screen_test.dart:1240` | ✅ PASS |
| VIS-15 | "Na sala · N de 8" and the limit include Visitantes | `presentation/screens/room_master/master_room_screen_test.dart:1258` - `'Na sala · 2 de 8'`; `domain/session/room_session_state_machine_role_test.dart:150` - `'session.room-full'` | ✅ PASS |
| VIS-16 | `PassMasterSheet` lists no Visitante | `presentation/providers/master_room_notifier_visitor_test.dart:181` - candidates `['Pedro']`; `data/rehearsal_room/rehearsal_host_handover_visitor_test.dart:119` - `'room.handover-not-eligible'`; `e2e/visitor_handover_flow_test.dart:146` | ✅ PASS |

### P1: Tela do Visitante

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-17 | "Sair" and `StatusPill` "Visitante" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:204` - `pill.label == 'Visitante'` (+`:203` "Sair") | ✅ PASS |
| VIS-18 | "Conexão fraca" / "× Sem rede" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:410` - `'× Sem rede'` (+`:406` weak) | ✅ PASS |
| VIS-19 | "Sala de <Mestre>" + "Aguardando o Mestre escolher a música" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:207` | ✅ PASS |
| VIS-20 | "· tocando 0:52" / "· pausado 0:52" / "· parado", Geist Mono, follows the room | `presentation/screens/room_visitor/visitor_room_screen_test.dart:234` - `fontFamily == 'Geist Mono'`; `:241`; `e2e/visitor_flow_test.dart:189` real clock `'Sala de Marina · tocando 0:52'` | ✅ PASS |
| VIS-21 | "Repetindo trecho 0:41–1:12", times in Geist Mono | `presentation/screens/room_visitor/visitor_room_screen_test.dart:255` - text only | ⚠️ Partial: the Geist Mono part has no assertion |
| VIS-22 | `LyricView` follows the room, no "Próxima é sua" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:267-269` - `userVoicePart isNull`, `cursor.current == 1` | ✅ PASS |
| VIS-23 | "Esta música não tem letra sincronizada." | `presentation/screens/room_visitor/visitor_room_screen_test.dart:278` | ✅ PASS |
| VIS-24 | Fixed sentence at the bottom | `presentation/screens/room_visitor/visitor_room_screen_test.dart:210` - `find.text(_sentence)` | ✅ PASS |
| VIS-25 | No naipe, mix, metronome, loop or playback control | `presentation/screens/room_visitor/visitor_room_screen_test.dart:295-310` (killed M9) | ✅ PASS |
| VIS-26 | `ConfirmSheet` texts; confirm leaves to the Biblioteca | `presentation/screens/room_visitor/visitor_room_screen_test.dart:421`, `:428-429` - `calls == ['leave']`, `route:library` | ✅ PASS |
| VIS-27 | Room end reaches the Biblioteca with the Cantor's toasts | `presentation/providers/visitor_room_notifier_test.dart:368` real end; `:165-182` all three notices; `presentation/screens/room_visitor/visitor_room_screen_test.dart:446` | ✅ PASS |

### P1: Pedir e liberar áudio

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-28 | "Você está sem áudio" + primary "Pedir áudio" | `presentation/screens/room_visitor/visitor_room_screen_test.dart:318-319` | ✅ PASS |
| VIS-29 | One request sent; "Pedido enviado" + "Cancelar pedido" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:442` - `AudioRequestMessage hasLength(1)` after two taps; `presentation/screens/room_visitor/visitor_room_screen_test.dart:327` | ✅ PASS |
| VIS-30 | Cancel: card back to "sem áudio", master row back to "sem áudio" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:454-455`; `presentation/providers/visitor_room_notifier_test.dart:272` | ✅ PASS |
| VIS-31 | Row "pediu áudio" with Recusar/Liberar áudio; toast "<nome> pediu áudio." | `presentation/providers/master_room_notifier_visitor_test.dart:136` - toast once; `presentation/screens/room_master/master_room_screen_test.dart:1208` | ✅ PASS |
| VIS-32 | Grant loads the tracks; "Áudio liberado" + "Carregando a música…" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:273` - every track requested; `presentation/screens/room_visitor/visitor_room_screen_test.dart:343`; `e2e/visitor_flow_test.dart:253` | ✅ PASS |
| VIS-33 | Refusal: card back to "sem áudio", toast "<Mestre> não liberou o áudio." | `presentation/providers/visitor_room_notifier_test.dart:289-290` - toast once (killed M4); `data/rehearsal_room/rehearsal_member_visitor_test.dart:387` | ✅ PASS |
| VIS-34 | Every track at the same volume, in sync (start, pause, loop), **and the room click when the metronome is on** | `e2e/visitor_flow_test.dart:274` - same `playAt`; `data/rehearsal_room/rehearsal_member_visitor_test.dart:287` - volumes `everyElement(1.0)`; click: **no evidence** | ❌ GAP (M10 survived) |
| VIS-35 | "Áudio liberado", toggle "Silenciar"/"Voltar o áudio", toasts | `presentation/providers/visitor_room_notifier_test.dart:317` - `containsAllInOrder(['Áudio silenciado','Áudio de volta'])`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:364` | ✅ PASS |
| VIS-36 | New song loads without a new request | `data/rehearsal_room/rehearsal_member_visitor_test.dart:309`; `e2e/visitor_flow_test.dart:290` - one request in total | ✅ PASS |
| VIS-37 | "Não deu para carregar a música." + "Tentar de novo" | `presentation/providers/visitor_room_notifier_test.dart:330`; `presentation/screens/room_visitor/visitor_room_screen_test.dart:399` | ✅ PASS |
| VIS-38 | Audio plays through a network loss | `data/rehearsal_room/rehearsal_member_visitor_test.dart:504` - `anaEngine.calls isEmpty` while offline | ✅ PASS |
| VIS-39 | Lock screen: song + "Sala de <Mestre>"; Pausar/Tocar only on this device | `presentation/providers/room_now_playing_bridge_test.dart:267` subtitle; `:273` silenced, master still playing | ✅ PASS (Visitante requests only; see gap 4) |

### P1: Visitante não controla nem baixa sem liberação

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-40 | No track requested without a grant | `data/rehearsal_room/rehearsal_member_visitor_test.dart:218` - `requested() isEmpty`; `e2e/visitor_flow_test.dart:196` | ✅ PASS |
| VIS-41 | Forged track request: 0 track bytes, dropped with `room.visitor-not-allowed` | `data/rehearsal_room/rehearsal_host_visitor_test.dart:207` - no `ChunkDataMessage` (killed M2); `domain/rehearsal_room/room_access_rules_test.dart:36` - `trackRequest: [notAllowed, notAllowed, allowed]` (killed M1) | ✅ PASS |
| VIS-42 | Naipe, playback/loop/metronome command, handover answer dropped with `room.visitor-not-allowed`; state unchanged | `data/rehearsal_room/rehearsal_host_visitor_test.dart:232-240` - naipe null, `stateRevision`, loop, metronome unchanged; `e2e/visitor_flow_test.dart:228-230` | ⚠️ Spec-precision gap: state unchanged is asserted, but forged room-state messages are dropped by the REH-15 path with no code; only naipe/handover get `room.visitor-not-allowed`, and only in the domain rule |
| VIS-43 | Repeat ignored (`room.audio-request-pending`), one request shown | `data/rehearsal_room/rehearsal_host_visitor_test.dart:305` - `asked == ['Ana']`; `domain/rehearsal_room/room_access_rules_test.dart:29` | ✅ PASS |
| VIS-44 | Request with a grant ignored (`room.audio-already-granted`) | `data/rehearsal_room/rehearsal_host_visitor_test.dart:395`; `domain/rehearsal_room/room_access_rules_test.dart:30` | ✅ PASS |
| VIS-45 | No song saved without a grant | `data/rehearsal_room/rehearsal_member_visitor_test.dart:221` - `library() isEmpty`; `e2e/visitor_flow_test.dart:198` - no files on Ana | ✅ PASS |
| VIS-46 | Received song stays read-only in the Biblioteca | `data/rehearsal_room/rehearsal_member_visitor_test.dart:289` - `[('song-ave-verum', SongOrigin.received)]` | ✅ PASS |

### P2: Música que o Visitante já tem

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-47 | Every file here: plays, no track request | `data/rehearsal_room/rehearsal_member_visitor_test.dart:235-236` - `ownSong`, `requested() isEmpty` (killed M7) | ✅ PASS |
| VIS-48 | "Áudio liberado" + "Você já tem esta música." + toggle | `presentation/screens/room_visitor/visitor_room_screen_test.dart:385` | ✅ PASS |
| VIS-49 | Next song not here, no grant: back to "sem áudio" | `data/rehearsal_room/rehearsal_member_visitor_test.dart:340`, `:349` | ✅ PASS |
| VIS-50 | Partial files = not having the song | `data/rehearsal_room/rehearsal_member_visitor_test.dart:255-257` | ✅ PASS |

### P2: Visitante na troca de Mestre e na volta

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| --- | --- | --- | --- |
| VIS-51 | Back to the new Mestre, no request, role and grant kept | `e2e/visitor_handover_flow_test.dart:181-183` (killed M5, M6); `data/rehearsal_room/rehearsal_member_handover_visitor_test.dart:196` | ✅ PASS |
| VIS-52 | Pending request dropped, card "sem áudio" | `data/rehearsal_room/rehearsal_host_handover_visitor_test.dart:148`; `data/rehearsal_room/rehearsal_member_handover_visitor_test.dart:212` (killed M12) | ✅ PASS |
| VIS-53 | Return within 2 min: no approval, same role and grant | `e2e/visitor_handover_flow_test.dart:218-220`; `data/rehearsal_room/rehearsal_member_visitor_test.dart:511`; `data/session/room_session_controller_role_test.dart:128` | ✅ PASS |

**Status**: ❌ Gaps present. 50 of 53 ACs are fully covered. VIS-34 has a gap, VIS-21 is partial, and VIS-42 has a spec-precision gap.

Security check: a Visitante cannot get track bytes without a grant (M1, M2 killed). A Visitante request is never approved as Cantor (M3 killed). Forged naipe, state and handover messages change nothing. The device follows the role the master decided (M11 killed).

---

## Discrimination Sensor

Run in the scratch worktree `D:\tmp_cantae_verify` at `238f27a`, one mutant at a time, each reverted with `git checkout`. The real tree's porcelain matched the baseline (empty) after `git worktree remove --force` and `prune`.

| # | File | Fault | Tests run | Killed? |
| --- | --- | --- | --- | --- |
| M1 | `lib/domain/rehearsal_room/room_access_rules.dart:37` | A track request from a Visitante without a grant is allowed | access rules, host visitor | ✅ Killed |
| M2 | `lib/data/rehearsal_room/rehearsal_host.dart` `_onMessage` | The host skips the access rule for track requests (serves a Visitante without a grant) | host visitor, visitor E2E | ✅ Killed |
| M3 | `lib/domain/session/room_session_state_machine.dart` `approve` | A plain approve makes a Visitante request a Cantor | state machine role, controller role, master notifier | ✅ Killed |
| M4 | `lib/data/rehearsal_room/rehearsal_member.dart` `_onAccess` | A refusal sends no refusal signal (no toast) | member visitor, visitor notifier | ✅ Killed |
| M5 | `lib/data/rehearsal_room/rehearsal_host.dart` `handOver` | The handover drops the audio grant | host/member handover, handover E2E | ✅ Killed |
| M6 | `lib/data/rehearsal_room/rehearsal_host.dart` `handOver` | The handover drops the role (everyone becomes Cantor) | host/member handover, handover E2E | ✅ Killed |
| M7 | `lib/data/rehearsal_room/rehearsal_member.dart` `_startPreparing` | A Visitante with every file still waits for a grant | member visitor | ✅ Killed |
| M8 | `lib/data/rehearsal_room/rehearsal_host.dart:124` | "N de M prontos" counts Visitantes | host visitor, master notifier, master screen | ✅ Killed |
| M9 | `lib/presentation/screens/room_visitor/visitor_room_screen.dart` | The screen shows a "Pausar para todos" button | visitor screen | ✅ Killed |
| M10 | `lib/presentation/providers/visitor_room_notifier.dart:283` | `setRoomMetronome` removed: no click on the Visitante | visitor notifier, visitor screen, visitor E2E | ❌ Survived |
| M11 | `lib/data/rehearsal_room/rehearsal_member.dart` `_onAccess` | The device ignores the role the master decided | member visitor, visitor notifier | ✅ Killed |
| M12 | `lib/data/rehearsal_room/rehearsal_host.dart:800` | A pending request travels through the handover | host/member handover | ✅ Killed |

**Sensor depth**: P0-full (manual, 12 mutants; auth/role boundary)
**Result**: 11/12 killed - FAIL ❌

---

## Code Quality

| Principle | Status |
| --- | --- |
| Minimum code | ✅ |
| Surgical changes | ✅ |
| No scope creep | ✅ |
| Matches patterns | ✅ (one recorded `SPEC_DEVIATION`: `audioRefusals` is a stream, not a view field; it does not change behavior) |
| Spec-anchored outcome check | ⚠️ VIS-21, VIS-34, VIS-42 (above) |
| Per-layer Coverage Expectation met | ✅ domain rules 1:1; E2E covers happy path, forged messages, handover and drop |
| Every test maps to a spec requirement | ✅ |
| Documented guidelines followed: `CLAUDE.md`, `AGENTS.md` §7 | ✅ |

---

## Edge Cases

- [x] A Visitante request with the room full is refused as "Sala cheia": `test/domain/session/room_session_state_machine_role_test.dart:150`
- [x] Protocol 3 is refused: the version is 4 (`test/domain/session/room_entry_rules_test.dart:56`) and the existing mismatch refusal applies
- [x] A grant before any song holds for the first song: `test/data/rehearsal_room/rehearsal_member_visitor_test.dart:313-325`
- [x] A cancel crossing a grant keeps the grant: `test/data/rehearsal_room/rehearsal_host_visitor_test.dart:385-398`

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (run in the scratch worktree, with the gitignored `app_database.g.dart` copied in)
- **Result**: analyze 0 issues; format 0 changed; `flutter test` 2029 passed, 0 failed, 0 skipped; check_layers OK
- **Tests**: +143 test declarations in the range, 1 removed (the protocol-version test, renamed from 3 to 4)
- **Flakiness**: the author reported `rehearsal_room_controls_flow_test.dart` and the singer "Sair" (REH-56) test as flaky once under load. Both passed in this full run. They are not part of this feature's diff.

---

## Author's open items, judged

1. **Race before the first `RoomAccessMessage`**: real. The member starts with the role it asked for, so "Pedir áudio" sends a request. The connect-time access message (`audio: none`) then resets the card while the master shows "pediu áudio". The window is tiny, because the access message goes out on connect before the screen opens. VIS-29/30 consistency breaks only in this window. Minor gap 3.
2. **VIS-01 E2E goes through the notifier**: accepted. The widget tap is covered at `test/presentation/screens/room_join/room_join_screen_test.dart:225`.
3. **Handover E2E return**: not a gap. VIS-53 asks for "without approval, same role and grant", and `e2e/visitor_handover_flow_test.dart:218-220` asserts all three. Realignment after the return is REH-49, not this spec.
4. **`_visitorChanges` bridge switch untested**: real. The bridge tests join as a Visitante from the start, so a Cantor request approved as Visitante (VIS-06) never exercises the switch. If the switch broke, lock-screen Pausar/Tocar would drive the Cantor notifier for that person (VIS-39). Minor gap 4.
5. **Flaky tests**: they did not reproduce in this run, and they are outside this feature. No gap.

---

## Fix Plans

### Fix 1 (Major): VIS-34, the Visitante's room click has no test

- **Root cause**: no test drives `metronomeOn` to a Visitante with audio. Removing `setRoomMetronome` (M10) changes no outcome.
- **Fix task**: add a test to `test/presentation/providers/visitor_room_notifier_test.dart` ("with a real room"). Grant audio, wait for ready, have the master turn the metronome on, and assert the click track is on in Ana's engine/listening state. Then turn it off and assert the click is off. Also assert in `e2e/visitor_flow_test.dart` that Ana's engine follows a pause and a loop, not only the start.
- **Done when**: M10 is killed.

### Fix 2 (Minor): VIS-21, the loop caption font has no assertion

- **Fix task**: in `test/presentation/screens/room_visitor/visitor_room_screen_test.dart:248`, assert that the caption is a `MonoNumbersText` and that the `0:41`/`1:12` spans use `fontFamily == 'Geist Mono'`, the same way `:234` does.

### Fix 3 (Minor): race between "Pedir áudio" and the first access message

- **Fix task**: write a regression test first (red). In `test/data/rehearsal_room/rehearsal_member_visitor_test.dart`, call `requestAudio()` before the first `RoomAccessMessage` arrives, then assert that the card and the master row agree. Then fix it. Either the member sends no request until the first access message, or the master answers the connect-time access with the current `requested` state.

### Fix 4 (Minor): bridge switch for a Cantor approved as Visitante

- **Fix task**: add to `test/presentation/providers/room_now_playing_bridge_test.dart` ("on a Visitante"). Join with `memberRole: MemberRole.singer, asVisitor: true`, grant audio, start, send `RemotePause`, and assert `visitorRoomProvider.listening.silenced` is true while the master keeps playing.

### Fix 5 (Spec-precision): VIS-42 code for forged room-state messages

- **Fix task**: decide in the spec whether the code `room.visitor-not-allowed` is required for master-only messages. They are already dropped for everyone by REH-15, without a code. If the code stays, add a test that observes it (a refusal counter or a log hook). Otherwise, reword VIS-42 to "dropped; room state unchanged".

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| --- | --- | --- |
| VIS-01–VIS-20, VIS-22–VIS-33, VIS-35–VIS-41, VIS-43–VIS-53 | Implemented | ✅ Verified |
| VIS-21 | Implemented | ⚠️ Verified (font not asserted) |
| VIS-34 | Implemented | ❌ Needs Fix |
| VIS-42 | Implemented | ⚠️ Spec-precision gap |

---

## Summary

**Overall**: ❌ Not Ready (one P1 gap)

**Spec-anchored check**: 50/53 ACs matched the spec outcome; 1 gap (VIS-34), 1 partial (VIS-21), 1 spec-precision gap (VIS-42)
**Sensor**: 11/12 mutations killed
**Gate**: 2029 passed, 0 failed

**What works**: the role choice and approval, including that a Visitante request never becomes a Cantor; the audio request, grant and refusal on both sides; zero track bytes without a grant; forged messages are ignored; songs the Visitante already has; role and grant survive the handover and a drop.

**Issues found**: Fix 1 (Major), Fixes 2–4 (Minor), Fix 5 (spec wording).

**Next steps**: route Fix 1 (and Fixes 2–4) to an implementer, then re-verify.
