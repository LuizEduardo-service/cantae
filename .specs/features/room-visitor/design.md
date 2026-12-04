# room-visitor Design

**Spec**: `.specs/features/room-visitor/spec.md`
**Context**: `.specs/features/room-visitor/context.md`
**Status**: Approved (2026-12-04)

---

## Architecture Overview

O papel na sala (Cantor ou Visitante) e o acesso ao áudio de cada Visitante passam a ser estado do Mestre. O pedido de entrada leva o papel pedido. A sessão guarda o papel aprovado. Depois disso, tudo viaja em mensagens assinadas (abordagem escolhida pelo usuário, 2026-12-04):

- o Mestre manda a mensagem de acesso na conexão e a cada mudança;
- o Visitante manda o pedido e o cancelamento de áudio.

Uma regra pura do domínio decide o que o Mestre aceita de cada pessoa.

```mermaid
sequenceDiagram
    participant V as Visitante (RehearsalMember)
    participant C as RoomSessionController
    participant H as Mestre (RehearsalHost)
    V->>C: JoinRequest(role = visitor)
    C->>H: snapshot: pendente, memberRole = visitor
    H-->>C: approve(id, asVisitor)
    C-->>V: handshake
    H->>V: RoomAccess(visitor, audio = none)
    H->>V: SongManifest
    H->>V: RoomPlaybackState (sem esperar Ready)
    Note over V: todos os hashes já aqui? toca (VIS-47); senão, nada é pedido
    V->>H: AudioRequest
    H-->>H: RoomAccessRules.check → pessoa "pediu áudio"
    H->>V: RoomAccess(visitor, audio = granted)
    V->>H: TrackRequest (agora aceito)
    H->>V: faixas
    V->>H: Ready
```

O Visitante segue o mesmo `RehearsalMember` do Cantor. A diferença está no acesso:

- **Sem áudio:** recebe o manifesto (que já traz a letra) e o estado da sala, mas não pede faixa nem carrega a música.
- **Com áudio:** toca todas as faixas com ganho 1, que é o que `RoomMixPlan.volumes` já faz sem naipe escolhido.

---

## Code Reuse Analysis

### Existing Components to Leverage

| Component | Location | How to Use |
| --- | --- | --- |
| `RoomMixPlan.volumes(chosen: null)` | `lib/domain/rehearsal_room/room_mix_plan.dart:52` | Sem naipe, ganho 1 em todas as faixas, Playback incluído: é o coro completo (D2), sem código novo |
| `ManifestPlanner.missingTrackIds` + verificação de arquivo | `lib/data/rehearsal_room/rehearsal_member.dart:620` | Mesma verificação decide "já tem a música" (VIS-47/50): faltando zero, carrega sem pedir |
| `ReceivedSongStore.store` | `lib/data/rehearsal_room/received_song_store.dart` | Só chamado em `_loadSong`, então nada é salvo sem áudio (VIS-45) e o que chega com áudio fica só leitura (VIS-46) |
| `RoomPlaybackState.positionAt` | `lib/domain/rehearsal_room/room_playback_state.dart:59` | Posição do cabeçalho e da letra do Visitante sem áudio; sem música carregada, `durationMs` vai como `1 << 31` (o fim chega como novo estado do Mestre) |
| Volta em 2 min (AD-017) | `room_session_state_machine.dart` | O registro da pessoa sobrevive a `away`, então o papel volta junto (VIS-53); o `_Person` do host, com o acesso, também fica |
| Passar mestre (AD-018) | `room_handover.dart:72`, `HandoverPerson` | `HandoverPerson` ganha papel e acesso; o novo host semeia os dois (VIS-51) |
| `JoinRequestMessage` com campos no fim (AD-015) | `session_wire_message.dart:89` | O papel pedido entra no fim; sem o campo, decodifica como Cantor |
| `StatusPill.neutral`, `VoicePartBadge.visitor`, `LyricView`, `ConfirmSheet`, `InlineBanner`, `PrimaryButton`/`TonalButton`, `SegmentedControl` | `lib/presentation/widgets/` | Tela do Visitante, `JoinRequestRow` e Entrar em sala sem componente novo |
| `RoomListening` | `lib/presentation/providers/room_listening.dart` | "Silenciar" do Visitante: mesmo toggle e mesmos toasts do Cantor, com naipe `null` |
| `roomExitNoticeProvider` | `lib/presentation/providers/room_exit_notice.dart` | Os toasts de saída do Visitante na Biblioteca (VIS-27) |

