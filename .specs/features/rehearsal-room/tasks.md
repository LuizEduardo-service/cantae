# Sala de ensaio (núcleo) (rehearsal-room) Tasks

## Execution Protocol (MANDATORY -- do not skip)

Implement these tasks with the `tlc-spec-driven` skill: **activate it by name and follow its Execute flow and Critical Rules.** Do not search for skill files by filesystem path. The skill is the source of truth for the full flow (per-task cycle, sub-agent delegation, adequacy review, Verifier, discrimination sensor).

**If the skill cannot be activated, STOP and tell the user - do not proceed without it.**

**Ponytail review (user request, 2026-11-28):** at the end of each phase, review the phase's diff with the `ponytail-review` method (correct → safe → load → tested → fast → lean; every finding needs a concrete case). The plugin is installed but not registered in this harness, so the method is read from `~/.claude/plugins/cache/ponytail/ponytail/5.3.3/skills/ponytail-review/SKILL.md`. "Must fix" and "Should fix" findings are applied before the next phase: a bug gets a red-first regression test in the same commit as its fix (`fix(rehearsal-room): ...`); a lean/cleanup gets `refactor(rehearsal-room): ...`. The review report goes into `.specs/features/rehearsal-room/reviews.md`, one section per phase.

---

**Design**: `.specs/features/rehearsal-room/design.md`
**Status**: Approved

---

## Test Coverage Matrix

> Generated from codebase, project guidelines, and spec - confirm before Execute. Guidelines found:
> - `AGENTS.md` §5/§7: a widget test per component (states, dark theme, semantics); every screen state; 130 % font; ≥ 44 dp.
> - `CLAUDE.md`: failure-first for isolated systems (failure modes listed in the test file header before the code); E2E for features with a reviewable artifact.
> - AD-005 (E2E first, failure-first isolation), AD-010 (repositories on `NativeDatabase.memory()`).
> - Memory: every bug gets a failing regression test in the same commit as its fix.
>
> Sampled: `test/domain/session/*_test.dart`, `test/data/session/room_session_controller_test.dart` (loopback TCP + `InMemoryRoomDiscovery`), `test/data/transfer/chunked_file_receiver_test.dart`, `test/presentation/providers/solo_player_notifier_test.dart`, `test/presentation/widgets/status_pill_test.dart`, `test/e2e/room_entry_flow_test.dart`.

| Code Layer | Required Test Type | Coverage Expectation | Location Pattern | Run Command |
| ---------- | ------------------ | -------------------- | ---------------- | ----------- |
| Domain (`rehearsal_room/`, session state machine) | unit (failure modes first) | All branches; 1:1 to the REH ACs the class owns; every boundary (150 ms, 3 misses, 2 min, 2 s lead, 0 / duration, revision order) | `test/domain/rehearsal_room/*_test.dart`, `test/domain/session/*_test.dart` | `flutter test test/domain` |
| Data (wire codecs) | unit | Round-trip of every new message, truncated bytes, unknown tag → no exception | `test/data/session/*_message_test.dart` | `flutter test test/data/session` |
| Data (controller, host, member, applier, store) | integration (loopback TCP + in-memory discovery + `RecordingAudioEngine` + injected clock; DB in memory) | Every REH AC the class owns on the wire, incl. forged/old-revision/wrong-role messages and failure paths | `test/data/session/*_test.dart`, `test/data/rehearsal_room/*_test.dart` | `flutter test test/data` |
| Retired code | none | Deleted with its tests; build gate proves nothing else depended on it | - | build gate |
| Presentation (notifiers, bridge, guard) | unit (fake host/member streams or loopback controllers) | Every state and transition of `MasterRoomState` / `SingerRoomState`, every action, every toast | `test/presentation/providers/*_test.dart` | `flutter test test/presentation/providers` |
| Presentation (widgets) | widget | Every variant, dark theme, semantics, ≥ 44 dp, 130 % font | `test/presentation/widgets/*_test.dart` | `flutter test test/presentation/widgets` |
| Presentation (screens, routes) | widget (e2e-equivalent) | Every spec state with its text and action, confirmations, navigation, both themes, 360 dp at 130 % | `test/presentation/screens/room_master/*_test.dart`, `test/presentation/screens/room_singer/*_test.dart` | `flutter test test/presentation/screens` |
| Feature flow | widget e2e (two real controllers on loopback TCP, in-memory discovery, DB in memory, recording engines) | Criar sala com música → Cantor entra → prepara → Iniciar → Pausar → Continuar → queda e volta → Encerrar; artifact = printed log `[rehearsal-e2e] ...` | `test/e2e/rehearsal_room_flow_test.dart` | `flutter test test/e2e` |
| Docs / device script | none | Build gate | - | build gate |

## Gate Check Commands

| Gate Level | When to Use | Command |
| ---------- | ----------- | ------- |
| Quick | After a task with tests in one area | `flutter test <changed test file(s)>` |
| Full | After a task that changes a shared contract (state machine, controller, messages, ActiveRoom, routing) | `flutter test` |
| Build | After phase completion (before the ponytail review) | `flutter analyze && dart format --set-exit-if-changed lib test integration_test && flutter test && python scripts/check_layers.py` |

Flutter lives at `D:\flutter\bin` (AD-007).

---

## Execution Plan

Phases are ordered and run sequentially - each phase completes before the next begins, and tasks within a phase execute in order. Each phase ends with the Build gate and the ponytail review.

### Phase 1: Domain — reprodução e relógio

```
T1 → T2 → T3
T4 → T5
```

### Phase 2: Domain — música, escuta e volta

```
T6 → T7 → T8
T9
T10
```

### Phase 3: Sessão — volta à sala

```
T11 → T12 → T13 → T14
```

### Phase 4: Protocolo da sala e peças de dados

```
T14 → T15 → T16 → T17
T16 → T18
```

