# rehearsal-room — feature validation

## Validation: rehearsal-room - FAIL

**Result**: FAIL (1 AC gap, 3 surviving mutants, 3 spec-precision gaps)

**Date**: 2026-11-28
**Spec**: `.specs/features/rehearsal-room/spec.md`
**Diff range**: `8d9a0bc..042a2c0` (first feature commit `11c182a` docs spec/design/tasks, first code commit `896c037` T1; HEAD `042a2c0`)
**Verifier**: independent sub-agent (author ≠ verifier); evidence-or-zero

---

## Task Completion

| Task | Status | Notes |
| ---- | ------ | ----- |
| T1–T38 | ✅ Done | 38/38 tasks show `Status: ✅ Done`; no unchecked `- [ ]` box in tasks.md |

Ponytail reviews for all 9 phases are in `reviews.md`. Every "Must fix" there has a fix commit with a regression test that failed first (`1bc1559`, `8f315ba`, `bfaee53`, `4573d73`, `f2d019a`, `e0d9595`, `423c785`, `e27db8c`).

---

## Spec-Anchored Acceptance Criteria

Paths are relative to `test/` unless noted. "Spec outcome" is the value the spec sets. It was checked against the asserted value, not against the implementation.

### P1 Preparar a música

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-01 | manifest with id, name, author, version, tracks+naipe, custom name, delay, hash, size, lyrics on connect | `data/rehearsal_room/rehearsal_host_test.dart:180` (every field); `e2e/rehearsal_room_flow_test.dart:86`; `presentation/providers/active_room_rehearsal_test.dart:202` | ✅ PASS |
| REH-02 | request only tracks whose hash is missing | `data/rehearsal_room/rehearsal_member_test.dart:236` `requests() == [['t-soprano','t-baixo','t-playback']]` (duplicate hash requested once); `:274-276` no TransferBegin/Chunk | ✅ PASS |
| REH-03 | "pronto" for that id + version after hash + load with delays | `rehearsal_member_test.dart:239-249` `ready.songRevision`, `startDelayMs == 350`, sha per track | ✅ PASS |
| REH-04 | saved as received, with tracks + lyrics, visible in Biblioteca | `data/rehearsal_room/received_song_store_test.dart:90`; `rehearsal_member_test.dart:260` `(id, SongOrigin.received)`; `e2e/rehearsal_room_flow_test.dart:139` `received.origin == SongOrigin.received`; `presentation/providers/singer_room_notifier_test.dart:149` | ✅ PASS |
| REH-05 | received local copy replaced | `received_song_store_test.dart:112`; `domain/rehearsal_room/received_song_rule_test.dart:19` | ✅ PASS |
| REH-06 | created local copy untouched, room plays master's version | `received_song_store_test.dart:143`; `received_song_rule_test.dart:26` | ✅ PASS |
| REH-07 | "Cantor · carregando"; "N de M prontos · <nome> ainda carregando", M = connected + master | `presentation/providers/master_room_notifier_test.dart:161-184` ("1 de 2 prontos · … ainda carregando"); `presentation/widgets/participant_row_test.dart:80` `textContaining('Cantor · carregando')`; `presentation/screens/room_master/master_room_screen_test.dart:285` | ✅ PASS |
| REH-08 | "Cantor · pronto" in `accent` | `participant_row_test.dart:85` `color == colors.accent` (both themes); `master_room_screen_test.dart:307` | ✅ PASS |
| REH-09 | "Não deu para carregar a música." + "Tentar de novo"; row "Cantor · falha ao carregar" | `rehearsal_member_test.dart:283-299` (`transfer.hash-mismatch`, retries); `singer_room_notifier_test.dart:216`; `room_singer/singer_room_screen_test.dart:252`; `participant_row_test.dart:67,80` | ✅ PASS |
| REH-10 | retry asks only for the missing tracks | `rehearsal_member_test.dart:305-307` `requests().skip(before) == [['t-baixo']]` | ✅ PASS |
| REH-11 | "Escolha a música do ensaio" + "Escolher música"; singer "Aguardando o Mestre escolher a música" | `master_room_notifier_test.dart:125`; `master_room_screen_test.dart:267`; `singer_room_notifier_test.dart:176`; `singer_room_screen_test.dart:232` | ✅ PASS |
| REH-12 | "Trocar música" while stopped/paused opens `SongChoiceSheet` | `master_room_notifier_test.dart:214,320`; `master_room_screen_test.dart:347`; `domain/rehearsal_room/room_playback_authority_test.dart:160` | ✅ PASS |
| REH-13 | hidden while playing | `room_playback_authority_test.dart:169` `room.song-change-while-playing`; `master_room_screen_test.dart:333`; killed M15 | ✅ PASS |
| REH-14 | everyone unloads, back to loading, announcement shows new name | `rehearsal_host_test.dart:216,246`; `active_room_rehearsal_test.dart:187`; `rehearsal_member_test.dart:314` | ✅ PASS |
| REH-15 | no song data/tracks/commands from non-master | `rehearsal_host_test.dart:386`; `e2e/rehearsal_room_flow_test.dart:251-278` (forged playing state, forged room-ended, 64 raw bytes → no engine call, still paused) | ✅ PASS |

