# Sala de ensaio (núcleo) Design

**Spec**: `.specs/features/rehearsal-room/spec.md`
**Context**: `.specs/features/rehearsal-room/context.md`
**Status**: Draft

---

## Architecture Overview

**Approach (escolhida pelo usuário): estado da sala.** O Mestre é a autoridade de um único valor `RoomPlaybackState` (música + revisão, fase, posição-âncora, instante-âncora). Toda mudança — iniciar, pausar, continuar, fim da música, troca de música — produz um novo estado, que o Mestre envia a cada pessoa já convertido para o relógio dela (offset medido por sondagem a cada 2 s). Cada aparelho, inclusive o do Mestre, roda a mesma função pura `PlaybackAlignment.plan` para decidir o que o motor faz agora. Entrada tardia, instante passado e volta da rede caem no mesmo caminho (REH-20/22/24/26/28/49). A mensagem é idempotente: um estado perdido é corrigido pelo próximo.

Alternativa recusada: estender os comandos Tocar/Pausar/Parar da Fase 4 (cada caso ganharia uma mensagem; uma pausa perdida só se corrige com um retrato que acaba sendo o estado completo).

```mermaid
graph TD
  subgraph Mestre
    MS[MasterRoomScreen] --> MN[MasterRoomNotifier]
    MN --> RH[RehearsalHost]
    RH --> AUTH[RoomPlaybackAuthority - domain]
    RH --> CLK[ClockOffsetEstimator + ConnectionQualityTracker - domain]
    RH --> SND[ChunkedFileSender]
    RH --> PA1[PlaybackApplier]
    PA1 --> ENG1[AudioPlaybackEngine]
    RH --> CTRL1[RoomSessionController]
  end
  subgraph Cantor
    SS[SingerRoomScreen] --> SN[SingerRoomNotifier]
    SN --> RM[RehearsalMember]
    RM --> RCV[ChunkedFileReceiver]
    RM --> STORE[ReceivedSongStore]
    RM --> PA2[PlaybackApplier]
    PA2 --> ENG2[AudioPlaybackEngine]
    RM --> RECON[ReconnectPolicy - domain]
    RM --> CTRL2[RoomSessionController]
  end
  CTRL1 <-- "envelopes HMAC (TCP)" --> CTRL2
```

**Fluxo de preparo (PRD §7.1):**