### Integration Points

| System | Integration Method |
| --- | --- |
| Sessão (`RoomSessionStateMachine`) | `ParticipantSession.memberRole`; `requestJoin(..., memberRole)`; `approve(id, now, {asVisitor})`; `seedReturning(..., memberRole)` |
| Protocolo da sala | 3 mensagens novas (0x1A–0x1C) e o papel no fim de `JoinRequestMessage`; `roomProtocolVersion` = 4 |
| Rota `room-member` | Abre a Tela do Visitante ou a do Cantor conforme `RehearsalMemberView.visitor` |

---

## Components

### `MemberRole` e `RoomAccessRules` (domínio)

- **Purpose**: Dizer, sem rede nem Flutter, se o Mestre aceita uma mensagem de uma pessoa, dado o papel e o acesso dela.
- **Location**: `lib/domain/session/participant_session.dart` (`enum MemberRole { singer, visitor }`), `lib/domain/rehearsal_room/room_access_rules.dart`
- **Interfaces**:
  - `enum AudioAccess { none, requested, granted }`
  - `enum RoomRequestKind { trackRequest, ready, loadFailed, naipeChoice, handoverAnswer, audioRequest, audioRequestCancel, leave, probeReply }`
  - `RoomAccessRules.check(MemberRole role, AudioAccess audio, RoomRequestKind kind): Result<Unit, RoomFailure>`:
    - um Cantor pode tudo, menos `audioRequest`/`audioRequestCancel`, que são ignorados sem efeito;
    - um Visitante pode `ready`, `loadFailed`, `leave` e `probeReply`;
    - `trackRequest` só com `granted`, senão `room.visitor-not-allowed` (VIS-41);
    - `naipeChoice` e `handoverAnswer` dão `room.visitor-not-allowed` (VIS-42);
    - `audioRequest` dá `room.audio-request-pending` com `requested` (VIS-43) e `room.audio-already-granted` com `granted` (VIS-44).
  - Os comandos de reprodução, loop e metrônomo não aparecem aqui: o host já descarta toda mensagem só de Mestre vinda de qualquer pessoa (REH-15), e um teste de guarda prova isso para o Visitante.
- **Dependencies**: `Result`, `RoomFailure`.
- **Reuses**: o padrão de `room_entry_rules.dart` (regra pura com teste falha-primeiro).

### Sessão: papel pedido e papel aprovado

- **Purpose**: Guardar o papel de cada pessoa no Mestre, decidido na aprovação (VIS-11/12).
- **Location**: `room_session_state_machine.dart`, `participant_session.dart`, `room_session_controller.dart`, `session_wire_message.dart`
- **Interfaces**:
  - `ParticipantSession.memberRole` (padrão `singer`). O enum atual `ParticipantRole { master, visitor }` não muda de nome, porque é usado em muitos lugares e aqui `visitor` quer dizer "não é o Mestre". O papel na sala vive só em `memberRole`.
  - `requestJoin(..., MemberRole memberRole)`: guarda o papel pedido.
  - `approve(id, now, {bool asVisitor = false})`: com `asVisitor` ou um pedido de Visitante, aprova como `visitor`. Um pedido de Visitante nunca vira Cantor (VIS-10).
  - `seedReturning(id, name, key, now, {MemberRole memberRole = MemberRole.singer})`.
  - Controlador: `requestJoin(room, code, {displayName, memberRole})` e `approve(id, {bool asVisitor = false})`.
  - `JoinRequestMessage.memberRole`: 1 byte no fim (0 = Cantor, 1 = Visitante). Sem o byte, vale Cantor. Um valor desconhecido também vale Cantor, porque o Mestre decide de qualquer jeito.
  - `RoomSessionSnapshot` já carrega `ParticipantSession`, então o host e a folha de pedidos leem `memberRole` dali.
