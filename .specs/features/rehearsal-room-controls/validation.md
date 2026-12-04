# rehearsal-room-controls — feature validation

## Validation: rehearsal-room-controls - PASS

**Verdict**: PASS. 48/48 ACs have test evidence that asserts the outcome the spec defines, with the pt-BR texts verbatim. The build gate is green (1821 passed, 0 failed, 0 skipped). The sensor killed 9 of 10 mutants. The one survivor, M10 (`pause()` no longer restarts the idle time), is near-equivalent: a playing room already restarts the idle time on every probe tick, so the mutant can only move the 25/30 min deadlines by up to one probe interval (2 s). It is logged as a minor fix task below and does not block. Four spec-precision gaps are flagged; none is a missing behaviour.

**Date**: 2026-12-02
**Spec**: `.specs/features/rehearsal-room-controls/spec.md` (CTL-01..CTL-48)
**Diff range**: `958a8fd..8bc4d06` (72 commits, 104 files, +12418/−377)
**Verifier**: independent sub-agent (author ≠ verifier); evidence-or-zero

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T41 | ✅ Done | Every task in `tasks.md` is `✅ Done` with its gate boxes checked. |
| Bug round (passes 1 and 2) | ✅ Done | User-approved: #4 option B (`65c1161`), #8 singer side (`a597ec2`), REH-72 test wait (`56e07cd`), InlineBanner 44 dp (`15c524f`), offline text (`8149bc3`). |

---

## Spec-Anchored Acceptance Criteria

### P1: Loop na sala

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| CTL-01 | The marked start is the room position; the button reads "Marcar fim do loop"; nothing is sent. | `test/data/rehearsal_room/rehearsal_host_test.dart:859` `expect(host.current.pendingLoopStartMs, 5000)`, `:860` `expect(atAna.of<RoomPlaybackStateMessage>(), hasLength(2))` (no new message); `test/presentation/providers/master_room_notifier_test.dart:499` `until(() => state(p).loop.label == 'Marcar fim do loop')`, `:500` `hasLoop isFalse` | ✅ PASS |
| CTL-02 | One state with loop (start, end) goes to everyone; the button reads "Desligar loop" (positive). | `rehearsal_host_test.dart:878-879` `expect(looped.loopStartMs, 5000)` / `loopEndMs, 15000`; `:881` `hasLength(3)`; `master_room_notifier_test.dart:505-506` label `'Desligar loop'`, `positive isTrue` | ✅ PASS |
| CTL-03 | The banner "Trecho recusado"; no loop sent; the button goes back to "Marcar início do loop". | `rehearsal_host_test.dart:897-903` code `'room.loop-invalid'`, `hasLength(2)`, `pendingLoopStartMs isNull`; `master_room_notifier_test.dart:538` label back to `'Marcar início do loop'`; `test/presentation/screens/room_master/master_room_screen_test.dart:848` `find.text('Trecho recusado'), findsOneWidget` | ✅ PASS |
| CTL-04 | Off with "Inicie a música para marcar o loop." | `master_room_notifier_test.dart:481-482` `loop.enabled isFalse`, `blockedReason 'Inicie a música para marcar o loop.'`; `master_room_screen_test.dart:776-777` `onPressed isNull`, the text `findsOneWidget` | ✅ PASS |
| CTL-05 | Each device wraps on its own clock, with no message per repetition. | `test/e2e/rehearsal_room_controls_flow_test.dart:233-235` `expect(marinaStarts, expected)`, `expect(anaStarts, expected)`, `expect(_roomMessages(received), messagesAtLoop)`; `test/data/rehearsal_room/playback_applier_test.dart:252-264` three jumps at the computed instants | ✅ PASS |
| CTL-06 | `start + ((unlooped − start) mod (end − start))`, the same on every clock. | `test/domain/rehearsal_room/room_playback_state_test.dart:136` `positionAt(60000) == 10000`, `:145` `positionAt(60501) == 10001`, `:151-153` the n-th repetition, `:199-202` two clocks give the same position. The tests assert the AD-019 formula (500 ms breath), not the spec's literal formula. | ⚠️ Spec-precision gap (G-A) |
| CTL-07 | Everyone continues from the room position, not from 0:00; the button reads "Marcar início do loop". | `rehearsal_host_test.dart:920-923` `cleared.hasLoop isFalse`, `anchorPositionMs 7500`; `rehearsal_room_controls_flow_test.dart:258-261` `resumeFrom > 10000`, same `seekAllTo` on both, `:263` label `'Marcar início do loop'` | ✅ PASS |
| CTL-08 | Region shown; master caption "Repetindo trecho 0:41–1:12"; singer caption "… · Mestre: Marina"; times in Geist Mono. | `master_room_screen_test.dart:827-832` `bar.loopStartMs 41000`, `loopEndMs 72000`, `find.text('Repetindo trecho 0:41–1:12')`; `test/presentation/screens/room_singer/singer_room_screen_test.dart:600-603` region + `'Repetindo trecho 0:41–1:12 · Mestre: Marina'`; `test/presentation/widgets/playback_progress_test.dart:157` `span.style?.fontFamily == mono` | ✅ PASS |
| CTL-09 | Pause/continue keep the loop; resume at the paused position inside the section. | `test/domain/rehearsal_room/room_playback_authority_test.dart:363` (loop and metronome kept); `master_room_notifier_test.dart:513-514` label still `'Desligar loop'` while paused; `playback_applier_test.dart:287` the pause cancels the jump `calls isEmpty` | ✅ PASS |
| CTL-10 | A singer who becomes ready mid-loop plays in sync inside the section. | `test/data/rehearsal_room/rehearsal_member_test.dart:751-757` `playAt:${loopAt + 3300}`, `loopStartMs 5000`, `loopEndMs 15000` | ✅ PASS |
| CTL-11 | A song change clears the loop and the marked start. | `rehearsal_host_test.dart:963-964` `hasLoop isFalse`, `pendingLoopStartMs isNull`; `room_playback_authority_test.dart:382` | ✅ PASS |
| CTL-12 | start < 0, end ≤ start, end > duration, or not from the master → ignored. | `rehearsal_member_test.dart:850-852` (end = start, end < start, past 3:00) `anaEngine.calls isEmpty`, revision unchanged; `:812-817` from another singer; `test/data/session/room_rehearsal_message_test.dart:427` a negative start decodes to `null` | ✅ PASS |