```mermaid
sequenceDiagram
  participant M as RehearsalHost (Mestre)
  participant C as RehearsalMember (Cantor)
  M->>C: SongManifest(song, revision, faixas+hash, letra)
  C->>C: ManifestPlanner.missing(hashes no aparelho)
  C->>M: TrackRequest(revision, ids faltando)   %% vazio = nada a baixar
  loop cada faixa pedida
    M->>C: TransferBegin / ChunkData / TransferComplete (Fase 4)
  end
  C->>C: salva (ReceivedSongStore) + engine.loadSong
  C->>M: Ready(songId, revision)
  M->>C: RoomPlaybackState (no relógio do Cantor)
  loop a cada 2 s
    M->>C: ClockProbe(t0)
    C->>M: ClockProbeReply(t1)
  end
```

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `RoomSessionController` | `lib/data/session/room_session_controller.dart` | Transporte autenticado, `sendEnvelope`/`sendEnvelopeTo`, `applicationMessages`, `snapshots`; ganha volta à sala e `removeParticipant` |
| `RoomSessionStateMachine` | `lib/domain/session/room_session_state_machine.dart` | Ganha o estado `away` (2 min) e as transições de volta |
| `ChunkedFileSender` / `ChunkedFileReceiver` | `lib/data/transfer/` | Inalterados: transferência, ACK, retomada, hash final e dedup por endereço de conteúdo |
| `LibraryStoragePaths` | `lib/data/transfer/library_storage_paths.dart` | Caminho final da faixa recebida por hash (REH-02) |
| `sha256OfFile` | `lib/data/library/track_file_importer.dart` | Hash das faixas do Mestre para o manifesto (já roda em `Isolate.run`) |
| `AudioPlaybackEngine` + `audioPlaybackEngineProvider` | `lib/domain/audio/`, `lib/presentation/providers/` | `loadSong`, `seekAllTo`, `playAt`, `pause`, `setTrackVolume`, `positionMs`, `durationMs` |
| `AudioMixCalculator` | `lib/domain/audio/audio_mix_calculator.dart` | Ganhos minha voz × coro (REH-31) |
| `LyricCursor` + `LyricView` | `lib/domain/audio/lyric_cursor.dart`, `lib/presentation/widgets/lyric_view.dart` | Letra com "Próxima é sua" (REH-37/39) |
| `naipe_labels.dart`, `VoicePartBadge`, `NaipeBadge` | `lib/presentation/widgets/` | Nome, ordem e selo do naipe (REH-29/34) |
| `SegmentedControl`, `PlaybackProgress`, `ConfirmSheet`, `InlineBanner`, `Toast`, `JoinRequestRow`, `RoomCodeDisplay`, `TonalButton`, `PrimaryButton` | `lib/presentation/widgets/` | Telas §6.9/§6.10 |
| `SongChoiceSheet` | `lib/presentation/screens/room_create/song_choice_sheet.dart` | "Escolher música" / "Trocar música" (REH-11/12) |
| `ActiveRoomNotifier` | `lib/presentation/providers/active_room_notifier.dart` | Dono da sala; passa a criar `RehearsalHost`/`RehearsalMember` junto com a sala |
| `PlaybackRemote` / `CantaeAudioHandler` | `lib/domain/audio/playback_remote.dart`, `lib/infrastructure/audio/` | Notificação da sala (REH-59..63) |
| `SongRepository`, `CustomNaipeRepository` | `lib/domain/repositories/` | Salvar a música recebida (REH-04/05/06) |
| `room_fakes.dart` (`RoomBus`, `InMemoryRoomDiscovery`) + `TcpSessionTransport` real | `test/fixtures/` | E2E com dois controladores no mesmo processo |

### Retired (replaced by this feature)

| Code | Replaced by | Note |
| --- | --- | --- |
| `PlaybackCommandBroadcaster`, `PlaybackCommandHandler` | `RehearsalHost` + `PlaybackApplier` + `RoomPlaybackState` | Nunca ligados a uma tela; assumem relógios iguais (ver Risks) |
| `SongSyncCoordinator` | `RehearsalHost` (manifesto + `TrackRequest`) | Empurrava todas as faixas para todos, sem dedup por pessoa |
| `RoomPlaybackSnapshot`, `LatencyEstimator` | `RoomPlaybackState`, `ClockOffsetEstimator` | — |
| Mensagens 0x05–0x0B (`PlayCommand` … `PlaybackSnapshot`) | 0x0C–0x15 | Protocolo sobe para 2 (AD-015) |
| `BackgroundAudioHandler` | `PlaybackRemote` (REH-64) | Dívida do handoff |
| Testes dessas classes e `integration_test/file_transfer_and_sync_playback_test.dart` | Testes desta feature (failure-first + E2E) | Removidos junto com o código que testam, no mesmo commit da troca; a cobertura de transferência (sender/receiver) fica intacta |

### Integration Points

| System | Integration Method |
| --- | --- |
| Sessão (Fase 3) | Novas mensagens de aplicação dentro do envelope autenticado; volta à sala como mensagens de sessão (`SessionWireMessage`) |
| Banco (drift) | Nenhuma mudança de schema: a música recebida usa `SongRepository.save` com `SongOrigin.received` |
| Roteador | Rotas `room-host` (`/room/host`) e `room-member` (`/room/member`) passam a abrir `MasterRoomScreen` e `SingerRoomScreen` (REH-58) |
| Áudio | O mesmo `audioPlaybackEngineProvider` do Modo solo |

---

## Components

### Domain — `lib/domain/rehearsal_room/` (puro, sem Flutter)