- **Reuses**: AD-015 (campos no fim do pedido).

### Mensagens novas (protocolo v4)

- **Location**: `lib/data/session/room_application_message.dart`
- **Interfaces**:
  - `0x1A RoomAccessMessage(MemberRole role, AudioAccessGrant audio)`, do Mestre para a pessoa, com `enum AudioAccessGrant { none, granted, refused }`. Vai na conexão, antes do manifesto, e de novo ao liberar, recusar ou descartar um pedido na troca de Mestre. `refused` é igual a `none`, mais o toast (VIS-33).
  - `0x1B AudioRequestMessage()`, do Visitante para o Mestre.
  - `0x1C AudioRequestCancelledMessage()`, do Visitante para o Mestre.
  - `HandoverPerson` ganha `memberRole` e `audioGranted` (campos no fim de `_writePerson`/`_readPerson`).
  - `roomProtocolVersion` passa a 4 (`room_entry_rules.dart:6`).

### `RehearsalHost` (Mestre)

- **Purpose**: Aplicar o papel e o acesso por pessoa e mostrar isso na aba "Pessoas".
- **Location**: `lib/data/rehearsal_room/rehearsal_host.dart`
- **Interfaces / mudanças**:
  - `_Person.role` (de `session.memberRole`) e `_Person.audio` (`AudioAccess`).
  - Na conexão, manda `RoomAccessMessage` e depois o manifesto. Um Visitante sem áudio recebe o estado da sala direto, sem esperar `Ready`, para a letra e o cabeçalho andarem (VIS-20/22). Um Visitante que já tem a música manda `Ready` como um Cantor.
  - `_onMessage` passa cada mensagem por `RoomAccessRules.check` antes do tratamento atual. Uma recusa vira um log com o código, sem conteúdo (VIS-41–44).
  - `grantAudio(ParticipantId)` e `refuseAudio(ParticipantId)` retornam `Result<Unit, RoomFailure>`, contam como atividade (`_touch`) e mandam `RoomAccessMessage`.
  - `audioRequests`: `Stream<String>` com o nome de quem pediu, para o toast "<nome> pediu áudio." (VIS-31). Segue o padrão de `_departures`.
  - `RehearsalPerson` ganha `role` e `audio`. `RehearsalHostView`:
    - "N de M prontos" conta só Cantores (VIS-14);
    - "Na sala · N de 8" continua contando todos (VIS-15).
  - Na corrida entre cancelar e liberar, a liberação vence: um cancelamento que chega com `granted` é ignorado (Edge Case).
  - Passar mestre: o `RoomHandover` copia `role` e `audio == granted` para `HandoverPerson`. `RehearsalHost.adopt` semeia `_Person` com isso, e um pedido pendente vira `none` (VIS-51/52). Quem passa avisa o Visitante com pedido pendente mandando `RoomAccessMessage(none)` antes da oferta.
  - A elegibilidade de Passar mestre exclui Visitantes (VIS-16).
- **Reuses**: o fluxo de `_sendManifestTo`, `_sendStateOnTime` e `_departures`.

### `RehearsalMember` (Visitante e Cantor)

- **Purpose**: Seguir a sala como Visitante sem pedir faixa até ter áudio.
- **Location**: `lib/data/rehearsal_room/rehearsal_member.dart`
- **Interfaces / mudanças**:
  - Estado `_role` (começa no papel pedido, corrigido por `RoomAccessMessage`) e `_audio` (`VisitorAudio { none, requested, granted, ownSong }`).
  - `RehearsalMemberView` ganha:
    - `visitor`;
    - `audio`;
    - `approvedAsVisitorFromSinger` (sinal de uma vez para o toast de VIS-06);
    - `audioRefused` (sinal de uma vez para o toast de VIS-33).
  - `MemberLoad.noAudio`: há manifesto, mas o Visitante não tem os arquivos nem a liberação.
  - `_startPreparing`: um Visitante sem `granted` verifica os arquivos.
    - Se faltar algum, fica em `noAudio` sem mandar `TrackRequest` (VIS-40/50).
    - Se não faltar nenhum, carrega e fica com `ownSong` (VIS-47).
  - `requestAudio()` e `cancelAudioRequest()` mandam 0x1B e 0x1C e mudam `_audio` na hora (VIS-29/30).
  - `RoomAccessMessage(granted)`: com manifesto em `noAudio`, prepara de novo e pede as faixas (VIS-32). Nas próximas músicas segue como Cantor (VIS-36).
  - `RoomAccessMessage(refused)` vai para `none`, com o sinal de toast.
  - Ao trocar de música, `ownSong` volta para `none` e uma liberação dada continua (VIS-49/36).