### Phase 5: Orquestração do Mestre

```
T18 → T19 → T20 → T21
```

### Phase 6: Orquestração do Cantor

```
T21 → T22 → T23 → T24
```

### Phase 7: Componentes

```
T25
T26
T27
```

### Phase 8: Estado da aplicação

```
T24 → T28 → T29 → T30 → T32
T29 → T31 → T32
T33
```

### Phase 9: Telas, rotas, E2E e docs

```
T32 → T34 → T36
T32 → T35 → T36
T36 → T37 → T38
```

---

## Task Breakdown

### T1: `RoomPlaybackState` + `RoomPhase`

**What**: Valor da reprodução da sala com `positionAt(now, durationMs)` e `shiftedBy(offsetMs)`.
**Where**: `lib/domain/rehearsal_room/room_playback_state.dart`
**Depends on**: None
**Reuses**: padrão de entidades `const` (AD-006)
**Requirement**: REH-20, REH-22, REH-27

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes listed in the test header first: posição tocando antes/depois da âncora, limite em `durationMs`, pausado/parado ignoram o tempo, `shiftedBy` só move o instante.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_playback_state_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the room playback state`
**Status**: ✅ Done

---

### T2: `RoomPlaybackAuthority`

**What**: Transições do Mestre `start` / `pause` / `end` / `changeSong` com guardas, `startLeadMs = 2000` e `stateRevision` crescente.
**Where**: `lib/domain/rehearsal_room/room_playback_authority.dart`
**Depends on**: T1
**Reuses**: `Result`, `Failure` (AD-002)
**Requirement**: REH-13, REH-14, REH-18, REH-22, REH-24, REH-25

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first: start tocando, pause parado, trocar música tocando (`room.song-change-while-playing`), start sem música, revisão nunca volta.
- [x] Start âncora = posição atual em `now + 2000`; pause = `positionAt(now)`; continue = posição pausada; end = parado em 0; changeSong = nova `songRevision`, parado em 0.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_playback_authority_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the master playback authority`
**Status**: ✅ Done

---

### T3: `PlaybackAlignment`

**What**: Função pura que leva estado + agora + duração a `PlayFrom` / `HoldAt` / `Finished`.
**Where**: `lib/domain/rehearsal_room/playback_alignment.dart`
**Depends on**: T2
**Reuses**: T1
**Requirement**: REH-20, REH-25, REH-26, REH-28, REH-49

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: âncora no futuro, no passado (entra `lateLeadMs` à frente na posição certa), exatamente agora, posição ≥ duração → `Finished`, pausado/parado → `HoldAt`, duração 0.
- [x] Gate: `flutter test test/domain/rehearsal_room/playback_alignment_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the playback alignment plan`
**Status**: ✅ Done

---

### T4: `ClockOffsetEstimator`

**What**: Offset e latência por pessoa a partir de `(t0, t1, t3)`, menor ida e volta entre as últimas 5.
**Where**: `lib/domain/rehearsal_room/clock_offset_estimator.dart`
**Depends on**: None
**Reuses**: substitui `LatencyEstimator` (retirado em T15)
**Requirement**: REH-18, REH-42

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: sem amostra → `null`; `t3 < t0` descartada; 6ª amostra tira a 1ª; offset vem da menor ida e volta; relógio do Cantor adiantado e atrasado.
- [x] Gate: `flutter test test/domain/rehearsal_room/clock_offset_estimator_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the clock offset estimator`
**Status**: ✅ Done

---

### T5: `ConnectionQualityTracker`

**What**: Regra de conexão fraca do Mestre (150 ms, 3 faltas; volta após 3 boas).
**Where**: `lib/domain/rehearsal_room/connection_quality_tracker.dart`
**Depends on**: T4
**Reuses**: NONE
**Requirement**: REH-43, REH-44

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: 150 exato não é fraca, 151 é; 2 faltas não, 3 sim; uma boa no meio zera as faltas; 2 boas não recuperam, 3 sim; uma ruim no meio da recuperação recomeça a contagem.
- [x] Gate: `flutter test test/domain/rehearsal_room/connection_quality_tracker_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the connection quality rule`
**Status**: ✅ Done

---

### T6: `RoomSongManifest` + `ManifestTrack` + `validate`

**What**: Dados da música da sala e a validação de entrada.
**Where**: `lib/domain/rehearsal_room/room_song_manifest.dart`
**Depends on**: None
**Reuses**: `LyricLine`, `Naipe`, `ChunkPlanner.exceedsMaxSize`
**Requirement**: REH-01, REH-67

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: id vazio, hash com 63/65 caracteres ou não-hex, tamanho 0 ou > 100 MB, atraso negativo, 33 faixas, naipe próprio sem nome → `room.manifest-invalid`; manifesto válido passa.
- [x] Gate: `flutter test test/domain/rehearsal_room/room_song_manifest_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the room song manifest`
**Status**: ✅ Done

---

### T7: `ManifestPlanner`

**What**: `missingTrackIds` (dedup por hash) e `toSong` (manifesto + caminhos → `Song` recebida).
**Where**: `lib/domain/rehearsal_room/manifest_planner.dart`
**Depends on**: T6
**Reuses**: `Song`, `SongTrack`, `CustomNaipe`
**Requirement**: REH-02, REH-04, REH-10

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: todas presentes → vazio; nenhuma → todas; duas faixas com o mesmo hash pedem uma vez; `toSong` mantém atraso, naipe próprio, Playback, letra e `origin: received`; caminho faltando → `room.track-missing`.
- [x] Gate: `flutter test test/domain/rehearsal_room/manifest_planner_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): plan the tracks a singer still needs`
**Status**: ✅ Done

---

### T8: `ReceivedSongRule`