#### `RoomPlaybackState`
- **Purpose**: valor autoritativo da reprodução da sala.
- **Interfaces**: `const RoomPlaybackState({String? songId, int songRevision, RoomPhase phase, int anchorPositionMs, int anchorEpochMs, int stateRevision})`; `int positionAt(int nowEpochMs, int durationMs)` (tocando: `anchorPositionMs + (now − anchorEpochMs)`, limitado a `[anchorPositionMs, durationMs]`; pausado/parado: `anchorPositionMs`); `RoomPlaybackState shiftedBy(int offsetMs)` (mesmo estado no relógio de outro aparelho).
- `enum RoomPhase { stopped, playing, paused }`.

#### `RoomPlaybackAuthority`
- **Purpose**: transições do Mestre, com guardas (REH-13/16/17/21–25).
- **Interfaces**: `Result<RoomPlaybackState, RoomFailure> start(int nowMs)` (fase parada/pausada → tocando, âncora = posição atual em `now + 2000`; REH-18/24), `pause(int nowMs, {required int durationMs})` (tocando → pausado em `positionAt(now, durationMs)`, nunca depois do fim; REH-22), `end()` (→ parado em 0; REH-25), `changeSong(String? songId)` (só parado/pausado → nova `songRevision`, parado em 0; senão `room.song-change-while-playing`; REH-13/14). Cada transição incrementa `stateRevision`.
- `static const startLeadMs = 2000` (PRD §7.2).

#### `PlaybackAlignment`
- **Purpose**: o que o motor deste aparelho deve fazer para casar com o estado (REH-20/26/28/49).
- **Interfaces**: `static AlignmentAction plan(RoomPlaybackState state, {required int nowMs, required int durationMs, int lateLeadMs = 300})`.
- `sealed AlignmentAction`: `PlayFrom(int positionMs, int atEpochMs)` — âncora no futuro: `PlayFrom(anchorPos, anchorEpoch)`; âncora no passado: `PlayFrom(positionAt(now + lateLeadMs), now + lateLeadMs)`; `HoldAt(int positionMs)` — pausado/parado; `Finished` — tocando com `positionAt(now) >= durationMs`.

#### `ClockOffsetEstimator`
- **Purpose**: offset de relógio e latência por pessoa, a partir das sondagens (PRD §7.2).
- **Interfaces**: `void addSample({required int t0, required int t1, required int t3})` (descarta `t3 < t0`); `int? get offsetMs` (`t1 − (t0 + t3) / 2` da amostra de menor ida-e-volta entre as últimas 5); `int? get latencyMs` (`(t3 − t0) / 2` da última amostra).

#### `ConnectionQualityTracker`
- **Purpose**: regra de "conexão fraca" do Mestre (REH-43/44).
- **Interfaces**: `void onReply(int latencyMs)`, `void onMiss()`, `bool get weak`. Fraca: latência > 150 ms ou 3 faltas seguidas. Volta: 3 respostas seguidas ≤ 150 ms.

#### `RoomSongManifest`
- **Purpose**: dados da música que viajam no `SongManifest` (REH-01).
- **Interfaces**: `RoomSongManifest({songId, songRevision, name, author, version, List<ManifestTrack> tracks, List<LyricLine> lyrics})`; `ManifestTrack({trackId, Naipe naipe, String? customNaipeName, int startDelayMs, bool isPlayback, String sha256, int sizeBytes, String extension})`; `static Result<RoomSongManifest, RoomFailure> validate(...)` (ids não vazios, `sizeBytes` ≤ 100 MB, `sha256` 64 hex, `startDelayMs ≥ 0`, até 32 faixas; senão `room.manifest-invalid`).
- `ManifestPlanner.missingTrackIds(manifest, Set<String> hashesOnDevice)` (REH-02/10); `ManifestPlanner.toSong(manifest, Map<String, String> pathByTrackId)` → `Song` com `origin: received`.

#### `ReceivedSongRule`
- **Purpose**: o que fazer com a cópia local (REH-04/05/06).
- **Interfaces**: `static ReceivedSongAction decide(SongOrigin? existing)` → `save` (nenhuma), `replace` (recebida), `keepLocal` (criada).