### P1: Metrônomo da sala

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| CTL-13 | The song data carries the BPM, beats per measure and the downbeat accent. | `rehearsal_host_test.dart:987-989` `tempo?.bpm 72`, `beatsPerMeasure 4`, `downbeatAccent isTrue`; `room_rehearsal_message_test.dart` (v3 group) `tempo!.bpm 72` | ✅ PASS |
| CTL-14 | "Metrônomo ♩ 72", BPM in Geist Mono, positive when on. | `master_room_notifier_test.dart:565` `'Metrônomo ♩ 72'`; `test/presentation/widgets/master_room_controls_test.dart:116` `bpm.style!.fontFamily == mono`; `master_room_screen_test.dart:872` `positive isTrue` | ✅ PASS |
| CTL-15 | The state goes to everyone; toast "Metrônomo ligado/desligado para todos". | `rehearsal_host_test.dart:937-938` `on.metronomeOn isTrue`, `off.metronomeOn isFalse`; `master_room_notifier_test.dart:591-594` `toasts == ['Metrônomo ligado para todos', 'Metrônomo desligado para todos']` | ✅ PASS |
| CTL-16 | The click plays on the song timeline and follows start, pause, continue and the loop. | `rehearsal_room_controls_flow_test.dart:173-176` the click is loaded silent on both engines, `:281` `_lastPlayAt(ana) == _lastPlayAt(marina)`; `rehearsal_host_test.dart:996-997` `add:metronome`, volume 0; `test/data/rehearsal_room/room_click_track_test.dart:80` | ✅ PASS |
| CTL-17 | Off with "Esta música não tem andamento." | `master_room_notifier_test.dart:602-604`; `master_room_screen_test.dart:900-901` | ✅ PASS |
| CTL-18 | The "Metrônomo" row with volume and M, local only, starting at 100 %. | `test/presentation/providers/room_listening_test.dart` `:281` `expect(listening.state.clickVolume, 1.0)`; `master_room_screen_test.dart:874` `row.label 'Metrônomo'`, `:877` `showSolo isFalse`; `rehearsal_room_controls_flow_test.dart:294` `marina.engine.volumes[_clickId] == 1.0` after Ana sets 0.3 | ✅ PASS |
| CTL-19 | The voices keep playing; the banner "Metrônomo desligado" with "Não foi possível preparar o metrônomo." | `rehearsal_host_test.dart:1014-1017` `localReady isTrue`, `clickFailed isTrue`, `start()` succeeds; `rehearsal_member_test.dart:783-784`; `singer_room_screen_test.dart:669-671` and `master_room_screen_test.dart:913-915` both texts | ✅ PASS |
| CTL-20 | "Silenciar" mutes the click too. | `room_listening_test.dart` `:332-342` `click() == 0` while silenced, `:342` `click() == 0.8` after | ✅ PASS |
| CTL-21 | On only for a song with a tempo and "ligar ao abrir". | `rehearsal_host_test.dart:965,968,970` `metronomeOn` true / false / false; `room_playback_authority_test.dart:399` | ✅ PASS |
| CTL-22 | A singer who becomes ready with the metronome on plays the click aligned. | `rehearsal_member_test.dart:768-771` `add:metronome`, `bpm 72`, `metronomeOn isTrue` | ✅ PASS |
| CTL-23 | A metronome state that does not come from the master is ignored. | `rehearsal_member_test.dart:815` `metronomeOn isFalse`, `:813` revision unchanged | ✅ PASS |