### P1 Iniciar e pausar

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-16 | start off with "Carregando a música neste aparelho" | `master_room_notifier_test.dart:142`; `master_room_screen_test.dart:285`; `rehearsal_host_test.dart:417`; killed M13 | ✅ PASS |
| REH-17 | start on while others still load | `rehearsal_host_test.dart:433,551`; `master_room_notifier_test.dart:161`; `master_room_screen_test.dart:307` | ✅ PASS |
| REH-18 | play command ≥ 2 s after send, per-person correction | `room_playback_authority_test.dart:45,55` `startLeadMs == 2000`, `anchorEpochMs == now+2000`; `rehearsal_host_test.dart:516` `anchorEpochMs == start0+2000+anaAhead` (7 s offset); `e2e/rehearsal_room_flow_test.dart:162` `>= 2000`; killed M1 | ⚠️ Spec-precision gap (see G5): spec says "corrigido pela latência estimada", the design and tests use the clock offset |
| REH-19 | master schedules own start at the same instant, no network | `rehearsal_host_test.dart:512` `engine.calls == ['seekAllTo:0','playAt:${start0+2000}']`; `e2e/rehearsal_room_flow_test.dart:161` `anaStart == marinaStart` | ✅ PASS |
| REH-20 | at the instant every device plays all tracks from the position | `data/rehearsal_room/playback_applier_test.dart:59`; `rehearsal_member_test.dart:447-448` | ✅ PASS |
| REH-21 | "Pausar para todos" + "Tocando · m:ss de m:ss" | `master_room_notifier_test.dart:189`; `master_room_screen_test.dart:333` ("Tocando · 0:52 de 2:58"); `e2e/rehearsal_room_flow_test.dart:197` | ✅ PASS |
| REH-22 | all pause at the master's position at the tap | `room_playback_authority_test.dart:81` `8500`; `rehearsal_host_test.dart:525-528`; `e2e/rehearsal_room_flow_test.dart:177-178` both `['pause','seekAllTo:3000']` | ✅ PASS |
| REH-23 | "Continuar para todos" + "Pausado · m:ss de m:ss" | `master_room_notifier_test.dart:214`; `master_room_screen_test.dart:347` | ✅ PASS |
| REH-24 | resume from the paused position, same ≥ 2 s scheduling | `room_playback_authority_test.dart:125-126` (8500 at now+2000); `rehearsal_host_test.dart:538-540`; `e2e/rehearsal_room_flow_test.dart:194-195`; killed M2 | ✅ PASS |
| REH-25 | end → all stop, 0:00, back to "Iniciar para todos" | `room_playback_authority_test.dart:131`; `rehearsal_host_test.dart:587-602`; `playback_applier_test.dart:112,125,138`; `domain/rehearsal_room/playback_alignment_test.dart:79` | ✅ PASS |
| REH-26 | late-ready plays at the current room point | `rehearsal_host_test.dart:545,569`; `playback_alignment_test.dart:47` | ✅ PASS |
| REH-27 | singer sees `PlaybackProgress` at the room position, no control | `singer_room_notifier_test.dart:232`; `singer_room_screen_test.dart:264`; `presentation/widgets/playback_progress_test.dart:64` | ✅ PASS |
| REH-28 | past instant → position for the elapsed time | `playback_alignment_test.dart:47`; `playback_applier_test.dart:105`; killed M3 | ✅ PASS |

