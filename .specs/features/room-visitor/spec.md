# Visitante na sala Specification

## Problem Statement

Hoje todo mundo que entra numa sala vira Cantor: baixa as faixas, escolhe naipe e ouve o áudio. Não há como alguém só acompanhar o ensaio (um ouvinte, quem está testando o app) sem receber áudio, e o Mestre não tem como decidir quem ouve. O protocolo só conhece "Mestre" e "quem entrou" (`ParticipantRole { master, visitor }`, onde `visitor` hoje é qualquer pessoa que entrou). Sem o papel Visitante, RF33–RF36 e o critério de aceite "Visitante não controla a sala nem baixa áudio automaticamente" ficam abertos.

## Goals

- [ ] Uma pessoa entra como Visitante (escolhendo isso ou aprovada assim pelo Mestre) e acompanha a música, o estado da sala e a letra, sem receber nenhum byte de áudio.
- [ ] O Visitante pede áudio e o Mestre libera ou recusa com um toque; liberado, ele ouve o coro completo em sincronia com a sala.
- [ ] Nenhuma mensagem de um Visitante muda o estado da sala ou faz o Mestre enviar áudio sem liberação.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Tirar o áudio de um Visitante depois de liberar | Escolha do usuário (D3): liberar vale até ele sair |
| Trocar o papel de alguém já na sala (Visitante ↔ Cantor) | Não está nos RFs; o papel é decidido na entrada |
| Naipe, mix ou metrônomo próprio para o Visitante | UI_SPEC §6.11 não tem esses controles; ele ouve o coro completo (D2) |
| Passar o mestre para um Visitante | Quem recebe o mestre precisa ter os arquivos e o papel de quem canta |
| Registrar a sala no histórico (RF38) | O histórico só grava o Modo solo; registro de sala é feature própria |
| Tela do Visitante para tablet (T6.12) | Responsividade é feature própria |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Como se vira Visitante | Quem entra escolhe "Cantor" ou "Visitante"; o Mestre aprova como pedido ou aprova um pedido de Cantor como Visitante. Um pedido de Visitante só pode ser aprovado como Visitante | Escolha do usuário (D1, 2026-12-04); RF33 | y |
| O que o Visitante ouve com áudio | Todas as faixas da música (vozes e Playback) no mesmo volume, sem naipe nem mix, e o clique da sala quando o metrônomo está ligado; "Silenciar" cala tudo neste aparelho | Escolha do usuário (D2, 2026-12-04) | y |
| Quanto dura a liberação | Até o Visitante sair da sala, valendo para as próximas músicas; o Mestre não tira | Escolha do usuário (D2/D3, 2026-12-04) | y |
| Visitante que já tem a música | Quando todos os arquivos da música estão no aparelho (mesmo SHA-256 de cada faixa), o áudio vem liberado sem pedido e nada é transferido | Escolha do usuário (D4, 2026-12-04); RF36 | y |
| Limite de 8 | O Visitante conta no limite da sala | RF26 fala em participantes; a sala cheia é a mesma para todos | y |
| Contagem "N de M prontos" | Só Mestre e Cantores entram; o Visitante não atrasa nem bloqueia "Iniciar para todos" | O início já não espera ninguém além do Mestre; o resumo fala de quem canta | y |
| Onde o Mestre vê o pedido de áudio | Na linha do Visitante na aba "Pessoas" ("Liberar áudio" e "Recusar") e um toast "<nome> pediu áudio." | O pedido pertence à pessoa já na sala; o toast avisa quando a aba "Letra" está aberta | y |
| Pedido sem resposta | Fica "Pedido enviado" até o Mestre responder ou o Visitante cancelar; sem prazo | Não há custo em esperar; o Visitante pode cancelar | y |
| Pedido recusado | Volta para "Você está sem áudio" com o toast "A Marina não liberou o áudio."; pode pedir de novo | Recusa não é definitiva | y |
| Selo do status | `StatusPill` "Visitante"; com conexão fraca ou sem rede, "Conexão fraca" / "× Sem rede", como no Cantor | Mesmo componente e regra da Tela do Cantor | y |
| Frase fixa | "Visitantes acompanham a letra. Só o Mestre controla a sala." | UI_GUIDELINES: o Visitante vê por que não há controles | y |
| Passar mestre | Visitantes voltam ao novo Mestre sozinhos, mantendo o papel e a liberação; um pedido de áudio pendente é descartado e o card volta para "Você está sem áudio" | Mesmo caminho de volta dos Cantores (AD-018); a liberação já dada não pode se perder | y |
| Músicas baixadas com áudio liberado | Ficam na Biblioteca só leitura, como as de um Cantor; sem áudio nada é salvo | Mesma regra das músicas recebidas (rehearsal-room) | y |
| Pedido e resposta de áudio | Só "Liberar áudio" e "Recusar" do Mestre contam como atividade da sala; o pedido do Visitante não | Só o Mestre mantém a sala aberta (rehearsal-room-controls) | y |
| Versão do protocolo | Papel no pedido de entrada e as mensagens de áudio sobem `roomProtocolVersion` para 4; versão 3 recebe a recusa de protocolo existente | AD-015 | y |
| Códigos de falha | `room.visitor-not-allowed` (naipe, resposta de troca de Mestre ou pedido de faixa de um Visitante sem liberação; mensagem de controle ou de estado da sala é descartada sem código, REH-15), `room.audio-request-pending` (pedido repetido), `room.audio-already-granted` (pedido com áudio já liberado) | A UI os traduz; o domínio não conhece texto | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Entrar como Visitante ⭐ MVP