**What**: Decide `save` / `replace` / `keepLocal` pela origem da cópia local.
**Where**: `lib/domain/rehearsal_room/received_song_rule.dart`
**Depends on**: T7
**Reuses**: `SongOrigin`
**Requirement**: REH-04, REH-05, REH-06

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: nenhuma → save; recebida → replace; criada → keepLocal; toda origem do enum coberta.
- [x] Gate: `flutter test test/domain/rehearsal_room/received_song_rule_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): decide how a received song is kept`
**Status**: ✅ Done

---

### T9: `RoomMixPlan` + `NaipeKey` + `MixLabel`

**What**: Volumes por faixa (naipe, mix, silêncio), ordem dos naipes da música e rótulo do mix.
**Where**: `lib/domain/rehearsal_room/room_mix_plan.dart`
**Depends on**: None
**Reuses**: `AudioMixCalculator`
**Requirement**: REH-29, REH-30, REH-31, REH-32, REH-35, REH-36

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: sem naipe → 1,0 em tudo; naipe escolhido → mix / 1 − mix; Playback é coro; silenciado → 0; mix fora de 0..1 é limitado; opções S/C/T/B na ordem e depois próprios por nome, sem repetir; naipe fora da música não é opção; rótulo em 0,4 / 0,6 exatos é "meio a meio".
- [x] Gate: `flutter test test/domain/rehearsal_room/room_mix_plan_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the room mix plan`
**Status**: ✅ Done

---

### T10: `ReconnectPolicy`

**What**: Ritmo da volta: 3 s entre tentativas, 5 s por tentativa, prazo de 2 min, contador.
**Where**: `lib/domain/rehearsal_room/reconnect_policy.dart`
**Depends on**: None
**Reuses**: NONE
**Requirement**: REH-46, REH-50

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Failure modes first: 120 000 ms exatos não expirou, 120 001 sim; contador começa em 1 e cresce por tentativa.
- [x] Gate: `flutter test test/domain/rehearsal_room/reconnect_policy_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the reconnect policy`
**Status**: ✅ Done

---

### T11: State machine — `away`, `leave`, volta, sequência zerada, protocolo 2

**What**: `ParticipantState.away` (+ `awaySince`, `previousSessionKey`), `disconnect(id, now)`, `leave`, `beginRejoin`, `acceptRejoin`, `tick` de 2 min, vaga contada, `completeHandshake` zera `lastAcceptedSequence`, `roomProtocolVersion = 2`.
**Where**: `lib/domain/session/room_session_state_machine.dart`
**Depends on**: None
**Reuses**: `ParticipantSession.copyWith`, `room_entry_rules.dart`
**Requirement**: REH-47, REH-48, REH-51, REH-52, REH-65

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Failure modes first (red before code): volta depois de 2 min; volta de quem saiu; volta de quem nunca entrou; versão diferente; volta de `connected`; 9º pedido com um `away` → `room-full`; `away` vira `disconnected` no tick > 2 min; sequência 0 aceita depois da volta (regressão do risco de `completeHandshake`).
- [x] Os testes existentes da máquina de estados e da room-entry continuam passando (os que fixam a versão 1 passam a usar a constante).
- [x] Gate: `flutter test`

**Tests**: unit
**Gate**: full
**Commit**: `feat(rehearsal-room): hold a dropped participant's place for two minutes`
**Status**: ✅ Done

---

### T12: Mensagens de sessão da volta

**What**: `RejoinRequestMessage`, `RejoinChallengeMessage`, `RejoinProofMessage` no codec de sessão.
**Where**: `lib/data/session/session_wire_message.dart`
**Depends on**: T11
**Reuses**: helpers de codificação do arquivo
**Requirement**: REH-47

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip das três; nonce com tamanho diferente de 32 rejeitado; bytes truncados não lançam fora do `decode` (mesma política das mensagens existentes).
- [x] Gate: `flutter test test/data/session/session_wire_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the rejoin session messages`
**Status**: ✅ Done

---

### T13: Controller (Mestre) — `away`, desafio-resposta, `removeParticipant`

**What**: Conexão fechada → `disconnect(id, now)`; `RejoinRequest` → desafio → prova em tempo constante → `acceptRejoin` → `HandshakeInit`; prova errada → recusa e fecha; `removeParticipant(id)`.
**Where**: `lib/data/session/room_session_controller.dart`
**Depends on**: T12
**Reuses**: `HandshakeService`, `EnvelopeAuthenticator` (HMAC)
**Requirement**: REH-47, REH-48, REH-51, REH-57

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Integração loopback (cliente cru via `debugSendRaw`): prova certa → conectado sem passar por pendente; prova errada → `session.rejoin-refused` e socket fechado; depois de 2 min (relógio injetado) → recusa; `removeParticipant` → `disconnected` e vaga livre.
- [x] Gate: `flutter test`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room): let the master take a dropped singer back`
**Status**: ✅ Done

---

### T14: Controller (Cantor) — `rejoin()`, saída voluntária

**What**: Guarda sala/endereço/chave; `rejoin({timeout})` conecta, responde ao desafio, refaz o handshake, zera sequências; tenta reencontrar a sala pelo `roomId` se o endereço antigo falhar; `leaveRoom()` não dispara `masterConnectionLost`.
**Where**: `lib/data/session/room_session_controller.dart`
**Depends on**: T13
**Reuses**: `requestJoin` (conexão, reassembler), `discoverRooms`
**Requirement**: REH-46, REH-47, REH-49

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Integração loopback com dois controladores: queda → `rejoin()` → envelopes nos dois sentidos com a chave nova (a antiga é recusada); `rejoin` com timeout sem resposta → `session.rejoin-timeout`; sala encerrada → recusa.
- [x] Gate: `flutter test`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room): let a singer return to the room`
**Status**: ✅ Done

---

### T15: Retirar a família de comandos da Fase 4