### P1 Naipe, mix e letra

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-29 | only song naipes, S/C/T/B then custom | `domain/rehearsal_room/room_mix_plan_test.dart` options group (header `:11`); `presentation/widgets/naipe_selector_test.dart:58`; `master_room_notifier_test.dart:286` | ✅ PASS |
| REH-30 | none chosen → all equal + "Escolha seu naipe" | `room_mix_plan_test.dart:56` all 1.0; `presentation/providers/room_listening_test.dart:78`; `singer_room_screen_test.dart:264` | ✅ PASS |
| REH-31 | naipe = mix, rest + Playback = 1 − mix, no stop, toast "Naipe: <nome>" | `room_mix_plan_test.dart:63`; `room_listening_test.dart:88-99` (`toasts == ['Naipe: Tenor']`, only `volume:` calls) | ✅ PASS |
| REH-32 | labels > 0,6 / 0,4–0,6 / < 0,4 | `room_mix_plan_test.dart:241-259` (0.6 and 0.4 even, 0.61 moreYou, 0.39 moreChoir); `room_listening_test.dart:112` (0.7 / 0.3); `presentation/widgets/mix_slider_test.dart:13-40` texts | ✅ PASS |
| REH-33 | song change clears naipe, mix 0,5 | `room_listening_test.dart:153,165` `mix == 0.5`, `naipe == null` | ✅ PASS |
| REH-34 | master shows the naipe badge | `rehearsal_host_test.dart:356`; `rehearsal_member_test.dart:393`; `participant_row_test.dart:111` | ✅ PASS |
| REH-35 | naipe outside the song ignored | `rehearsal_host_test.dart:356`; `room_mix_plan_test.dart:202`; killed M17 | ✅ PASS |
| REH-36 | silence → all 0, timeline runs, toasts "Áudio silenciado" / "Áudio de volta" | `room_mix_plan_test.dart:88`; `room_listening_test.dart:198` | ✅ PASS |
| REH-37 | `LyricView` at room point, "Próxima é sua" | `presentation/widgets/lyric_view_test.dart:109`; `singer_room_screen_test.dart:282` | ✅ PASS |
| REH-38 | "Esta música não tem letra sincronizada." | `singer_room_notifier_test.dart:202`; `singer_room_screen_test.dart:300`; `master_room_screen_test.dart:469` | ✅ PASS |
| REH-39 | "Pessoas / Letra" switch on the master | `master_room_notifier_test.dart:310`; `master_room_screen_test.dart:445` | ✅ PASS |