- **Reuses**: `_receiveMissing`, `_loadSong`, a volta em 2 min e `adopt`/`resume` (o papel vai junto para o novo Mestre).

### Apresentação

- **`JoinRoomNotifier` + `RoomJoinScreen`**:
  - estado `memberRole`;
  - `SegmentedControl` "Entrar como" com "Cantor" e "Visitante";
  - a frase de VIS-02;
  - o controle fica desativado enquanto espera (VIS-01–04).
  - A rota `room-member` continua a mesma.
- **`JoinRequestRow`**:
  - prop `memberRole` com o texto "quer entrar como …";
  - prop `onApproveAsVisitor` (só para pedidos de Cantor). Em tela estreita, os três botões quebram em duas linhas, todos com 44 dp ou mais (VIS-08/09).
  - Usado por `HostRoomNotifier.approve(id, {asVisitor})` e `MasterRoomNotifier.approve(id, {asVisitor})`.
- **`ParticipantRow`**:
  - variante Visitante: selo "V" e "Visitante · sem áudio / pediu áudio / carregando / pronto / falha ao carregar / sem rede";
  - com "pediu áudio", "Recusar" e "Liberar áudio" abaixo (VIS-13/31).
  - Leitor de tela: "Ana, Visitante, pediu áudio".
- **`MasterRoomNotifier`**:
  - `grantAudio(id)`, `refuseAudio(id)`;
  - toast de `audioRequests`;
  - `PassMasterSheet` sem Visitantes.
- **`VisitorRoomNotifier`** (novo, mesmo formato do `SingerRoomNotifier`):
  - estado com `view`, `listening`, `masterName` e `ended`;
  - ações `requestAudio`, `cancelAudioRequest`, `toggleSilence`, `leave`;
  - toasts de VIS-06/33/35;
  - posição por tick.
- **`VisitorRoomScreen`** (novo, `lib/presentation/screens/room_visitor/`):
  - topo: Sair e `StatusPill` ("Visitante" neutro, fraca ou sem rede);
  - cabeçalho com o nome e "Sala de <Mestre> · tocando/pausado/parado m:ss", ou "Aguardando o Mestre escolher a música";
  - "Repetindo trecho" quando há loop;
  - card de áudio (`InlineBanner` success para "Áudio liberado");
  - `LyricView` sem `ownNaipe`;
  - frase fixa no rodapé.
  - Uma ação primária: "Pedir áudio" quando aparece. Nos outros estados, a ação do card é tonal.
- **Rota `room-member`**: um `RoomMemberScreen` mínimo escolhe `VisitorRoomScreen` ou `SingerRoomScreen` por `view.visitor`. Assim, um pedido de Cantor aprovado como Visitante troca de tela sem nova navegação (VIS-05–07).
- **Docs**:
  - `UI_SPEC.md` §6.8 (seletor) e §6.9 (pedido de áudio e Visitante na lista);
  - §6.11 reescrita com os estados;
  - `COMPONENTS.md` (`JoinRequestRow` e `ParticipantRow`).
- **Strings**: pt-BR, no mesmo lugar das outras telas de sala (literais na tela e no notifier; o projeto ainda não tem arquivo de localização).

---

## Data Models

```dart
enum MemberRole { singer, visitor }                 // domínio, sessão
enum AudioAccess { none, requested, granted }       // domínio, regra do Mestre
enum AudioAccessGrant { none, granted, refused }    // fio, 0x1A
enum VisitorAudio { none, requested, granted, ownSong } // dados, visão do membro

// ParticipantSession += final MemberRole memberRole;
// HandoverPerson     += final MemberRole memberRole; final bool audioGranted;
// RehearsalPerson    += final MemberRole role; final AudioAccess audio;
// RehearsalMemberView += final bool visitor; final VisitorAudio audio;
```