**User Story**: Como pessoa que quer só acompanhar o ensaio, quero pedir para entrar como Visitante, para ver a letra sem baixar áudio.

**Why P1**: É a porta de entrada do papel (RF33).

**Acceptance Criteria**:

1. The Entrar em sala screen SHALL show a `SegmentedControl` "Entrar como" with "Cantor" and "Visitante", "Cantor" selected when the screen opens, in place of the footer "Você entra como Cantor."
2. WHILE "Visitante" is selected the Entrar em sala screen SHALL show the sentence "Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar."
3. WHEN the person taps "Entrar" THEN the join request SHALL carry the selected role (Cantor or Visitante).
4. WHILE a request is waiting for approval the "Entrar como" control SHALL be disabled.
5. WHEN a request is approved as Visitante THEN the joining device SHALL open the Tela do Visitante.
6. WHEN a Cantor request is approved as Visitante THEN the Tela do Visitante SHALL show the toast "<Mestre> aprovou você como Visitante."
7. WHEN a request is approved as Cantor THEN the joining device SHALL open the Tela do Cantor, as today.

**Independent Test**: Com dois aparelhos (ou o E2E de dois controladores), escolher "Visitante", pedir, aprovar e ver a Tela do Visitante.

---

### P1: Mestre aprova e vê Visitantes ⭐ MVP

**User Story**: Como Mestre, quero ver quem pede para entrar como Visitante e poder aprovar um Cantor como Visitante, para decidir quem recebe áudio na minha sala.

**Why P1**: RF33 e a distinção de papéis que o Mestre precisa ver (T6.6).

**Acceptance Criteria**:

8. The `JoinRequestRow` SHALL show under the name "quer entrar como Cantor" or "quer entrar como Visitante".
9. WHERE the request is for Cantor the `JoinRequestRow` SHALL offer "Recusar", "Aprovar" and "Aprovar como visitante", each at least 44 dp.
10. WHERE the request is for Visitante the `JoinRequestRow` SHALL offer only "Recusar" and "Aprovar", and "Aprovar" SHALL admit the person as Visitante.
11. WHEN the Mestre taps "Aprovar como visitante" THEN the master SHALL admit the person with the Visitante role.
12. The role of an admitted person SHALL be the one the Mestre approved, never a role the person's device claims afterwards.
13. The "Pessoas" tab SHALL show each Visitante as a `ParticipantRow` with the `VoicePartBadge` visitor ("V") and "Visitante · <estado>", where estado is "sem áudio", "pediu áudio", "carregando", "pronto", "falha ao carregar" or "sem rede".
14. The summary "N de M prontos" SHALL count only the Mestre and Cantores.
15. The "Na sala · N de 8" count and the 8-person limit SHALL include Visitantes.
16. The `PassMasterSheet` SHALL not list Visitantes.

**Independent Test**: Widget e notifier da Sala do Mestre com um pedido de cada papel; aprovar um Cantor como Visitante e ver "Visitante · sem áudio" na aba "Pessoas".

---

### P1: Tela do Visitante ⭐ MVP

**User Story**: Como Visitante, quero ver a música, o estado da sala e a letra, e entender por que não tenho controles.