### P1 Conexão fraca, sem rede e volta

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-40 | `StatusPill.synced` "Sincronizado" | `rehearsal_member_test.dart:474`; `singer_room_screen_test.dart:232`; `presentation/widgets/status_pill_test.dart:101` | ✅ PASS |
| REH-41 | 5 s silence → "Conexão fraca" | `rehearsal_member_test.dart:477-482` (4999 ms synced, 5000 ms weak); `singer_room_screen_test.dart:320`; killed M12 | ✅ PASS |
| REH-42 | probe every 2 s, latency in ms on the row | `rehearsal_host_test.dart:608` (interval injected as 60 ms); `participant_row_test.dart:99` "38 ms" | ❌ GAP: the 2 s interval (and 1 s timeout) is never asserted. M11 and M16 survived (G3) |
| REH-43 | > 150 ms or 3 misses → `warningInline` + banner text | `domain/rehearsal_room/connection_quality_tracker_test.dart:23-44` (150 not weak, 151 weak, 2 vs 3 misses); `rehearsal_host_test.dart:629`; `master_room_notifier_test.dart:262-266` (exact banner); `master_room_screen_test.dart:377`; `participant_row_test.dart:106`; killed M5 | ✅ PASS |
| REH-44 | 3 replies in a row **below** 150 ms clear it | `connection_quality_tracker_test.dart:65-70` recovers with `onReply(150)` as the third reply | ⚠️ Spec-precision gap (G4): the test asserts the design's ≤ 150, not the spec's "abaixo de 150" |
| REH-45 | audio keeps playing; "× Sem rede", card texts, "Reconectando… tentativa N" | `rehearsal_member_test.dart:516-520` (`anaEngine.calls isEmpty`); `e2e/rehearsal_room_flow_test.dart:213-218`; `singer_room_notifier_test.dart:67-76`; `singer_room_screen_test.dart:329-343` | ✅ PASS |
| REH-46 | retry 3 s after a failure, 5 s per try; "Reconectar agora" | `domain/rehearsal_room/reconnect_policy_test.dart:29-41` (3 s / 5 s); `rehearsal_member_test.dart:548` | ✅ PASS |
| REH-47 | < 2 min + proof of previous key → accepted, no approval, new handshake | `domain/session/room_session_state_machine_rejoin_test.dart:73`; `data/session/room_rejoin_master_test.dart:154,201`; `data/session/room_rejoin_singer_test.dart:148`; `e2e/rehearsal_room_flow_test.dart:243` `pendingAgain isEmpty`; killed M8 | ✅ PASS |
| REH-48 | > 2 min, voluntary exit or bad proof → refused | `room_session_state_machine_rejoin_test.dart:82,91`; `room_rejoin_master_test.dart:260,277,290`; killed M7, M10 | ✅ PASS |
| REH-49 | return applies room state: pause/stop if paused, **realign if the room plays**; back to "Sincronizado" | paused branch: `rehearsal_member_test.dart:529`, `e2e/rehearsal_room_flow_test.dart:242` `['pause','seekAllTo:5000']`. Playing branch: no test | ❌ GAP (G1): with the room still playing, the return does nothing to the engine (probe below) |
| REH-50 | > 2 min or refusal → "Não deu para voltar à sala." + "Sair" / "Pedir para entrar de novo" | `reconnect_policy_test.dart:19-24` (120 000 / 120 001); `rehearsal_member_test.dart:561-573,576`; `singer_room_notifier_test.dart:87`; `singer_room_screen_test.dart:374,388`; killed M6 | ✅ PASS |
| REH-51 | "Cantor · sem rede", counts for the limit of 8 | `participant_row_test.dart:68,80`; `rehearsal_host_test.dart:696-704`; `room_session_state_machine_rejoin_test.dart:207,218` | ✅ PASS |
| REH-52 | after 2 min removed, slot freed | `room_session_state_machine_rejoin_test.dart:231-242` (2 min kept, 2 min + 1 ms freed); `rehearsal_host_test.dart:706-713` | ✅ PASS |

### P1 Encerrar e sair

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-53 | `ConfirmSheet` "Encerrar a sala? Todos saem e o áudio para." | `master_room_screen_test.dart:530-531` | ✅ PASS |
| REH-54 | notify each, stop, close, invalidate keys, Biblioteca | `rehearsal_host_test.dart:672-674` (`order == ['ended','closed']`, `stop`, `disconnected`); `active_room_rehearsal_test.dart:239`; `e2e/rehearsal_room_flow_test.dart:284-292` | ✅ PASS |
| REH-55 | stop, no reconnect, Biblioteca, toast "O Mestre encerrou a sala." | `rehearsal_member_test.dart:587-598` (`attempt == 0`); `e2e/rehearsal_room_flow_test.dart:287-291`; `presentation/screens/library/library_screen_test.dart:379` | ✅ PASS |
| REH-56 | `ConfirmSheet` "Sair da sala? Seu áudio para."; notify, stop, Biblioteca | `singer_room_screen_test.dart:400-401`; `rehearsal_member_test.dart:601-614`; `active_room_rehearsal_test.dart:260` | ✅ PASS |
| REH-57 | removed at once, slot freed, toast "<nome> saiu da sala." | `rehearsal_host_test.dart:678-691`; `master_room_notifier_test.dart:269-280`; `master_room_screen_test.dart:580`; `room_rejoin_master_test.dart:308` | ✅ PASS |
| REH-58 | routes open the real rooms | `presentation/routing/app_router_test.dart:145,157`; `e2e/room_entry_flow_test.dart:140` | ✅ PASS |