Sem mudança de banco: papel e acesso valem só enquanto a sala existe.

---

## Error Handling Strategy

| Error Scenario | Handling | User Impact |
| --- | --- | --- |
| Visitante sem liberação pede faixa (app adulterado) | `RoomAccessRules` dá `room.visitor-not-allowed`; nada é enviado | Nenhum |
| Visitante manda naipe ou resposta de troca | Descartado com `room.visitor-not-allowed` | Nenhum |
| Pedido de áudio repetido | `room.audio-request-pending` / `room.audio-already-granted`; uma linha só | Nenhum |
| `RoomAccessMessage` de quem não é o Mestre | Já impossível: o membro só fala com o Mestre, com envelope autenticado | — |
| Falha ao carregar depois de liberar | Caminho atual (`MemberLoad.failed`) | "Não deu para carregar a música." + "Tentar de novo" |
| Mestre com protocolo 3 ou membro com 3 | Recusa de protocolo existente | "Versão do app incompatível" |
| Cancelar e liberar ao mesmo tempo | O Mestre ignora o cancelamento com `granted` | "Áudio liberado" |

---

## Risks & Concerns

| Concern | Location (file:line) | Impact | Mitigation |
| --- | --- | --- | --- |
| `ParticipantRole.visitor` hoje quer dizer "qualquer pessoa que não é o Mestre"; o nome engana ao lado do novo papel Visitante | `lib/domain/session/participant_session.dart:5` | Confundir os dois ao ler `rehearsal_host.dart:865` | O papel na sala fica em `memberRole`; um comentário de uma linha no enum explica. Não renomear agora (diff largo sem ganho de comportamento) |
| O host manda o estado só a quem está `ready` | `rehearsal_host.dart:653`, `:700` | O Visitante sem áudio ficaria sem posição | Regra explícita: um Visitante sem áudio recebe estado como se estivesse pronto (teste de VIS-20) |
| `RehearsalHost` (1033 linhas) e `RoomSessionController` (1118) já são grandes | — | Mais lógica de papel espalhada | A decisão de acesso fica fora, na regra pura; o host só chama `check` |
| A Tela do Cantor pressupõe que o membro sempre carrega a música | `singer_room_notifier.dart:287` | `MemberLoad.noAudio` novo pode cair num `switch` sem caso | O analisador acusa `switch` exaustivo; o Cantor nunca recebe `noAudio` (teste de guarda) |
| O projeto não tem arquivo de localização; as telas de sala têm strings literais, contra o AGENTS.md §3 "Texto" | `singer_room_screen.dart:80` | A feature repete a dívida | Seguir o padrão atual e registrar a dívida; criar a localização é feature própria (fora deste escopo) |
| Diferença de ≤ 100 ms para o Visitante liberado | — | Só medível em aparelho | Entra no roteiro `docs/device-test-room-visitor.md` |

---

## Tech Decisions

| Decision | Choice | Rationale |
| --- | --- | --- |
| Onde mora o papel | `ParticipantSession.memberRole`, decidido em `approve` | O Mestre é a autoridade de entrada (AD-015); o papel sobrevive a `away` sem código novo |
| Como o membro sabe o papel e o acesso | `RoomAccessMessage` assinada, na conexão e a cada mudança | Escolha do usuário; uma só mensagem para papel, liberação e recusa |
| Quem decide o que o Visitante pode enviar | `RoomAccessRules` pura no domínio | Testável falha-primeiro; o host só aplica |
| Visitante sem áudio e a posição | Estado enviado sem `Ready`; `positionAt` com duração máxima | Sem mudar o manifesto; o fim da música já chega como estado novo do Mestre |
| Tela | `VisitorRoomScreen` + `VisitorRoomNotifier` próprios; `RoomMemberScreen` escolhe | Escolha do usuário; a Tela do Cantor validada não muda |

**Project-level decision:** AD-020 registra o papel na sala (`memberRole` aprovado pelo Mestre, `RoomAccessMessage`, `RoomAccessRules`, protocolo v4).