**Why P1**: RF35; UI_SPEC §6.11.

**Acceptance Criteria**:

17. The Tela do Visitante SHALL show at the top "Sair" and a `StatusPill` "Visitante".
18. WHILE the connection is weak or lost the `StatusPill` SHALL show "Conexão fraca" or "× Sem rede" in place of "Visitante".
19. WHILE the room has no song the header SHALL show "Sala de <Mestre>" and "Aguardando o Mestre escolher a música".
20. WHILE the room has a song the header SHALL show the song name and "Sala de <Mestre> · tocando 0:52", "Sala de <Mestre> · pausado 0:52" or "Sala de <Mestre> · parado", the time in Geist Mono and following the room position.
21. WHILE the room loop is on the header SHALL show "Repetindo trecho 0:41–1:12", times in Geist Mono.
22. The Tela do Visitante SHALL show the song lyrics in a `LyricView` following the room position, without the "Próxima é sua" highlight.
23. WHERE the song has no timed lyrics the Tela do Visitante SHALL show "Esta música não tem letra sincronizada."
24. The Tela do Visitante SHALL show at the bottom the fixed sentence "Visitantes acompanham a letra. Só o Mestre controla a sala."
25. The Tela do Visitante SHALL show no naipe selector, mix slider, metronome row, loop control or playback control.
26. WHEN the Visitante taps "Sair" THEN the app SHALL show the `ConfirmSheet` "Sair da sala?" / "Você deixa de acompanhar o ensaio." with "Continuar na sala" / "Sair da sala", and confirming SHALL leave the room and open the Biblioteca.
27. WHEN the room ends (Mestre ended it, 30 min idle, return failed) THEN the Visitante SHALL reach the Biblioteca with the same toasts as the Cantor.

**Independent Test**: Widget da Tela do Visitante em cada estado (sem música, parado, tocando, pausado, em loop, sem letra, sem rede), nos dois temas.

---

### P1: Pedir e liberar áudio ⭐ MVP

**User Story**: Como Visitante, quero pedir áudio ao Mestre e, liberado, ouvir o coro junto com a sala.

**Why P1**: RF36; UI_SPEC §6.11 card de áudio.

**Acceptance Criteria**:

28. WHILE the Visitante has no audio and no request pending the audio card SHALL show "Você está sem áudio" and the primary button "Pedir áudio".
29. WHEN the Visitante taps "Pedir áudio" THEN the device SHALL send one audio request to the master and the card SHALL show "Pedido enviado" and "Cancelar pedido".
30. WHEN the Visitante taps "Cancelar pedido" THEN the device SHALL withdraw the request, the card SHALL return to "Você está sem áudio" and the master's row SHALL return to "Visitante · sem áudio".
31. WHEN an audio request arrives THEN the Sala do Mestre SHALL show the Visitante row as "Visitante · pediu áudio" with "Recusar" and "Liberar áudio" and the toast "<nome> pediu áudio."
32. WHEN the Mestre taps "Liberar áudio" THEN the Visitante SHALL load the song tracks and the card SHALL show "Áudio liberado" (success) and "Carregando a música…" until they load.
33. WHEN the Mestre taps "Recusar" on an audio request THEN the Visitante card SHALL return to "Você está sem áudio" with the toast "<Mestre> não liberou o áudio."
34. WHILE audio is granted and the song is loaded the Visitante device SHALL play every track of the song at the same volume, in sync with the room (start, pause, loop), and the room click when the room metronome is on.
35. WHILE audio is granted the audio card SHALL show "Áudio liberado" and the toggle "Silenciar" / "Voltar o áudio", with the toasts "Áudio silenciado" / "Áudio de volta".
36. WHEN the Mestre changes the song for a Visitante with audio granted THEN the Visitante device SHALL load the new song without a new request.
37. IF loading the song fails on a Visitante with audio granted THEN the card SHALL show "Não deu para carregar a música." and "Tentar de novo".
38. WHILE audio is granted and the network is lost the loaded audio SHALL keep playing, as on the Tela do Cantor (RF22).
39. WHILE audio is granted and playing the lock screen SHALL show the song and "Sala de <Mestre>", and Pausar/Tocar SHALL silence or restore audio only on this device.

**Independent Test**: E2E de dois controladores: o Visitante pede, o Mestre libera, ambos os motores recebem o mesmo `playAt`; antes da liberação o motor do Visitante não recebe nenhuma faixa.