### P1: Sala aberta enquanto há ensaio

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| CTL-24 | A connected person stays in the room however long it has been open. | `test/data/session/room_session_controller_test.dart:818-819` after 40 min `state == connected`, `closed isFalse` | ✅ PASS |
| CTL-25 | Every master action restarts the idle time (start, pause, continue, loop, metronome, song, approve/refuse, pass, "Manter aberta"). | `rehearsal_host_test.dart:1070-1093` (song change, metronome, start), `:1098-1118` (clear loop); `master_room_notifier_test.dart:697-714` (approve, refuse); `rehearsal_host_test.dart:1054` (keep open). Pause, mark loop start/end and pass master are covered only through code reading; M10 survived. | ✅ PASS (minor: see M10) |
| CTL-26 | While the room plays, the idle time stays at zero. | `rehearsal_host_test.dart:1132-1136` at 40 min playing: `closingSoon isFalse`, `endedForInactivity isFalse`, no `RoomEnded`, Ana connected | ✅ PASS |
| CTL-27 | At 25 min the master sees the warning banner "A sala fecha em 5 min sem atividade" with "Manter aberta". | `rehearsal_host_test.dart:1047-1051` 24:59 no / 25:00 yes; `master_room_notifier_test.dart:687`; `master_room_screen_test.dart:924` text, `:937` 44 dp | ✅ PASS |
| CTL-28 | "Manter aberta" restarts the idle time and hides the banner. | `rehearsal_host_test.dart:1059-1065`; `master_room_screen_test.dart:940,944` `calls ['keepOpen']`, banner gone | ✅ PASS |
| CTL-29 | At 30 min the room ends for everyone; Biblioteca + "A sala fechou depois de 30 min sem atividade." | `rehearsal_host_test.dart:1150` `ended.reason == RoomEndReason.inactivity`; `singer_room_notifier_test.dart:491-492`; `singer_room_screen_test.dart:492-493`; `rehearsal_room_controls_flow_test.dart:325-327` | ✅ PASS |
| CTL-30 | Any master action hides the banner. | `rehearsal_host_test.dart:1083` `until(() => !host.current.closingSoon)`; `master_room_notifier_test.dart:707,714` | ✅ PASS |