**What**: Apagar `PlaybackCommandBroadcaster`, `PlaybackCommandHandler`, `SongSyncCoordinator`, `RoomPlaybackSnapshot`, `LatencyEstimator`, `BackgroundAudioHandler`, as mensagens 0x05–0x0B, seus testes e `integration_test/file_transfer_and_sync_playback_test.dart`; ajustar o comentário de `audio_playback_engine_provider.dart`.
**Where**: `lib/data/playback/` (directory removed)
**Depends on**: T14
**Reuses**: NONE
**Requirement**: REH-64

**Tools**: MCP: NONE · Skill: `flutter-quality-gates`

**Done when**:
- [x] Nada mais importa os arquivos apagados (`grep` vazio); testes de sender/receiver intactos e passando.
- [x] A contagem de testes cai só pelos testes das classes apagadas (número registrado no commit).
- [x] Gate: Build.

**Tests**: none
**Gate**: build
**Commit**: `refactor(rehearsal-room): retire the phase 4 playback commands`
**Status**: ✅ Done

---

### T16: Mensagens de aplicação da sala + `tryDecode`

**What**: Tags 0x0C–0x15 (`SongManifest`, `TrackRequest`, `Ready`, `LoadFailed`, `NaipeChoice`, `RoomPlaybackState`, `ClockProbe`, `ClockProbeReply`, `RoomEnded`, `LeaveRoom`) e `tryDecode` sem exceção.
**Where**: `lib/data/session/room_application_message.dart`
**Depends on**: T15
**Reuses**: helpers de comprimento do arquivo; T1, T6
**Requirement**: REH-01, REH-03, REH-09, REH-34, REH-15

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Round-trip de cada uma; manifesto com letra, naipe próprio e Playback; bytes truncados e tag desconhecida → `null` em `tryDecode`; posições e epochs negativos ou acima de 2^53 são recusados.
- [x] Gate: `flutter test test/data/session/room_application_message_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the rehearsal room messages`
**Status**: ✅ Done

---

### T17: `PlaybackApplier` + `RecordingAudioEngine`

**What**: Aplica `PlaybackAlignment` ao motor, descarta estado com revisão velha, expõe posição e `finished`; fake de motor compartilhado em `test/fixtures/recording_audio_engine.dart`.
**Where**: `lib/data/rehearsal_room/playback_applier.dart`
**Depends on**: T16
**Reuses**: T3, `AudioPlaybackEngine`
**Requirement**: REH-20, REH-22, REH-24, REH-25, REH-28

**Tools**: MCP: NONE · Skill: `flutter-widget-performance`

**Done when**:
- [x] Failure modes first: estado repetido não chama o motor; revisão menor ignorada; tocando→pausado pausa e posiciona; estado no passado toca adiantado; fim emite `finished` uma vez.
- [x] Gate: `flutter test test/data/rehearsal_room/playback_applier_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): apply the room state to the audio engine`
**Status**: ✅ Done

---

### T18: `ReceivedSongStore`

**What**: Grava a música recebida conforme `ReceivedSongRule` e devolve o `Song` a carregar.
**Where**: `lib/data/rehearsal_room/received_song_store.dart`
**Depends on**: T16
**Reuses**: T7, T8, `DriftSongRepository`, `CustomNaipeRepository`
**Requirement**: REH-04, REH-05, REH-06

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] `NativeDatabase.memory()`: nova → aparece em `getAll` como recebida; recebida antiga → substituída (faixas e letra novas); criada → intocada e o `Song` devolvido é a versão do Mestre; falha de gravação → `StorageFailure`.
- [x] Gate: `flutter test test/data/rehearsal_room/received_song_store_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): keep the received song in the library`
**Status**: ✅ Done

---

### T19: `RehearsalHost` — preparo

**What**: `setSong`, manifesto a cada pessoa conectada, `TrackRequest` → `ChunkedFileSender`, `Ready`/`LoadFailed`, `NaipeChoice` validado, revisões antigas ignoradas, mensagens só-Mestre vindas de Cantor ignoradas, `view` com pessoas e prontos, falha do próprio aparelho.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T18
**Reuses**: T2, T6, T9, `sha256OfFile`, `ChunkedFileSender`
**Requirement**: REH-01, REH-07, REH-08, REH-09, REH-11, REH-14, REH-15, REH-16, REH-17, REH-34, REH-35, REH-66, REH-69, REH-70

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback com cliente controlado: manifesto chega ao conectar e ao trocar música; pedido vazio não transfere; pedido de revisão velha ignorado; Ready velho ignorado; naipe fora da música ignorado; `RoomPlaybackState` vindo do Cantor não muda nada; faixa ilegível do Mestre → `localLoadFailed`.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): prepare the room song on every device`
**Status**: ✅ Done

---

### T20: `RehearsalHost` — reprodução, sondas e qualidade

**What**: `start`/`pause`, estado a cada pessoa pronta deslocado pelo offset, estado ao ficar pronta, aplicação local, fim da música, sonda a cada 2 s com `ClockOffsetEstimator` + `ConnectionQualityTracker`, latência e fraca na `view`.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T19
**Reuses**: T3, T4, T5, T17
**Requirement**: REH-18, REH-19, REH-21, REH-22, REH-23, REH-24, REH-25, REH-26, REH-42, REH-43, REH-44

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback + relógio injetado com offset artificial no Cantor: o instante recebido = instante do Mestre + offset (± ida e volta), ≥ 2 s à frente; motor do Mestre agendado no mesmo instante; pessoa pronta com música tocando recebe o estado atual; fim → todos parados em 0; 3 sondas sem resposta → fraca; 3 boas → normal.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_host_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): start and pause the room for everyone`
**Status**: ✅ Done

---

### T21: `RehearsalHost` — encerrar e saídas