---

### P1: Visitante não controla nem baixa sem liberação ⭐ MVP

**User Story**: Como Mestre, quero que um Visitante nunca mude a sala nem receba áudio que eu não liberei, mesmo com um app adulterado.

**Why P1**: RF34; critério de aceite do MVP.

**Acceptance Criteria**:

40. WHILE a Visitante has no audio granted the Visitante device SHALL request no track.
41. IF a Visitante without audio granted sends a track request THEN the master SHALL send no track data and SHALL drop the request with `room.visitor-not-allowed`.
42. IF a Visitante sends a naipe choice, a playback, loop or metronome command or room state, or a handover answer THEN the master SHALL drop it and the room state SHALL not change. The naipe choice and the handover answer are refused with `room.visitor-not-allowed` by the room access rule; a forged control or room-state message is dropped like any message that only the master may send (REH-15), with no code.
43. IF a Visitante sends an audio request while one is pending THEN the master SHALL ignore it with `room.audio-request-pending` and show a single request.
44. IF a Visitante with audio granted sends an audio request THEN the master SHALL ignore it with `room.audio-already-granted`.
45. WHILE a Visitante has no audio granted the Visitante device SHALL save no song to the Biblioteca.
46. WHEN a Visitante with audio granted receives a song THEN the song SHALL stay in the Biblioteca read-only, as for a Cantor.

**Independent Test**: Testes do `RehearsalHost` com mensagens forjadas de um Visitante (pedido de faixa, naipe, comando) e contagem de bytes enviados = 0.

---

### P2: Música que o Visitante já tem

**User Story**: Como Visitante que já tem a música no aparelho, quero ouvir sem precisar pedir.

**Why P2**: RF36 primeira parte; nada é transferido, então não há o que o Mestre aprovar.

**Acceptance Criteria**:

47. WHEN the room song arrives and every track's SHA-256 matches a file already on the Visitante device THEN the device SHALL play the song with audio granted for that song, requesting no track.
48. WHILE the Visitante plays a song it already has the audio card SHALL show "Áudio liberado" and "Você já tem esta música." and the toggle "Silenciar" / "Voltar o áudio".
49. WHEN the Mestre changes to a song the Visitante does not have and audio was not granted by the Mestre THEN the card SHALL return to "Você está sem áudio".
50. IF only some tracks of the song are on the Visitante device THEN the Visitante SHALL be treated as not having the song.

**Independent Test**: Visitante com a música recebida antes (mesmos hashes) entra e o motor toca sem nenhum pedido de faixa.

---

### P2: Visitante na troca de Mestre e na volta

**User Story**: Como Visitante, quero continuar na sala quando o Mestre passa o comando ou quando minha rede cai por pouco tempo.

**Why P2**: Passar mestre (RF28) e a volta em 2 min já existem para o Cantor; o Visitante não pode ser o único a cair.

**Acceptance Criteria**:

51. WHEN the Mestre passes the master THEN each Visitante SHALL return to the new Mestre without a new request, keeping the Visitante role and the audio grant.
52. WHEN the Mestre passes the master with a Visitante audio request pending THEN the request SHALL be dropped and the Visitante card SHALL show "Você está sem áudio".
53. WHEN a Visitante returns within 2 min of losing the connection THEN the master SHALL admit it again without approval, with the same role and audio grant.

**Independent Test**: E2E de troca de mestre com um Visitante liberado: depois da troca o Visitante continua ouvindo e aparece na aba "Pessoas" do novo Mestre como Visitante.

---

## Edge Cases