### P2 Tela bloqueada

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-59 | notification: song, "Sala de <Mestre>", duration, position, playing | `presentation/providers/room_now_playing_bridge_test.dart:91,168` | ✅ PASS |
| REH-60 | master Pause/Play → for everyone | `room_now_playing_bridge_test.dart:110` | ✅ PASS |
| REH-61 | singer Pause/Play → silence locally | `room_now_playing_bridge_test.dart:178` | ✅ PASS |
| REH-62 | seek ignored | `room_now_playing_bridge_test.dart:131,202` | ✅ PASS |
| REH-63 | notification removed on leave/end | `room_now_playing_bridge_test.dart:147,212` | ✅ PASS |
| REH-64 | one `audio_service` handler; `BackgroundAudioHandler` removed | Structural only: `lib/infrastructure/audio/background_audio_bootstrap.dart:57` is the only `AudioService.init`; `lib/infrastructure/audio/background_audio_handler.dart` deleted in the diff; no test | ⚠️ Spec-precision gap (G6): structural AC, no test (compile + grep evidence) |

### Edge cases

| AC | Spec-defined outcome | `file:line` + assertion | Result |
| -- | -------------------- | ----------------------- | ------ |
| REH-65 | 8 + one away → "Sala cheia" | `room_session_state_machine_rejoin_test.dart:207` room-full | ✅ PASS |
| REH-66 | song change cancels old transfer, partials deleted | `rehearsal_member_test.dart:314`; `rehearsal_host_test.dart:305`; `data/transfer/chunked_file_receiver_test.dart:581,650` | ✅ PASS |
| REH-67 | superseded song data dropped by the singer | `rehearsal_member_test.dart:343` | ✅ PASS (singer side). The master-side revision guard is not discriminated (G2) |
| REH-68 | dropped while paused stays paused, "Seu áudio está pausado." | `rehearsal_member_test.dart:534-545`; `singer_room_notifier_test.dart:80`; `singer_room_screen_test.dart:356`; killed M14 | ✅ PASS |
| REH-69 | "pronto" for a song that is no longer the room's ignored | `rehearsal_host_test.dart:303-322` (a **different** song id only) | ⚠️ Weak: M18 (song id checked, revision ignored) survived (G2) |
| REH-70 | "Uma faixa desta música não abre neste aparelho." + "Trocar música", start off | `rehearsal_host_test.dart:417`; `master_room_notifier_test.dart:241-251`; `master_room_screen_test.dart:363` | ✅ PASS |
| REH-71 | Modo solo blocked, toast "Saia da sala para usar o Modo solo." | `presentation/routing/open_solo_player_test.dart:58`; `presentation/screens/song_detail/song_detail_screen_test.dart:554`; `presentation/screens/history/rehearsal_history_screen_test.dart:210` | ✅ PASS |
| REH-72 | 10 s silence with open socket → close, offline path | `rehearsal_member_test.dart:619-643` (9999 ms weak only; 10000 ms → weak, offline, synced; no `stop`) | ✅ PASS |

**Status**: ❌ Gaps present. 64 ACs ✅. 2 ❌ (REH-42, REH-49). 4 ⚠️ (REH-18, REH-44, REH-64 spec precision; REH-69 weak test).