#### `RoomMixPlan`
- **Purpose**: volume de cada faixa no aparelho (REH-30/31/36) e a ordem dos naipes (REH-29).
- **Interfaces**: `static Map<String, double> volumes(List<SongTrack> tracks, {NaipeKey? chosen, required double mix, required bool silenced})` (sem naipe: 1,0 em tudo; com naipe: `ownGain(mix)` nas faixas do naipe, `choirGain(mix)` no resto e no Playback; silenciado: 0 em tudo); `static List<NaipeKey> options(Song song)` (padrão na ordem S/C/T/B, depois os próprios por nome); `static MixLabel label(double mix)` (> 0,6 `moreYou`, < 0,4 `moreChoir`, senão `even`; REH-32).
- `NaipeKey` = `Naipe` + nome do naipe próprio (identifica um naipe próprio pelo nome, como `custom_naipes.name_key`).

#### `ReconnectPolicy`
- **Purpose**: ritmo das tentativas de volta (REH-46/50).
- **Interfaces**: `ReconnectPolicy({required int lostAtMs})`; `bool expired(int nowMs)` (> 120 000 ms); `Duration get retryDelay` (3 s); `Duration get attemptTimeout` (5 s); `int attempt` (contador mostrado na tela).

#### Sessão — mudanças em `lib/domain/session/`
- `ParticipantState.away`; `ParticipantSession` ganha `awaySince` e `previousSessionKey`.
- `RoomSessionStateMachine`:
  - `disconnect(id, now)`: `connected` → `away` (guarda a chave em `previousSessionKey`, `awaySince = now`); outros → `disconnected` como hoje.
  - `leave(id)`: qualquer estado → `disconnected` e apaga as chaves (saída voluntária; REH-48/57).
  - `beginRejoin(id, protocolVersion, now)`: `away` há ≤ 2 min, ou ainda `connected` aqui (socket meio-aberto depois de uma queda de Wi‑Fi sem aviso), e mesma versão; senão `session.rejoin-refused`. Devolve a chave que a prova deve usar: a anterior (`away`) ou a atual (`connected`). Ao aceitar, o controlador tira o socket velho dos mapas antes de fechá-lo, para o fechamento não marcar o aparelho como `away`.
  - `acceptRejoin(id, now)`: `away` → `approved` (segue o handshake normal; `completeHandshake` zera `lastAcceptedSequence` para −1).
  - `tick`: `away` há > 2 min → `disconnected` (REH-52).
  - `_admittedCount` conta `away` (REH-51/65).
  - `static const awayTtl = Duration(minutes: 2)`.
- `roomProtocolVersion = 2`.

### Data — `lib/data/`

#### Mensagens de aplicação (`room_application_message.dart`)
Tags 0x01–0x04 (transferência) ficam. 0x05–0x0B saem. Novas:

| Tag | Mensagem | Direção | Campos |
| --- | --- | --- | --- |
| 0x0C | `SongManifestMessage` | M→C | `RoomSongManifest` |
| 0x0D | `TrackRequestMessage` | C→M | songId, songRevision, trackIds |
| 0x0E | `ReadyMessage` | C→M | songId, songRevision |
| 0x0F | `LoadFailedMessage` | C→M | songId, songRevision, reasonCode |
| 0x10 | `NaipeChoiceMessage` | C→M | songId, naipe, customNaipeName? |
| 0x11 | `RoomPlaybackStateMessage` | M→C | `RoomPlaybackState` (já no relógio do Cantor) |
| 0x12 | `ClockProbeMessage` | M→C | probeId, t0 |
| 0x13 | `ClockProbeReplyMessage` | C→M | probeId, t1 |
| 0x14 | `RoomEndedMessage` | M→C | — |
| 0x15 | `LeaveRoomMessage` | C→M | — |

`decode` passa a devolver `Result<RoomApplicationMessage, ValidationFailure>`-like via `tryDecode` (bytes truncados ou tag desconhecida → descartados sem exceção chegar ao handler).