- IF a Cantor's device sends a join request with the Visitante role and the room is full THEN the master SHALL refuse it as "Sala cheia", as for a Cantor (VIS-15).
- IF the protocol version of the joining device is 3 THEN the master SHALL refuse with the existing protocol refusal (Assumptions, versão do protocolo).
- WHEN the Mestre approves an audio request while no song is chosen THEN the grant SHALL hold and the Visitante SHALL load the first song chosen (VIS-36).
- WHEN the Visitante cancels a request at the same time the Mestre approves THEN the master's answer SHALL win: the grant holds and the card shows "Áudio liberado" (the cancel arrives at a grant and is dropped).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| VIS-01 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-02 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-03 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-04 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-05 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-06 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-07 | P1: Entrar como Visitante | Execute | Implemented |
| VIS-08 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-09 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-10 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-11 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-12 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-13 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-14 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-15 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-16 | P1: Mestre aprova e vê Visitantes | Execute | Implemented |
| VIS-17 | P1: Tela do Visitante | Execute | Implemented |
| VIS-18 | P1: Tela do Visitante | Execute | Implemented |
| VIS-19 | P1: Tela do Visitante | Execute | Implemented |
| VIS-20 | P1: Tela do Visitante | Execute | Implemented |
| VIS-21 | P1: Tela do Visitante | Execute | Implemented |
| VIS-22 | P1: Tela do Visitante | Execute | Implemented |
| VIS-23 | P1: Tela do Visitante | Execute | Implemented |
| VIS-24 | P1: Tela do Visitante | Execute | Implemented |
| VIS-25 | P1: Tela do Visitante | Execute | Implemented |
| VIS-26 | P1: Tela do Visitante | Execute | Implemented |
| VIS-27 | P1: Tela do Visitante | Execute | Implemented |
| VIS-28 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-29 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-30 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-31 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-32 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-33 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-34 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-35 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-36 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-37 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-38 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-39 | P1: Pedir e liberar áudio | Execute | Implemented |
| VIS-40 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-41 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-42 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented — state unchanged: `test/data/rehearsal_room/rehearsal_host_visitor_test.dart` ("a forged naipe, room state, song data or handover answer from a Visitante changes nothing (VIS-42)"), `test/e2e/visitor_flow_test.dart` (forged naipe and room state); code: `test/domain/rehearsal_room/room_access_rules_test.dart` |
| VIS-43 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-44 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-45 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-46 | P1: Visitante não controla nem baixa sem liberação | Execute | Implemented |
| VIS-47 | P2: Música que o Visitante já tem | Execute | Implemented |
| VIS-48 | P2: Música que o Visitante já tem | Execute | Implemented |
| VIS-49 | P2: Música que o Visitante já tem | Execute | Implemented |
| VIS-50 | P2: Música que o Visitante já tem | Execute | Implemented |
| VIS-51 | P2: Visitante na troca de Mestre e na volta | Execute | Implemented |
| VIS-52 | P2: Visitante na troca de Mestre e na volta | Execute | Implemented |
| VIS-53 | P2: Visitante na troca de Mestre e na volta | Execute | Implemented |

**Coverage:** 53 total, 0 mapped to tasks, 53 unmapped ⚠️ (tasks not written yet)

---

## Implicit-requirement dimensions

| Dimension | Coverage |
| --- | --- |
| Input validation & bounds | VIS-12 (papel decidido pelo Mestre), VIS-15 (limite de 8), VIS-50 (música parcial) |
| Failure / partial-failure states | VIS-37 (falha ao carregar), VIS-38 (rede caiu com áudio), VIS-27 (sala acabou) |
| Idempotency / retry / duplicate handling | VIS-43, VIS-44 (pedido repetido), Edge Case cancelar × liberar |
| Auth boundaries & rate limits | VIS-40–VIS-42 (Visitante não controla nem recebe faixa); rate limit N/A because o pedido repetido já é descartado (VIS-43) e a sala tem no máximo 8 pessoas |
| Concurrency / ordering | Edge Case cancelar × liberar; VIS-52 (pedido pendente na troca de Mestre) |
| Data lifecycle / expiry | VIS-45, VIS-46 (o que fica na Biblioteca); liberação dura até sair (Assumptions) |
| Observability | N/A because mensagens descartadas já são registradas sem conteúdo sensível pelo caminho existente; os códigos novos (Assumptions) entram nele |
| External-dependency failure | VIS-38 (rede), VIS-37 (arquivo) |
| State-transition integrity | Card de áudio: sem áudio → pedido enviado → liberado / recusado (VIS-28–VIS-33), VIS-49 |

---

## Success Criteria

- [ ] Um Visitante sem liberação passa uma sessão inteira (escolha de música, tocar, pausar, loop, troca de música) com 0 bytes de faixa recebidos.
- [ ] Do toque em "Liberar áudio" até o Visitante tocar em sincronia com a sala, o mesmo `playAt` dos Cantores chega ao motor dele (≤ 100 ms de diferença em aparelho, roteiro de teste em aparelho).
- [ ] Toda mensagem forjada de um Visitante (pedido de faixa, naipe, comando) deixa o estado da sala igual.