### P2: Passar mestre

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| CTL-31 | The sheet lists connected people with the song ready; with no song, every connected person. | `test/data/rehearsal_room/rehearsal_host_handover_test.dart:107-108` loading → `room.handover-not-eligible`, `:124` with no song → eligible; `master_room_notifier_test.dart:735` `['Ana']` | ✅ PASS |
| CTL-32 | "Ninguém pode receber agora. Só quem já carregou a música." | `master_room_notifier_test.dart:730`; `master_room_screen_test.dart:1009`; `test/presentation/widgets/pass_master_sheet_test.dart:99` | ✅ PASS |
| CTL-33 | ConfirmSheet "Passar mestre para Pedro?" / body / "Continuar como mestre" / "Passar mestre". | `master_room_screen_test.dart:964-973` all texts, `calls ['pass:pedro']`; `:993` cancel → `calls isEmpty` | ✅ PASS |
| CTL-34 | Same code, song, phase, position, loop and metronome; announced as "Sala de Pedro"; the old device stops announcing. | `test/e2e/master_handover_flow_test.dart:214-215` same id and code; `test/data/session/room_handover_host_test.dart:169-176` `announced.masterName 'Pedro'`, generation 1; `rehearsal_host_handover_test.dart:268` old record goes unavailable, `:271-278` the same song, state, manifest; `master_handover_flow_test.dart:282` the next jump at the same instant | ✅ PASS |
| CTL-35 | The others return without approval by proof; the audio does not stop. | `test/data/rehearsal_room/rehearsal_member_handover_test.dart:215-216` no `pendingApproval`, `engine.calls isEmpty`; `master_handover_flow_test.dart:248,264` `pendingOnPedro isEmpty`, `_stops == 0` | ✅ PASS |
| CTL-36 | The old master goes to the singer screen, the new one to the master room; both keep their naipe and mix. | `test/presentation/providers/active_room_handover_test.dart:168-180` roles, `listening same(...)`, naipes; `master_room_screen_test.dart:1067`; `singer_room_screen_test.dart:690` | ✅ PASS |
| CTL-37 | "Você agora é o Mestre." / "Pedro agora é o Mestre." | `master_handover_flow_test.dart:216-219`; `singer_room_notifier_test.dart:451`; `master_room_screen_test.dart:1079` | ✅ PASS |
| CTL-38 | Start, pause, loop, metronome, song change and pass are off, with "Passando o mestre para Pedro…" | `rehearsal_host_handover_test.dart:142-149` every action `'room.handing-over'`; `master_room_notifier_test.dart:755-760`; `master_room_screen_test.dart:1030-1035` | ✅ PASS |
| CTL-39 | No takeover in 10 s, a refusal or the person leaving → still master, everyone connected, toast "Não deu para passar o mestre." | `rehearsal_host_handover_test.dart:160-166` `'room.handover-failed'`, both people `connected`; `master_room_notifier_test.dart:769-771` role host + toast; `active_room_handover_test.dart:259+` (late accept). The 25 s confirm window and the 10 s default are not in the spec or pinned by a test. | ⚠️ Spec-precision gap (G-C, G-D) |
| CTL-40 | A person who cannot reach the new master: 2 min of attempts, then "Não deu para voltar à sala." | `rehearsal_member_handover_test.dart:256-258` `connection == MemberConnection.rejoinFailed` after 2 min 1 s, no `stop` | ✅ PASS |
| CTL-41 | Each pending request is refused; "A sala mudou de Mestre. Peça para entrar de novo." | `room_handover_host_test.dart:341-343` `session.master-changed`, `rejected`; `test/presentation/screens/room_join/room_join_screen_test.dart:343-344`; `master_handover_flow_test.dart:258` | ✅ PASS |
| CTL-42 | A handover message from someone other than the master, to someone not connected, or a return by someone who was not in the room → ignored or refused. | `rehearsal_host_handover_test.dart:301-304`; `rehearsal_member_handover_test.dart:281-284` forged `MasterChanged`; `room_handover_host_test.dart:305` `'session.rejoin-refused'`; `master_handover_flow_test.dart:297-302` | ✅ PASS |
| CTL-43 | Lock screen "Sala de Pedro" for everyone; Tocar/Pausar for everyone only on the new master. | `test/presentation/providers/room_now_playing_bridge_test.dart:250-263` both subtitles `'Sala de Ana'`; old master only silences, new master pauses the room | ✅ PASS |