### REH-49 probe (scratch worktree only)

A temporary test was added to the scratch copy of `test/data/rehearsal_room/rehearsal_member_test.dart` in the "away from the room" group. Steps: start the room, drop Ana, move the clock 5 s, restore the network, wait for "Sincronizado" and the ready row. Output: `[probe-reh49] ana engine after return: []`, `Expected: non-empty, Actual: []`. Cause: the master re-sends the same `stateRevision`. `RehearsalMember._onState` (`lib/data/rehearsal_room/rehearsal_member.dart:264`) keeps the old state, and `PlaybackApplier._apply` drops it (`lib/data/rehearsal_room/playback_applier.dart:54` `if (state.stateRevision <= _lastRevision) return;`). The probe was discarded with the worktree.

---

## Discrimination Sensor

Scratch: `git worktree add D:/tmp_cantae_flutter/verify-wt HEAD`. It was put on D: because C: had 539 MB free. The ignored generated `app_database.g.dart` was copied in so the data and screen tests compile. An unmutated control run of `test/data/rehearsal_room`, `room_rejoin_singer_test`, `screens/room_master` and `screens/room_singer` passed (101 tests). A first pass of M10–M18 without the generated file failed to compile, so those runs were discarded and repeated.

| Mutation | File:line | Description | Tests run | Killed? |
| -------- | --------- | ----------- | --------- | ------- |
| M1 | `lib/domain/rehearsal_room/room_playback_authority.dart:29` | `nowMs + startLeadMs` → `nowMs` (no 2 s lead) | authority test | ✅ Killed |
| M2 | `lib/domain/rehearsal_room/room_playback_authority.dart:28` | resume anchors 0 instead of the paused position | authority test | ✅ Killed |
| M3 | `lib/domain/rehearsal_room/playback_alignment.dart:47` | late path plays from the old anchor position | alignment test | ✅ Killed |
| M4 | `lib/domain/rehearsal_room/clock_offset_estimator.dart:22` | longest round trip instead of shortest | estimator test | ✅ Killed |
| M5 | `lib/domain/rehearsal_room/connection_quality_tracker.dart:28` | weak after 4 misses (`>=` → `>`) | tracker test | ✅ Killed |
| M6 | `lib/domain/rehearsal_room/reconnect_policy.dart:13` | expiry at exactly 120 000 ms (`>` → `>=`) | policy test | ✅ Killed |
| M7 | `lib/domain/session/room_session_state_machine.dart:285` | rejoin window 2 min → 4 min | state-machine rejoin + master rejoin | ✅ Killed |
| M8 | `lib/domain/session/room_session_state_machine.dart:150` | `completeHandshake` keeps the old `lastAcceptedSequence` | `test/domain/session` + rejoin tests | ✅ Killed |
| M9 | `lib/domain/session/room_session_state_machine.dart:187` | `acceptEnvelope` never advances the sequence (replay accepted) | `test/domain/session` + controller test | ✅ Killed |
| M10 | `lib/data/session/room_session_controller.dart:793` | rejoin proof always accepted | master + singer rejoin tests | ✅ Killed |
| M11 | `lib/presentation/providers/active_room_notifier.dart:78` | production probe interval 2 s → 5 s | `test/presentation/providers`, `test/e2e` (291) | ❌ Survived → fix G3 |
| M12 | `lib/data/rehearsal_room/rehearsal_member.dart:141` | weak after 6 s instead of 5 s | member test | ✅ Killed |
| M13 | `lib/presentation/providers/master_room_notifier.dart:100` | start enabled before this phone is ready | master notifier + screen | ✅ Killed |
| M14 | `lib/presentation/providers/singer_room_notifier.dart:102` | paused offline shows "continua tocando" | singer notifier + screen | ✅ Killed |
| M15 | `lib/presentation/screens/room_master/master_room_screen.dart:207` | "Trocar música" shown while playing | master screen | ✅ Killed |
| M16 | `lib/data/rehearsal_room/rehearsal_host.dart:121` | host default probe interval 2 s → 5 s | `test/data/rehearsal_room`, providers, e2e (343) | ❌ Survived → fix G3 |
| M17 | `lib/data/rehearsal_room/rehearsal_host.dart:556` | naipe outside the song accepted | host test | ✅ Killed |
| M18 | `lib/data/rehearsal_room/rehearsal_host.dart:513` | `_isCurrent` ignores `songRevision` (id only) | host test (18) | ❌ Survived → fix G2 |