**What**: `end()` avisa `RoomEnded` antes de fechar; `LeaveRoom` → `removeParticipant` e evento de saída; pessoa `away` na `view` como sem rede.
**Where**: `lib/data/rehearsal_room/rehearsal_host.dart`
**Depends on**: T20
**Reuses**: T13
**Requirement**: REH-51, REH-52, REH-54, REH-57

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: o Cantor recebe `RoomEnded` antes do socket fechar; `LeaveRoom` libera a vaga e emite o nome; queda mostra "sem rede" e some após 2 min.
- [x] Gate: `flutter test`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room): end the room and handle singers leaving`
**Status**: ✅ Done

---

### T22: `RehearsalMember` — preparo

**What**: Manifesto validado → faltantes → `receiveTrack` antes do `TrackRequest` → `ReceivedSongStore` → `loadSong` → `Ready`; falha → `LoadFailed`; `retryLoad`; revisão nova cancela recepções e apaga parciais; `chooseNaipe`.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T21
**Reuses**: T7, T18, `ChunkedFileReceiver`, `LibraryStoragePaths`
**Requirement**: REH-02, REH-03, REH-04, REH-09, REH-10, REH-34, REH-66, REH-67

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback com `RehearsalHost` real e arquivos temporários: primeira sala baixa tudo; segunda com o mesmo hash não transfere nenhum byte; hash corrompido → falha → "Tentar de novo" pede só o que falta; troca de música no meio apaga os `.partial`.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): receive and load the room song`
**Status**: ✅ Done

---

### T23: `RehearsalMember` — estado, sonda e conexão fraca

**What**: `RoomPlaybackState` → `PlaybackApplier`; resposta imediata à sonda com `t1`; vigia de 5 s → `weak`; volta a `synced` ao receber algo.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T22
**Reuses**: T17
**Requirement**: REH-20, REH-22, REH-24, REH-27, REH-40, REH-41

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: Iniciar/Pausar/Continuar no Mestre → mesmos instante e posição nos dois motores (artifact do teste imprime os dois); 5 s sem mensagem (relógio injetado) → `weak`; nova mensagem → `synced`.
- [x] Gate: `flutter test test/data/rehearsal_room/rehearsal_member_test.dart`

**Tests**: integration
**Gate**: quick
**Commit**: `feat(rehearsal-room): follow the room playback on the singer`
**Status**: ✅ Done

---

### T24: `RehearsalMember` — sem rede, volta, encerrada, sair

**What**: Queda sem `RoomEnded` → `offline` sem tocar no motor; laço `ReconnectPolicy` + `reconnectNow`; volta aplica o estado; prazo/recusa → `rejoinFailed`; `RoomEnded` → para e `ended`; `leave()`.
**Where**: `lib/data/rehearsal_room/rehearsal_member.dart`
**Depends on**: T23
**Reuses**: T10, T14
**Requirement**: REH-45, REH-46, REH-49, REH-50, REH-55, REH-56, REH-68

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Loopback: derrubar o socket tocando → motor continua, `offline`, tentativa 1, 2…; Mestre pausa durante a queda → na volta o Cantor pausa na posição; pausado e sem rede → estado "pausado"; > 2 min → `rejoinFailed`; `RoomEnded` → sem nenhuma tentativa de volta; `leave` → Mestre recebe a saída.
- [x] Gate: `flutter test`

**Tests**: integration
**Gate**: full
**Commit**: `feat(rehearsal-room): keep playing offline and return to the room`
**Status**: ✅ Done

---

### T25: `StatusPill` `weak` e `offline`

**What**: Variantes "Conexão fraca" (warningBg) e "× Sem rede" (dangerBg) já descritas no COMPONENTS.md.
**Where**: `lib/presentation/widgets/status_pill.dart`
**Depends on**: None
**Reuses**: tokens de `CantaeColors`
**Requirement**: REH-40, REH-41, REH-45

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget test: cada variante nos dois temas, texto (informação não só por cor), região viva.
- [x] Gate: `flutter test test/presentation/widgets/status_pill_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the weak and offline status pills`
**Status**: ✅ Done

---

### T26: `ParticipantRow`

**What**: Selo do naipe (ou neutro), nome, "papel · estado" (pronto `accent`, carregando `text2`, falhou, sem rede), latência mono, `warningInline` quando fraca; um item de leitor de tela.
**Where**: `lib/presentation/widgets/participant_row.dart`
**Depends on**: None
**Reuses**: `VoicePartBadge`, `NaipeBadge`, `naipe_labels.dart`
**Requirement**: REH-07, REH-08, REH-09, REH-34, REH-42, REH-43, REH-51

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget test: cada estado, com e sem naipe, latência fraca, dois temas, 360 dp a 130 %, rótulo semântico único.
- [x] Gate: `flutter test test/presentation/widgets/participant_row_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the participant row`
**Status**: ✅ Done

---

### T27: `MixSlider`

**What**: Slider `accent`, "Minha voz" ↔ "Coro", rótulo central do `MixLabel`, alvo ≥ 44 dp, semântica de slider com valor textual.
**Where**: `lib/presentation/widgets/mix_slider.dart`
**Depends on**: None
**Reuses**: T9 (`MixLabel`)
**Requirement**: REH-32

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`

**Done when**:
- [x] Widget test: rótulos em 0,3 / 0,5 / 0,7, `onChanged`, dois temas, área de toque, valor anunciado.
- [x] Gate: `flutter test test/presentation/widgets/mix_slider_test.dart`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the mix slider`
**Status**: ✅ Done

---

### T28: `ActiveRoom` com música e ensaio

**What**: `ActiveRoom` guarda `songId` e o `RehearsalHost`/`RehearsalMember` criados em `host`/`join`; `close()` os descarta; providers de sender/receiver/store/raiz de armazenamento.
**Where**: `lib/presentation/providers/active_room_notifier.dart`
**Depends on**: T24
**Reuses**: `room_providers.dart`, `audioPlaybackEngineProvider`
**Requirement**: REH-01, REH-54, REH-56