### Edge cases

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| CTL-44 | The song ends → the marked start is dropped. | `rehearsal_host_test.dart:977-978` `phase stopped`, `pendingLoopStartMs isNull` | ✅ PASS |
| CTL-45 | end = duration is accepted and wraps instead of stopping. | `room_playback_authority_test.dart:315`; `test/domain/rehearsal_room/playback_alignment_test.dart:220`; `playback_applier_test.dart:332-333` `finished isEmpty`, jump to 170000 | ✅ PASS |
| CTL-46 | A v2 device is refused with the existing protocol refusal. | `test/domain/session/room_session_state_machine_entry_test.dart:55` `'session.protocol-mismatch'`; `room_session_state_machine_rejoin_test.dart:135` `'session.rejoin-refused'` | ✅ PASS |
| CTL-47 | A state with revision ≤ the last one is ignored. | `playback_applier_test.dart:318` the same revision twice → one jump; `:87` an older revision ignored | ✅ PASS |
| CTL-48 | After a handover the idle time is zero on the new master. | `test/data/rehearsal_room/rehearsal_host_adopt_test.dart:245-248` no warning at 25 min − 1 ms after adopt, warning at 25 min | ✅ PASS |

**Status**: ✅ 48/48 ACs have evidence. ⚠️ 4 spec-precision gaps flagged.

### Spec-precision gaps