**Sensor depth**: expanded (18 manual mutants across domain, session, data, notifiers, screen)
Sensor outcome: 15/18 killed, 3 survived.
Isolation: the real tree's `git status --porcelain` was empty before the sensor and empty after `git worktree remove --force`, so the two match.

---

## Code Quality

| Principle | Status |
| --------- | ------ |
| Minimum code / no scope creep | ✅ Loop, metronome, Visitor and Passar mestre are all out |
| Surgical changes | ✅ The retired Phase 4 code was removed with its tests (T15, T36) |
| Matches patterns | ✅ Riverpod notifiers, `Result`, failure-first headers in every test file |
| Domain layer purity | ✅ `scripts/check_layers.py` OK |
| Spec-anchored outcome check | ⚠️ REH-44 asserts the design value (≤ 150), REH-18 asserts the offset instead of "latência" |
| Per-layer coverage (domain 1:1; e2e happy + edge + error) | ⚠️ The REH-49 playing branch and the REH-42 cadence are missing |
| Every test maps to a requirement | ✅ The REH tags cover 71 of 72 ACs. REH-64 has no test |
| Documented guidelines: `CLAUDE.md`, `AGENTS.md` §3/§7, `docs/design/*` | ⚠️ UI strings are Dart literals (for example `lib/presentation/providers/master_room_notifier.dart:121`). AGENTS.md §3 wants them in a localization file, but the repo has no l10n setup (no `.arb`, no `AppLocalizations`). This debt is project-wide and older than this feature, so it is not counted as a feature gap |

SPEC_DEVIATIONs added by this feature, each with a reason in the code:
- `lib/data/rehearsal_room/playback_applier.dart:43` adds `songLoaded()`, because the duration is unknown before the song loads.
- `lib/domain/rehearsal_room/reconnect_policy.dart:22` adds a read-only `attempt` plus `nextAttempt()`.
- `lib/presentation/providers/master_room_notifier.dart:144` shows "Pedro e mais N ainda carregando". This one is recorded in UI_SPEC §6.9.

---

## Edge Cases

- [x] REH-65, REH-66, REH-67 (singer), REH-68, REH-70, REH-71, REH-72 handled and tested
- [ ] REH-69 / REH-67 on the master side: the old-revision guard for the same song id is not tested (G2)

---

## Gate Check

- **Gate command**: `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` (PATH `/d/flutter/bin`, TEMP/TMP `D:\tmp_cantae_flutter`)
- **Outcome**: exit 0. Analyzer: "No issues found!". Format: 338 files, 0 changed. Tests: 1526 passed, 0 failed, 0 skipped. check_layers OK
- **Test count before feature**: 1177 (room-entry validation)
- **Test count after feature**: 1526
- **Delta**: +349. Retired Phase 4 tests and the temporary room screens' 20 tests were removed with their code, as described in design.md, so no coverage was lost
- **Known intermittent** (`rehearsal_member_test` "the attempts stop after 2 min with rejoinFailed"): it passed in this full run, so no rerun was needed

---

## Fix Plans