#### Mensagens de sessão (`session_wire_message.dart`)
`RejoinRequestMessage(deviceId, protocolVersion)` C→M; `RejoinChallengeMessage(nonce 32 B)` M→C; `RejoinProofMessage(hmac)` C→M com `HMAC-SHA-256(previousSessionKey, nonce ‖ deviceId)`. Depois da prova o Mestre segue com `HandshakeInit` e uma chave nova (REH-47).

#### `RoomSessionController` (mudanças)
- Mestre: ao fechar a conexão, `disconnect(id, now)` (→ `away`); trata `RejoinRequest` → `beginRejoin` → envia desafio → confere prova (comparação em tempo constante) → `acceptRejoin` → `HandshakeInit`; prova errada → `JoinRejected('session.rejoin-refused')` e fecha (REH-48). `removeParticipant(id)` (saída voluntária) → `leave(id)` e fecha.
- Cantor: guarda `host`/`port`/`roomId` da sala e a última chave; `Future<Result<Unit, Failure>> rejoin({Duration timeout})` conecta, faz desafio-resposta e handshake; zera os contadores de sequência. `rediscover` pelo `roomId` se a conexão ao endereço antigo falhar. `masterConnectionLost` continua; `leaveRoom()` marca a saída como voluntária.
- `endRoom()` não muda: o aviso `RoomEnded` vem antes, do `RehearsalHost`.

#### `RehearsalHost` — `lib/data/rehearsal_room/rehearsal_host.dart`
- **Purpose**: orquestra o lado do Mestre.
- **Interfaces**:
  - `RehearsalHost({controller, engine, sender, songs, now, hashFile, probeInterval = 2 s})`
  - `Future<Result<Unit, RoomFailure>> setSong(Song? song)` — guarda `RoomPlaybackAuthority.changeSong`, monta o manifesto (hash em isolate), carrega no motor local, envia o manifesto a todos conectados; cancela transferências da revisão anterior (REH-14/66).
  - `Result<Unit, RoomFailure> start()`, `pause()` — atualizam a autoridade, aplicam localmente (`PlaybackApplier`) e enviam o estado a cada pessoa **pronta**, deslocado pelo offset dela (REH-18/19/22/24).
  - `Future<void> end()` — envia `RoomEnded` a todos, para o motor, `controller.endRoom()` (REH-54).
  - `Stream<RehearsalHostView> get view` — pessoas (nome, estado: carregando/pronto/falhou/sem rede, naipe, latência, fraca), prontos/total, fase, posição, duração, se o próprio aparelho está pronto (REH-07/08/16/42/43/51).
- **Rules**:
  - Ao uma pessoa ficar conectada (snapshot) → envia o manifesto atual (REH-01).
  - `TrackRequest` da revisão atual → `ChunkedFileSender.sendTrack` em sequência para aquela pessoa; revisão antiga → ignora (REH-67).
  - `Ready` da revisão atual → marca pronta e envia o estado atual (cobre entrada tardia e volta; REH-26/49); revisão antiga → ignora (REH-69).
  - `NaipeChoice` → aceita só se o naipe está em `RoomMixPlan.options` da música (REH-35).
  - Qualquer mensagem só-Mestre (manifesto, estado, sonda, encerrado) vinda de um Cantor → ignorada (REH-15).
  - Sonda a cada 2 s cada pessoa conectada; sem resposta em 1 s conta falta (REH-42).
  - Fim da música no aparelho do Mestre (`Finished`) → `authority.end()` e envia (REH-25).
  - Música própria ilegível no `loadSong` → `localLoadFailed` na view (REH-70).

#### `RehearsalMember` — `lib/data/rehearsal_room/rehearsal_member.dart`
- **Purpose**: orquestra o lado do Cantor.
- **Interfaces**:
  - `RehearsalMember({controller, engine, receiver, store, storageRoot, now, policyClock})`
  - `Future<void> retryLoad()` (REH-10), `Future<void> chooseNaipe(NaipeKey key)` (envia `NaipeChoice`), `Future<void> leave()` (envia `LeaveRoom`, `controller.leaveRoom()`; REH-56), `Future<void> reconnectNow()` (REH-46).
  - `Stream<RehearsalMemberView> get view` — música (ou nenhuma), carga (carregando/pronto/falhou), fase, posição, duração, conexão (`synced`/`weak`/`offline`), tentativa N, `ended`, `rejoinFailed`.