**Tools**: MCP: NONE · Skill: `flutter-clean-architecture`

**Done when**:
- [x] Testes do notifier: host cria `RehearsalHost` com a música; join cria `RehearsalMember`; `close` descarta e para o motor; testes da room-entry continuam passando.
- [x] Gate: `flutter test`

**Tests**: unit
**Gate**: full
**Commit**: `feat(rehearsal-room): attach the rehearsal to the active room`
**Status**: ✅ Done

---

### T29: `RoomListening`

**What**: Naipe, mix e silêncio do aparelho aplicados com `RoomMixPlan.volumes`; zera ao trocar de música; toasts como eventos.
**Where**: `lib/presentation/providers/room_listening.dart`
**Depends on**: T28
**Reuses**: T9
**Requirement**: REH-30, REH-31, REH-32, REH-33, REH-36

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Testes com `RecordingAudioEngine`: volumes por escolha; troca de música limpa naipe e volta mix a 0,5; silêncio zera e volta; eventos "Naipe: Tenor", "Áudio silenciado", "Áudio de volta".
- [x] Gate: `flutter test test/presentation/providers/room_listening_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): apply the naipe and mix on this device`
**Status**: ✅ Done

---

### T30: `MasterRoomNotifier`

**What**: Estado da Sala do Mestre: view do host, pedidos (`hostPeopleOf`), resumo do cabeçalho, ação primária (Iniciar/Pausar/Continuar + desativada com frase), Trocar música, aba Pessoas/Letra, banner fraca, toasts de saída, encerrar.
**Where**: `lib/presentation/providers/master_room_notifier.dart`
**Depends on**: T29
**Reuses**: `HostRoomNotifier` (pedidos), T29
**Requirement**: REH-07, REH-11, REH-12, REH-13, REH-16, REH-17, REH-21, REH-23, REH-39, REH-43, REH-53, REH-54, REH-57, REH-70

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Testes por estado e transição, incluindo "N de M prontos · Pedro ainda carregando", "Tocando · 0:52 de 2:58", "Pausado · …", frase de início desativado.
- [x] Gate: `flutter test test/presentation/providers/master_room_notifier_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the master room state`
**Status**: ✅ Done

---

### T31: `SingerRoomNotifier`

**What**: Estado da Tela do Cantor: música/aguardando, carga/falha/tentar de novo, posição, letra, conexão, sem rede (tocando/pausado), tentativa N, Reconectar agora, volta falhou, encerrada, sair.
**Where**: `lib/presentation/providers/singer_room_notifier.dart`
**Depends on**: T29
**Reuses**: T29, `LyricCursor`
**Requirement**: REH-09, REH-10, REH-11, REH-27, REH-37, REH-38, REH-40, REH-41, REH-45, REH-46, REH-50, REH-55, REH-56, REH-68

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Testes por estado e transição com um `RehearsalMember` sobre loopback ou stream falsa.
- [x] Gate: `flutter test test/presentation/providers/singer_room_notifier_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the singer room state`
**Status**: ✅ Done

---

### T32: `RoomNowPlayingBridge`

**What**: Publica `NowPlaying` da sala; Mestre: Tocar/Pausar = para todos; Cantor: = silêncio; seek ignorado; limpa ao sair/encerrar.
**Where**: `lib/presentation/providers/room_now_playing_bridge.dart`
**Depends on**: T30, T31
**Reuses**: `PlaybackRemote`, `NowPlaying`
**Requirement**: REH-59, REH-60, REH-61, REH-62, REH-63

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Testes com `PlaybackRemote` falso: publicação com "Sala de Marina"; `RemotePause` no Mestre → pausa para todos; no Cantor → só silêncio; `RemoteSeek` sem efeito; `clear` ao sair.
- [x] Gate: `flutter test test/presentation/providers/room_now_playing_bridge_test.dart`

**Tests**: unit
**Gate**: quick
**Commit**: `feat(rehearsal-room): show the room on the lock screen`
**Status**: ✅ Done

---

### T33: Bloqueio do Modo solo com sala ativa

**What**: `openSoloPlayer(context, ref, songId)` abre o Modo solo ou mostra o toast "Saia da sala para usar o Modo solo."; Detalhe e Ensaios passam a usá-lo.
**Where**: `lib/presentation/routing/open_solo_player.dart`
**Depends on**: None
**Reuses**: `activeRoomProvider`, `Toast`
**Requirement**: REH-71

**Tools**: MCP: NONE · Skill: `flutter-routing`

**Done when**:
- [x] Widget test: sem sala abre; com sala mostra o toast e não navega; nos dois pontos de entrada ("Ensaiar só", "Ensaiar agora").
- [x] Gate: `flutter test test/presentation/routing`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): keep Modo solo closed while in a room`
**Status**: ✅ Done

---

### T34: `MasterRoomScreen`

**What**: Tela §6.9 com todos os estados do `MasterRoomNotifier`, folha de pedidos, `ConfirmSheet` de Encerrar, `SongChoiceSheet`.
**Where**: `lib/presentation/screens/room_master/master_room_screen.dart`
**Depends on**: T32
**Reuses**: T25, T26, T27, `RoomCodeDisplay`, `JoinRequestRow`, `LyricView`, `SegmentedControl`, `InlineBanner`
**Requirement**: REH-07, REH-11, REH-12, REH-13, REH-16, REH-17, REH-21, REH-23, REH-29, REH-39, REH-43, REH-53, REH-70

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests: cada estado com texto e ação, uma só ação primária, Encerrar confirma, dois temas, 360 dp a 130 %, semântica; posição reconstrói só o cabeçalho.
- [x] Gate: `flutter test test/presentation/screens/room_master`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the Sala do Mestre screen`
**Status**: ✅ Done

---

### T35: `SingerRoomScreen`