- **G-A — CTL-06 formula is stale.** The spec says `start + ((unlooped − start) mod (end − start))`. AD-019 (approved by the user at Design, D3) changed it to `start + max(0, (e mod C) − 500)` with `C = (end − start) + 500`. The code and tests follow AD-019. Under the spec's literal formula, `positionAt(60501)` would be 10501, but the test asserts 10001. **Fix:** update the CTL-06 text to the AD-019 formula.
- **G-B — failure codes not in the spec.** `room.no-loop` (`lib/domain/rehearsal_room/room_playback_authority.dart:100`, asserted at `room_playback_authority_test.dart:326`) and `room.no-loop-start` (`lib/data/rehearsal_room/rehearsal_host.dart:548`, no test; the UI never offers it, per reviews Phase 3) are not in the spec. Neither is `room.handing-over`, `room.handover-not-eligible` or `room.handover-failed`.
- **G-C — 25 s confirmation window (bug round #4, user-approved).** `ActiveRoomNotifier.defaultHandoverConfirmTimeout = 25 s` (`lib/presentation/providers/active_room_notifier.dart:107`) is not in the spec. CTL-39 names only 10 s.
- **G-D — the 10 s default is not pinned by a test.** `RehearsalHost` uses `handoverTimeout = RoomSessionStateMachine.handshakeTtl` (`rehearsal_host.dart:210,244`). Every test passes a shorter value, so changing the default would go unnoticed. Low risk.

### Payload / conjunction rule

- Payload fields are asserted by value: loop start and end, `metronomeOn`, `anchorPositionMs`, tempo fields, `MasterChanged` id, name, generation and nonce length, the offer's people and keys, and `RoomEnded.reason`.
- The CTL-25 conjunction is partly uncovered. Pause, mark loop start, mark loop end and `handOver` restarting the idle time have no test of their own (M10). Each action calls `_touch()` in code (`rehearsal_host.dart:514,521,536,551,719`).

---

## Discrimination Sensor

Run in a scratch `git worktree` at `D:/cantae_verify_wt`, a detached checkout of HEAD. The ignored generated file `app_database.g.dart` was copied in, and the scratch baseline was green (144 tests). Each mutant was applied, tested and restored, one at a time. The worktree was then removed and pruned. `git status --porcelain` in the real tree was empty before and after.

| # | File:line | Mutation | Tests run | Killed? |
| - | --------- | -------- | --------- | ------- |
| M1 | `lib/domain/rehearsal_room/room_playback_state.dart:46` | Loop cycle without the 500 ms breath (`+ loopBreathMs` removed) | domain/rehearsal_room, playback_applier | ✅ Killed (alignment n-th repetition, breath, CTL-45) |
| M2 | `lib/domain/rehearsal_room/playback_alignment.dart:64` | Jump scheduling `sinceEnd < 0` → `<= 0` (returns the current jump instead of the next) | playback_alignment, playback_applier | ✅ Killed ("exactly at a jump returns the next one"; applier CTL-05/09 never complete) |
| M3 | `lib/domain/rehearsal_room/room_idle_clock.dart` (warning) | `idleMs >= warnAfterMs` → `>` | room_idle_clock, rehearsal_host | ✅ Killed ("25:00 without activity warns") |
| M4 | `room_idle_clock.dart` (close) | `idleMs >= closeAfterMs` → `>` | room_idle_clock, rehearsal_host | ✅ Killed ("30:00 without activity expires") |
| M5 | `lib/domain/session/handover_secrets.dart:40` | Key derivation without `newMasterId` | handover_secrets, room_handover_singer, room_handover | ✅ Killed (exact HMAC; "another new master gives another key") |
| M6 | `lib/data/session/room_session_controller.dart:347` | mDNS filter `g >= expected` → `g >= expected − 1` (an older generation is accepted) | room_handover_singer/host, rehearsal_member_handover | ✅ Killed ("reaches only the newer generation"; "only an older generation: the return times out") |
| M7 | `lib/presentation/providers/active_room_notifier.dart:563` | Late-cancel path: the `HandoverCancelled` listener removed | active_room_handover | ✅ Killed ("a cancel after the answer: the new master closes its copy…") |
| M8 | `lib/presentation/providers/room_listening.dart:43` | The click ignores the local volume (`clickVolume` → `1.0`) | room_listening, master_room_notifier, controls E2E | ✅ Killed |
| M9 | `room_listening.dart:43` | "Silenciar" no longer mutes the click | room_listening | ✅ Killed (CTL-20) |
| M10 | `lib/data/rehearsal_room/rehearsal_host.dart:521` | `pause()` no longer restarts the idle time | rehearsal_host, master_room_notifier, controls E2E | ❌ Survived (near-equivalent, see below) |

**Sensor depth**: P0 expanded tier (10 manual behaviour-level mutants; Dart has no mutation tool in the project).
**Result**: 9/10 killed. M10 is near-equivalent: pause is only offered while playing, and while playing every probe tick (2 s) restarts the idle time (`RoomIdleClock.status(playing: true)`). Without the `_touch()`, the idle time starts at the last tick, at most 2 s before the pause. The test comment at `rehearsal_host_test.dart:1072-1073` says the same. It is logged as a minor fix task.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / surgical changes / no scope creep | ✅ Out-of-scope items are absent: no seek, no tempo editing in the room, no Visitante screen. |
| Matches patterns | ✅ `Result<S, F>` in the domain, with no `throw` in the new domain code (`HandoverSecrets.open` fails closed). Riverpod notifiers follow the existing ones. |
| Layers | ✅ `check_layers.py` OK; no Flutter import in `lib/domain/`. |
| Spec-anchored outcome check | ✅ with G-A..G-D flagged |
| Per-layer coverage (Test Coverage Matrix) | ✅ Domain unit tests list their failure modes first; loopback integration for host, member and controller; notifier, widget and screen tests; two E2E flows with printed artifacts. |
| Every test maps to an AC / edge case / Done-when | ✅ Tests are tagged by CTL id or by the task's Done-when (for example the T19 seeding tests and the T22 offer tests). |
| Guidelines followed | ✅ `CLAUDE.md`, `AGENTS.md` §3/§7. Note (pre-existing, project-wide): UI strings are literals in the providers and screens; the project has no localization file yet (`lib/l10n` and `*.arb` absent). |
| `SPEC_DEVIATION` added in range | 1: `lib/data/session/room_session_controller.dart:377` (`expectHandover` takes an optional `roomId`; the reason is documented and accepted in reviews Phase 4). It changes the design, not the spec. |

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (TEMP/TMP = `D:\tmp_cantae_flutter`)
- **Exit codes**: analyze 0 ("No issues found!"), format 0 (365 files, 0 changed), test 0, check_layers 0 ("OK")
- **Result**: 1821 passed, 0 failed, 0 skipped ("+1821: All tests passed!")
- **Test count before feature**: 1530 (rehearsal-room validation, `21fa526`)
- **Test count after feature**: 1821
- **Delta**: +291
- **Failures**: none. No flaky failure in this run.

### E2E artifacts (`flutter test test/e2e/rehearsal_room_controls_flow_test.dart test/e2e/master_handover_flow_test.dart` — exit 0, "+2: All tests passed!")

```
[controls-e2e] Marina hosts room 8551 with "Ave Verum Corpus" (72 BPM); Ana joined and loaded it
[controls-e2e] click track loaded silent on both engines: Marina 0.0, Ana 0.0
[controls-e2e] Marina marks the start at 0:10 (button now "Marcar fim do loop")
[controls-e2e] loop 0:10–0:20 set at 1800000022000; captions "Repetindo trecho 0:10–0:20" / "Repetindo trecho 0:10–0:20 · Mestre: Marina"
[controls-e2e] three repetitions: Marina starts the section at (1800000022500, 1800000033000, 1800000043500), Ana at (1800000022500, 1800000033000, 1800000043500) (expected [1800000022500, 1800000033000, 1800000043500]); Ana received 0 room messages meanwhile
[controls-e2e] "Desligar loop" at 1800000044500: Marina [pause, seekAllTo:11300, playAt:1800000044800], Ana [pause, seekAllTo:11300, playAt:1800000044800]; room goes on from 11000 ms
[controls-e2e] metronome on at 1800000046500: playAt Marina 1800000046800, Ana 1800000046800; click volume Marina 1.0, Ana 1.0; toast "Metrônomo ligado para todos"
[controls-e2e] Ana sets her click to 30 %: Ana 0.3, Marina 1.0
[controls-e2e] 25 min without activity: Marina sees "A sala fecha em 5 min sem atividade"; Ana still in the room
[controls-e2e] 30 min without activity: room closed; Marina's Biblioteca says "A sala fechou depois de 30 min sem atividade.", Ana is told "A sala fechou depois de 30 min sem atividade."
[handover-e2e] Marina hosts room 1650; Pedro and Ana joined and loaded "Ave Verum Corpus"
[handover-e2e] loop 0:10–0:20 set at 1800000022000; all three start the section at 1800000022500
[handover-e2e] Bia asks to come in and waits for Marina
[handover-e2e] Marina passed the master: Pedro hosts room 1650 (same id 62c1672175fb5a01); Pedro is told "Você agora é o Mestre.", Marina "Pedro agora é o Mestre."
[handover-e2e] Ana and Marina are back with Pedro (people: [Ana ready, Marina ready]); requests on Pedro: []; Ana is told "Pedro agora é o Mestre."
[handover-e2e] Bia's request ends as masterChanged ("A sala mudou de Mestre. Peça para entrar de novo.")
[handover-e2e] during the swap: Marina [], Pedro [], Ana [] (no pause, no reload)
[handover-e2e] next jump after the swap: Marina [1800000033000], Pedro [1800000033000], Ana [1800000033000] (expected 1800000033000)
[handover-e2e] a forged handover offer from Ana: Pedro still hosts, 2 people, no engine change
[handover-e2e] Pedro pauses for everyone at 1800000035000: Marina [pause, seekAllTo:12000], Pedro [pause, seekAllTo:12000], Ana [pause, seekAllTo:12000]
```

---

## Fix Plans (minor, non-blocking)

### Fix 1: pin the idle restart of each CTL-25 action (M10)
- **Root cause**: the CTL-25 test (`rehearsal_host_test.dart:1068`) checks song change, metronome and start. Pause, mark loop start/end and `handOver` are not checked one by one.
- **Fix task**: in a paused room with the warning showing, assert that a refused `pause()`, and in a playing room with a long probe interval, assert that `pause()` / `markLoopStart()` / `markLoopEnd()` move `lastActivity` to the action instant. Use a probe interval of 1 h, as in `active_room_handover_test`, so the tick cannot mask it.
- **Priority**: Minor

### Fix 2: spec text (G-A, G-C, G-B)
- Update CTL-06 to the AD-019 breath formula. Add the 25 s confirmation window to CTL-39's assumptions row. Optionally list the failure codes.
- **Priority**: Cosmetic (docs)

### Fix 3: pin the 10 s handover default (G-D)
- One assertion that a default `RehearsalHost` times out a handover at `RoomSessionStateMachine.handshakeTtl` (10 s).
- **Priority**: Minor

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| CTL-01..CTL-48 | Implementing | ✅ Verified (CTL-06 and CTL-39 with spec-text gaps G-A/G-C) |

(`spec.md` is not edited by the Verifier; the orchestrator applies the status change.)

---

## Summary

**Overall**: ✅ Ready (minor follow-ups)

**Spec-anchored check**: 48/48 ACs matched; 4 spec-precision gaps (G-A CTL-06 formula stale vs AD-019; G-B undeclared failure codes; G-C 25 s confirmation window; G-D 10 s default unpinned)
**Sensor**: 9/10 mutations killed; M10 survived (near-equivalent, ≤ 2 s)
**Gate**: 1821 passed, 0 failed; analyze/format/test/layers all exit 0

**What works**: loop marking and per-device wrap with no network messages; metronome on/off for everyone with a local click volume; idle warning and close at 25/30 min; master handover with sealed one-time keys, the generation-filtered return, no pause, and the late-cancel give-back.

**Residual risks (documented by the author, user-accepted)**: bug-round #8: a real network drop between the proof and the end of the handshake still locks the person out (AD-017 unchanged). Nothing has run on a device yet (`docs/device-test-rehearsal-room.md`).

**Next steps**: Fixes 1–3 (minor). Update `spec.md` traceability.

---

## Verifier follow-up

Fixes 1–3 and the traceability update are closed. No app code changed; no bug found.

| Gap | Commit | What closed it |
| --- | --- | --- |
| M10 / CTL-25 (Fix 1) | `b8014ac` | Four tests in `rehearsal_host_test.dart` "room inactivity": pause, "Marcar início do loop", "Marcar fim do loop" and "Passar mestre" each restart the idle time. |
| G-D (Fix 3) | `1298b77` | `rehearsal_host_handover_test.dart`: a default `RehearsalHost` has not failed the handover at 9.9 s and returns `room.handover-failed` before 11.5 s. The toast is the notifier's (already covered at `master_room_notifier_test.dart:769-771`). |
| G-B | `8c74b53` | `markLoopEnd` with no marked start → `room.no-loop-start`, no state sent, still playing. |
| G-A, G-B, G-C (Fix 2) | `2155cd4` | `spec.md`: CTL-06 uses the AD-019 formula; CTL-39 and the assumptions add the 25 s confirmation window and the return as a singer (bug round #4, option B); the failure codes are listed; CTL-01..CTL-48 → Verified. |

**Mutant-kill evidence** (one mutant at a time in `lib/data/rehearsal_room/rehearsal_host.dart`, restored with `git checkout` after each run):

| Mutant | Test | Result |
| --- | --- | --- |
| `pause()` without `_touch()` (`:521`) | pause restarts the time at the pause instant | killed: `:1111` `endedForInactivity` Expected false, Actual true |
| `markLoopStart()` without `_touch()` (`:536`) | "Marcar início do loop" restarts the time | killed: `:1132` Expected false, Actual true |
| `markLoopEnd()` without `_touch()` (`:551`) | "Marcar fim do loop" hides the warning | killed: `:1156` `closingSoon` Expected false, Actual true |
| `handOver()` without `_touch()` (`:719`) | "Passar mestre" hides the warning | killed: `:1182` `closingSoon` Expected false, Actual true |
| default handover timeout 9 s (`:210`) | the 10 s default | killed: `:224` done before 9.9 s |
| default handover timeout 12 s (`:210`) | the 10 s default | killed: `:228` 12013 ms, not < 11500 |

Sensor after the follow-up: 10/10 for M1–M10.

**Limits of the new tests**
- Pause and loop start act after a clock jump with no probe tick in between; the loop-start test then ends the song (no action) so the room stops without a restart.
- A loop end that is accepted keeps the room playing (looping, so the song never ends), and every way out of playing restarts the time on its own. Its `_touch()` is equivalent there. The test therefore uses a paused room with a marked start, where the end is refused (`room.not-playing`) but still counts as the master's tap. The screen does not offer that tap paused.
- The 10 s test runs in real time (about 10 s).

**Gate after the follow-up**: `flutter analyze` no issues; `dart format` 0 changed; `flutter test` 1827 passed (1821 + 6 new), 0 failed; `check_layers` OK. `validate_state` and `validate_spec` exit 0.