- **Rules**:
  - `SongManifest` → valida; revisão menor que a atual → descarta (REH-67); planeja faltantes (hashes do disco via `LibraryStoragePaths`); abre `receiveTrack` para cada uma **antes** de enviar `TrackRequest`; tudo ok → `ReceivedSongStore.store` → `engine.loadSong` → `Ready` (REH-02/03/04); falha → `LoadFailed` (REH-09).
  - `RoomPlaybackState` → `PlaybackApplier.apply` (REH-20/22/24/28/49).
  - `ClockProbe` → responde com `t1 = now()` na hora.
  - Watchdog: nada do Mestre por 5 s com conexão aberta → `weak` (REH-41).
  - `masterConnectionLost` sem `RoomEnded` → `offline`; o motor **não** é tocado (REH-45); laço `ReconnectPolicy` (REH-46/50).
  - `RoomEnded` → para o motor, `controller.leaveRoom()`, `ended` (REH-55).

#### `PlaybackApplier` — `lib/data/rehearsal_room/playback_applier.dart`
- **Purpose**: executa um `AlignmentAction` no motor, sem estado de sala.
- **Interfaces**: `Future<void> apply(RoomPlaybackState state)`; `Stream<int> get position`; `Stream<Unit> get finished`.
- `PlayFrom` → `pause` (se tocando) + `seekAllTo(pos)` + `playAt(at)`; `HoldAt` → `pause` + `seekAllTo(pos)`; descarta estado com `stateRevision` ≤ o último aplicado.

#### `ReceivedSongStore` — `lib/data/rehearsal_room/received_song_store.dart`
- **Purpose**: grava a música recebida conforme `ReceivedSongRule` (REH-04/05/06) e devolve o `Song` a carregar.
- **Interfaces**: `Future<Result<Song, Failure>> store(RoomSongManifest m, Map<String, String> pathByTrackId)`.

### Presentation

#### Providers — `lib/presentation/providers/`
- `ActiveRoom` ganha `songId` e o objeto de ensaio (`RehearsalHost` no Mestre, `RehearsalMember` no Cantor), criados por `ActiveRoomNotifier.host/join` logo depois de a sala existir; `close()` os descarta.
- `MasterRoomNotifier` (`master_room_notifier.dart`, `StateNotifier<MasterRoomState>`): view do host + pedidos de entrada (reaproveita `hostPeopleOf`), naipe/mix/silêncio próprios, aba Pessoas/Letra, ações `start/pause/chooseSong/end/approve/reject`, toasts (REH-57).
- `SingerRoomNotifier` (`singer_room_notifier.dart`): view do member + naipe/mix/silêncio, ações `chooseNaipe/setMix/toggleSilence/retryLoad/reconnectNow/leave`.
- `RoomListening` (`room_listening.dart`): naipe, mix e silêncio aplicados com `RoomMixPlan.volumes` no motor; usado pelos dois notifiers (REH-30–36).
- `RoomNowPlayingBridge` (`room_now_playing_bridge.dart`): publica `NowPlaying` e traduz `RemoteCommand` (Mestre: para todos; Cantor: silêncio; seek ignorado; REH-59–63).
- `HostRoomNotifier`/`MemberRoomNotifier`: `HostRoomNotifier` fica só com a tela Criar sala; `MemberRoomNotifier` sai.