**What**: Tela §6.10/§6.10b com todos os estados do `SingerRoomNotifier`, `ConfirmSheet` de Sair.
**Where**: `lib/presentation/screens/room_singer/singer_room_screen.dart`
**Depends on**: T32
**Reuses**: T25, T27, `PlaybackProgress`, `LyricView`, `SegmentedControl`, `EmptyState`
**Requirement**: REH-09, REH-10, REH-11, REH-27, REH-29, REH-30, REH-37, REH-38, REH-40, REH-41, REH-45, REH-46, REH-50, REH-56, REH-68

**Tools**: MCP: NONE · Skill: `flutter-ui-ux`, `flutter-widget-performance`

**Done when**:
- [x] Widget tests: cada estado com texto e ação, sem rede tocando e pausado, Reconectar agora, Sair confirma, dois temas, 360 dp a 130 %, semântica.
- [x] Gate: `flutter test test/presentation/screens/room_singer`

**Tests**: widget
**Gate**: quick
**Commit**: `feat(rehearsal-room): add the Tela do Cantor screen`
**Status**: ✅ Done

---

### T36: Rotas e retirada das salas provisórias

**What**: `room-host` → `MasterRoomScreen`, `room-member` → `SingerRoomScreen`; apagar `room_host_screen.dart`, `room_member_screen.dart`, `MemberRoomNotifier` e a parte de sala do `HostRoomNotifier`, com seus testes; toasts de encerrada/volta falhou na Biblioteca.
**Where**: `lib/presentation/routing/app_router.dart`
**Depends on**: T34, T35
**Reuses**: AD-012
**Requirement**: REH-58

**Tools**: MCP: NONE · Skill: `flutter-routing`

**Done when**:
- [x] Teste do roteador: criar sala abre a Sala do Mestre; entrar abre a Tela do Cantor; `grep` sem referências às telas provisórias; `room_entry_flow_test` ajustado para as telas novas e passando.
- [x] Gate: `flutter test`

**Tests**: widget
**Gate**: full
**Commit**: `feat(rehearsal-room): open the real rooms instead of the temporary ones`
**Status**: ✅ Done

---

### T37: E2E da sala de ensaio

**What**: Fluxo completo com dois controladores reais em loopback, descoberta em memória, DB em memória e motores gravadores.
**Where**: `test/e2e/rehearsal_room_flow_test.dart`
**Depends on**: T36
**Reuses**: `test/fixtures/room_fakes.dart`, T17 fixture
**Requirement**: REH-01, REH-04, REH-08, REH-15, REH-18, REH-22, REH-24, REH-45, REH-47, REH-49, REH-54, REH-55

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Criar sala com música → Cantor entra → recebe e fica pronto (música na Biblioteca dele) → Iniciar (mesmo instante nos dois motores, ≥ 2 s) → Pausar (mesma posição) → Continuar → queda e volta sem pedido → mensagem forjada sem efeito → Encerrar (Cantor na Biblioteca com toast).
- [x] Artifact: log `[rehearsal-e2e] ...` com instantes e posições impressos.
- [x] Gate: `flutter test test/e2e`

**Tests**: e2e
**Gate**: full
**Commit**: `test(rehearsal-room): cover the rehearsal room end to end`
**Status**: ✅ Done

---

### T38: Docs e roteiro de aparelho

**What**: UI_SPEC §6.9/§6.10/§6.10b (aba Pessoas/Letra, frases novas, estados), COMPONENTS.md (`ParticipantRow`, `MixSlider`, `StatusPill`), `docs/device-test-rehearsal-room.md` (diferença de início ≤ 100 ms com dois celulares, queda de Wi‑Fi, tela bloqueada).
**Where**: `docs/device-test-rehearsal-room.md`
**Depends on**: T37
**Reuses**: `docs/device-test-room-entry.md`
**Requirement**: REH-18, REH-45, REH-59

**Tools**: MCP: NONE · Skill: NONE

**Done when**:
- [x] Docs atualizadas; spec com traceability em Verified para o que passou. (Verified fica com o Verificador independente; a traceability segue em Implementing.)
- [x] Gate: Build.

**Tests**: none
**Gate**: build
**Commit**: `docs(rehearsal-room): document the rehearsal room screens and device script`
**Status**: ✅ Done

---

## Phase Execution Map

Each phase: tasks → Build gate → ponytail review → fixes. Phases run in order; one chain per line.

```
T1 → T2 → T3
T4 → T5
T6 → T7 → T8
T9
T10
T11 → T12 → T13 → T14
T14 → T15 → T16 → T17
T16 → T18
T18 → T19 → T20 → T21
T21 → T22 → T23 → T24
T25
T26
T27
T24 → T28 → T29 → T30 → T32
T29 → T31 → T32
T33
T32 → T34 → T36
T32 → T35 → T36
T36 → T37 → T38
```

---

## Task Granularity Check

| Task | Scope | Status |
| --- | --- | --- |
| T1–T10 | 1 domain class each | ✅ Granular |
| T11 | 1 state machine (cohesive transitions) | ✅ Granular |
| T12, T16 | 1 codec file each | ✅ Granular |
| T13, T14 | 1 controller, one side each | ⚠️ Same file, cohesive |
| T15 | Deletion of one retired family | ⚠️ Many files, one concept (deletion only) |
| T17, T18 | 1 class each (+ shared test fixture in T17) | ✅ Granular |
| T19–T21, T22–T24 | 1 class, one concern each | ⚠️ Same file, cohesive |
| T25–T27 | 1 widget each | ✅ Granular |
| T28–T33 | 1 provider / helper each | ✅ Granular |
| T34, T35 | 1 screen each | ✅ Granular |
| T36 | Router + removal of temporary screens | ⚠️ Cohesive swap |
| T37 | 1 E2E test | ✅ Granular |
| T38 | Docs | ✅ Granular |

## Diagram-Definition Cross-Check