### G1 (Major): REH-49, a return while the room plays does not realign
- **Root cause**: after a return the master re-sends the current state with the same `stateRevision`. `RehearsalMember._onState` (`lib/data/rehearsal_room/rehearsal_member.dart:264`) and `PlaybackApplier._apply` (`lib/data/rehearsal_room/playback_applier.dart:54`) treat it as already applied, so the engine is never re-seeked to the room position.
- **Fix task**: on a successful return, make the next state apply even at the same revision. Either the member tells the applier to accept the next state after a rejoin, or the applier keys on (revision, connection epoch). Then run `PlaybackAlignment.plan` (PlayFrom at `positionAt(now+300)`).
- **Verify**: a red-first test in `rehearsal_member_test.dart` "away from the room": start → drop → clock + 5 s → return with no pause. Assert `anaEngine.calls == ['pause','seekAllTo:<room pos at now+300>','playAt:<now+300+offset>']`.
- **Done when**: that test is green and the REH-45/46/49/68 tests stay green.

### G2 (Minor): master-side revision guard not discriminated (REH-67/69)
- **Fix task**: add a test to `rehearsal_host_test.dart` where the master picks the **same** song again (new `songRevision`, same id). A `TrackRequest` and a `Ready` carrying the old revision must start no transfer and leave the row "carregando".
- **Done when**: mutant M18 (`_isCurrent` without the revision) is killed.

### G3 (Minor): REH-42 cadence untested
- **Fix task**: expose the defaults as constants (`RehearsalHost.defaultProbeInterval = 2 s`, `defaultProbeTimeout = 1 s`) and use them in `RoomRehearsals`. Assert them in a test, or run a fake-async test that counts probes over 6 s at the default interval and expects 3 or 4.
- **Done when**: M11 and M16 are killed.

### G4 (Spec precision): REH-44 at exactly 150 ms
- The spec says recovery needs replies "abaixo de 150 ms". The design (`ConnectionQualityTracker`: "3 respostas seguidas ≤ 150 ms"), the code (`lib/domain/rehearsal_room/connection_quality_tracker.dart:16`) and the test (`test/domain/rehearsal_room/connection_quality_tracker_test.dart:69`) count 150 ms as good.
- **Fix task**: the user decides. Either amend REH-44 to "até 150 ms", or change the code so recovery needs < 150 ms and update the test.

### G5 (Spec precision): REH-18 "corrigido pela latência estimada"
- The implementation shifts by the measured clock offset (AD-016), which accounts for one-way latency. The tests assert the offset shift (`rehearsal_host_test.dart:516`).
- **Fix task**: reword REH-18 to "no relógio daquela pessoa (offset medido pelas sondagens)".

### G6 (Spec precision): REH-64 has no test
- **Fix task**: either accept the structural evidence explicitly in the spec, or add a test that the bootstrap registers exactly one handler type.

---

## Requirement Traceability Update

| Requirement | Previous Status | New Status |
| ----------- | --------------- | ---------- |
| REH-01..17, 19..41, 43, 45..48, 50..63, 65..68, 70..72 | Implementing | ✅ Verified |
| REH-18, REH-44, REH-64 | Implementing | ⚠️ Verified with a spec-precision note |
| REH-42 | Implementing | ❌ Needs fix (G3) |
| REH-49 | Implementing | ❌ Needs fix (G1) |
| REH-69 | Implementing | ❌ Needs fix (G2, test only) |

---

## Summary

**Overall**: ❌ Not Ready (verdict FAIL)

**Spec-anchored check**: 64/72 ACs match the spec outcome. Gaps: 2 ❌ (REH-42, REH-49), 3 ⚠️ spec precision (REH-18, REH-44, REH-64), 1 ⚠️ weak test (REH-69).
**Sensor**: 15/18 mutations killed (M11, M16, M18 survived)
**Gate**: 1526 passed, 0 failed

**What works**: preparing the song with hash dedup and received-song storage; start, pause and continue on each phone's clock with the 2 s lead; late join; end of song; naipe, mix and silence; lyrics; weak connection at 150 ms and after 3 misses; the 5 s and 10 s silence watchdog; offline audio continuity; rejoin with key proof inside 2 min; ending and leaving; lock screen; forged and wrong-role messages ignored (E2E).

**Next steps**: G1 (code fix plus a red-first regression test), then G2 and G3 (tests). The user decides G4, G5 and G6. Then run the Verifier again (iteration 1 of 3).