#### Screens
- `lib/presentation/screens/room_master/master_room_screen.dart` (§6.9) — topo: `RoomCodeDisplay` compacto "Sala 4827" + botão "N pedidos para entrar" (folha com `JoinRequestRow`); cabeçalho: música + resumo; corpo: `SegmentedControl` Pessoas/Letra; banner de conexão fraca; painel: naipe + `MixSlider` + Silenciar; rodapé: `TonalButton` destrutivo "Encerrar" + `PrimaryButton` "Iniciar/Pausar/Continuar para todos".
- `lib/presentation/screens/room_singer/singer_room_screen.dart` (§6.10/§6.10b) — topo: Sair + `StatusPill`; cabeçalho: música + `PlaybackProgress` (só leitura) + "Mestre: <nome>"; naipe; `LyricView`; painel: `MixSlider` + Silenciar; estado sem rede com card e `PrimaryButton` "Reconectar agora".
- Saem: `room_host/room_host_screen.dart`, `room_member/room_member_screen.dart`.

#### Widgets novos (`lib/presentation/widgets/`, um arquivo cada, com teste)
- `ParticipantRow` — COMPONENTS.md: selo do naipe (ou neutro sem naipe), nome, "papel · estado" (pronto em `accent`, carregando em `text2`), latência em Geist Mono à direita (`warningInline` 600 quando fraca); semântica de um item.
- `MixSlider` — COMPONENTS.md: slider `accent`, "Minha voz" ↔ "Coro", valor textual central; alvo ≥ 44 dp.
- `StatusPill` ganha `weak` e `offline` (já descritos em COMPONENTS.md).

---

## Data Models

```dart
enum RoomPhase { stopped, playing, paused }

final class RoomPlaybackState {
  final String? songId;
  final int songRevision;     // muda a cada troca de música
  final RoomPhase phase;
  final int anchorPositionMs; // posição da linha do tempo em anchorEpochMs
  final int anchorEpochMs;    // no relógio de quem recebe
  final int stateRevision;    // cresce a cada transição; o mais novo vence
}

final class ManifestTrack {
  final String trackId;
  final Naipe naipe;
  final String? customNaipeName;
  final int startDelayMs;
  final bool isPlayback;
  final String sha256;        // 64 hex
  final int sizeBytes;        // ≤ 100 MB
  final String extension;     // mp3 | m4a | wav | aac
}

final class RoomSongManifest {
  final String songId; final int songRevision;
  final String name, author, version;
  final List<ManifestTrack> tracks;   // ≤ 32
  final List<LyricLine> lyrics;
}
```