| Task | Depends On (task body) | Diagram Shows | Status |
| --- | --- | --- | --- |
| T1 | None | — | ✅ |
| T2 | T1 | T1 → T2 | ✅ |
| T3 | T2 | T2 → T3 | ✅ |
| T4 | None | — | ✅ |
| T5 | T4 | T4 → T5 | ✅ |
| T6 | None | — | ✅ |
| T7 | T6 | T6 → T7 | ✅ |
| T8 | T7 | T7 → T8 | ✅ |
| T9 | None | — | ✅ |
| T10 | None | — | ✅ |
| T11 | None | — | ✅ |
| T12 | T11 | T11 → T12 | ✅ |
| T13 | T12 | T12 → T13 | ✅ |
| T14 | T13 | T13 → T14 | ✅ |
| T15 | T14 (previous phase) | phase order | ✅ |
| T16 | T15 | T15 → T16 | ✅ |
| T17 | T16 | T16 → T17 | ✅ |
| T18 | T16 | T16 → T18 | ✅ |
| T19 | T18 (previous phase) | phase order | ✅ |
| T20 | T19 | T19 → T20 | ✅ |
| T21 | T20 | T20 → T21 | ✅ |
| T22 | T21 (previous phase) | phase order | ✅ |
| T23 | T22 | T22 → T23 | ✅ |
| T24 | T23 | T23 → T24 | ✅ |
| T25 | None | — | ✅ |
| T26 | None | — | ✅ |
| T27 | None | — | ✅ |
| T28 | T24 (previous phase) | phase order | ✅ |
| T29 | T28 | T28 → T29 | ✅ |
| T30 | T29 | T29 → T30 | ✅ |
| T31 | T29 | T29 → T31 | ✅ |
| T32 | T30, T31 | T30 → T32, T31 → T32 | ✅ |
| T33 | None | — | ✅ |
| T34 | T32 (previous phase) | phase order | ✅ |
| T35 | T32 (previous phase) | phase order | ✅ |
| T36 | T34, T35 | T34 → T36, T35 → T36 | ✅ |
| T37 | T36 | T36 → T37 | ✅ |
| T38 | T37 | T37 → T38 | ✅ |

## Test Co-location Validation

| Task | Code Layer Created/Modified | Matrix Requires | Task Says | Status |
| --- | --- | --- | --- | --- |
| T1–T11 | Domain | unit | unit | ✅ OK |
| T12, T16 | Data (wire codecs) | unit | unit | ✅ OK |
| T13, T14 | Data (controller) | integration | integration | ✅ OK |
| T15 | Retired code | none | none | ✅ OK |
| T17–T24 | Data (applier, store, host, member) | integration | integration | ✅ OK |
| T25–T27 | Presentation (widgets) | widget | widget | ✅ OK |
| T28–T32 | Presentation (notifiers, bridge) | unit | unit | ✅ OK |
| T33 | Presentation (routing helper) | widget | widget | ✅ OK |
| T34, T35 | Presentation (screens) | widget | widget | ✅ OK |
| T36 | Presentation (routes) | widget | widget | ✅ OK |
| T37 | Feature flow | e2e | e2e | ✅ OK |
| T38 | Docs / device script | none | none | ✅ OK |

---

## Requirement → Task map

| REH | Tasks |
| --- | --- |
| 01 | T6, T16, T19, T28, T37 |
| 02 | T7, T22 |
| 03 | T16, T22 |
| 04 | T7, T8, T18, T22, T37 |
| 05, 06 | T8, T18 |
| 07, 08 | T19, T26, T30, T34, T37 |
| 09 | T16, T19, T22, T26, T31, T35 |
| 10 | T7, T22, T31, T35 |
| 11 | T19, T30, T31, T34, T35 |
| 12 | T30, T34 |
| 13 | T2, T30, T34 |
| 14 | T2, T19 |
| 15 | T16, T19, T37 |
| 16, 17 | T19, T30, T34 |
| 18 | T2, T4, T20, T37, T38 |
| 19 | T20 |
| 20 | T1, T3, T17, T23 |
| 21, 23 | T20, T30, T34 |
| 22 | T1, T2, T17, T20, T23, T37 |
| 24 | T2, T17, T20, T23, T37 |
| 25 | T2, T3, T17, T20 |
| 26 | T3, T20 |
| 27 | T1, T23, T31, T35 |
| 28 | T3, T17 |
| 29 | T9, T34, T35 |
| 30, 31 | T9, T29, T35 |
| 32 | T9, T27, T29 |
| 33 | T29 |
| 34 | T16, T19, T22, T26 |
| 35 | T9, T19 |
| 36 | T9, T29 |
| 37, 38 | T31, T35 |
| 39 | T30, T34 |
| 40, 41 | T23, T25, T31, T35 |
| 42 | T4, T20, T26 |
| 43 | T5, T20, T26, T30, T34 |
| 44 | T5, T20 |
| 45 | T24, T25, T31, T35, T37, T38 |
| 46 | T10, T14, T24, T31, T35 |
| 47 | T11, T12, T13, T14, T37 |
| 48 | T11, T13 |
| 49 | T3, T14, T24, T37 |
| 50 | T10, T24, T31, T35 |
| 51 | T11, T13, T21, T26 |
| 52 | T11, T21 |
| 53 | T30, T34 |
| 54 | T21, T28, T30, T37 |
| 55 | T24, T31, T37 |
| 56 | T24, T28, T31, T35 |
| 57 | T13, T21, T30 |
| 58 | T36 |
| 59 | T32, T38 |
| 60–63 | T32 |
| 64 | T15 |
| 65 | T11 |
| 66 | T19, T22 |
| 67 | T6, T22 |
| 68 | T24, T31, T35 |
| 69 | T19 |
| 70 | T19, T30, T34 |
| 71 | T33 |
| 72 | T23, T24 |