Sem mudança de schema: a música recebida é um `Song` com `origin: received` e faixas apontando para `library/tracks/<sha256>.<ext>`.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| Hash final errado depois das retentativas, disco cheio, conexão no meio da transferência | `ChunkedFileReceiver` falha → `LoadFailed(reason)` ao Mestre; parciais apagados | Cantor: "Não deu para carregar a música." + "Tentar de novo"; Mestre: "Cantor · falha ao carregar" (REH-09) |
| Manifesto inválido (tamanho, hash malformado, campos vazios) | `RoomSongManifest.validate` falha → `LoadFailed('room.manifest-invalid')` | Mesmo estado de falha |
| Mensagem de aplicação malformada | `tryDecode` descarta | Nada muda |
| Mensagem só-Mestre vinda de Cantor | Ignorada no `RehearsalHost` | Nada muda (REH-15) |
| Sonda sem resposta | `ConnectionQualityTracker.onMiss` | Banner de conexão fraca no Mestre após 3 (REH-43) |
| Conexão do Cantor cai | `away` no Mestre; laço de volta no Cantor; motor intocado | "× Sem rede", áudio continua (REH-45) |
| Volta recusada ou passou de 2 min | `rejoinFailed` | "Não deu para voltar à sala." + Sair / Pedir para entrar de novo (REH-50) |
| Faixa do próprio Mestre não abre | `engine.loadSong` lança → capturado no `RehearsalHost` (infra → `RoomFailure`) | Mensagem + "Trocar música", início desativado (REH-70) |
| Troca de música durante transferência | Revisão nova; `TrackRequest`/`Ready` antigos ignorados; recepções antigas canceladas e parciais apagados | Volta a "carregando" (REH-66/67/69) |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| Agendamento assume relógios iguais e não tem margem de 2 s | `lib/data/playback/playback_command_broadcaster.dart:152` | Diferença de relógio entre celulares vira atraso audível | `ClockOffsetEstimator` + estado no relógio de cada Cantor + `startLeadMs = 2000`; código antigo retirado |
| Resposta da sonda não traz a hora do Cantor | `lib/data/session/room_application_message.dart:370` | Offset impossível de medir | `ClockProbeReplyMessage` leva `t1` |
| Entrada tardia fica esperando (contraria D2) | `lib/data/playback/playback_command_handler.dart:95` | Cantor parado até o próximo início | `PlaybackAlignment.plan` toca no ponto atual |
| `disconnect` apaga a chave; saída voluntária = queda | `lib/domain/session/room_session_state_machine.dart:186` | Volta sem aprovação impossível | Estado `away` com `previousSessionKey`; `leave` separado |
| `completeHandshake` não zera `lastAcceptedSequence` | `lib/domain/session/room_session_state_machine.dart:141` | Depois da volta, sequências do novo canal (que recomeçam em 0) seriam recusadas como repetidas | `completeHandshake` zera para −1; teste failure-first |
| `RoomApplicationMessage.decode` lança em bytes ruins | `lib/data/session/room_application_message.dart:14` | Um envelope válido com payload truncado derruba o listener | `tryDecode` sem exceção; teste failure-first |
| Motor único para Modo solo e sala | `lib/presentation/providers/audio_playback_engine_provider.dart:9` | Abrir o Modo solo com sala ativa trocaria a música no motor | A sala é dona do motor enquanto existe: Biblioteca → Modo solo com sala ativa mostra toast "Saia da sala para usar o Modo solo." (sem nova funcionalidade: só bloqueio); `RoomNowPlayingBridge` e o Modo solo nunca escutam `PlaybackRemote` ao mesmo tempo |
| Ida e volta pela rede em teste deixa os testes lentos (~5 s por teste no `room_session_controller_test`) | handoff STATE.md | Suíte lenta | E2E da sala usa relógio injetado e intervalos curtos (`probeInterval`, timeouts) passados pelo construtor |
| `ChunkedFileReceiver` escuta todas as mensagens de aplicação | `lib/data/transfer/chunked_file_receiver.dart:129` | Recepções de uma revisão antiga continuam ouvindo | `RehearsalMember` cancela a assinatura de cada recepção ao trocar de revisão |
| Fakes de motor duplicados em 7 testes | `test/presentation/**` | Mais um fake divergente | Novo `test/fixtures/recording_audio_engine.dart` usado pelos testes desta feature |

---

## Tech Decisions (only non-obvious ones)

| Decision | Choice | Rationale |
| --- | --- | --- |
| Sincronização | Estado da sala, no relógio de cada Cantor | Escolha do usuário; um caminho para todos os casos (AD-016) |
| Onde converter o relógio | No Mestre, por pessoa | O Cantor não precisa conhecer o offset; o estado chega pronto |
| Estimativa de offset | Amostra de menor ida-e-volta entre as últimas 5 | Ida-e-volta curta = menos assimetria; simples (fora de escopo: algoritmo avançado) |
| Atraso para entrar no meio | 300 ms à frente (`lateLeadMs`) | Tempo para `seekAllTo` + `playAt` sem começar atrasado |
| Volta à sala | Desafio-resposta com a chave anterior + novo handshake, janela de 2 min | Decisão D3; nunca reaproveita chave entre conexões (AD-017) |
| Encerrar × sair | Mensagens de aplicação autenticadas (`RoomEnded`, `LeaveRoom`) antes de fechar | Só uma queda sem aviso dispara a volta; o aviso não pode ser forjado fora do canal |
| Pedido de faixas | O Cantor pede (`TrackRequest`) em vez de o Mestre empurrar | O Cantor sabe o que já tem; dedup antes de qualquer byte |
| Mestre também toca | Mesmo `PlaybackApplier`, offset 0 | PRD §7.1: o Mestre dispara direto, sem a rede |
