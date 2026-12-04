# Controles da sala de ensaio Specification

## Problem Statement

A sala de ensaio (feature `rehearsal-room`) já toca, pausa e mantém todos sincronizados, mas o Mestre ainda não consegue repetir um trecho, ligar o metrônomo para todos nem passar o comando para outra pessoa. Também falta a regra de a sala fechar depois de 30 min sem atividade, com aviso antes: hoje só existe o limite de 30 min por pessoa, renovado por qualquer mensagem dela, e a sala em si nunca fecha. Sem esses controles o ensaio coletivo (RF08–RF10, RF28, RF51–RF53, RNF-CONF-05) não fecha o MVP.

## Goals

- [ ] O Mestre marca um trecho e todos os aparelhos repetem o trecho sozinhos, sem mensagem de rede a cada volta, na mesma posição da sala.
- [ ] O Mestre liga e desliga o metrônomo para todos com um toque; o clique segue início, pausa e loop, e cada pessoa ajusta o volume só no próprio aparelho.
- [ ] O Mestre passa o comando a um Cantor conectado; o aparelho dele assume a sala e todos continuam nela sem nova aprovação e sem o áudio parar.
- [ ] Uma sala só fecha depois de 30 min sem ação do Mestre e sem música tocando, com aviso 5 min antes; ninguém cai por inatividade própria enquanto a sala está aberta.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Definir ou ajustar o andamento dentro da sala | O andamento é dado da música; a `TempoSheet` fica no Modo solo (UI_SPEC §6.12) |
| Arrastar a posição (seek) na sala | Não previsto na UI_SPEC da sala; só o loop muda a posição |
| Tela do Visitante, pedir/liberar áudio (§6.11, RF33–RF36) | Feature própria do Visitante |
| Registrar ensaios em sala no histórico (RF38) | O histórico hoje só grava o Modo solo; registro de sala é feature própria |
| Eleição automática de mestre quando o Mestre cai | Fora do MVP (CLAUDE.md, "Automatic master election") |
| Volume padrão do metrônomo no Perfil (`metronomeVolume`) | A tela Perfil e Preferências (§6.13) ainda não existe |
| Medição real da diferença entre aparelhos na volta do loop | Só em aparelho: entra no roteiro de teste em aparelho |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Passar mestre | O aparelho do novo Mestre assume a sala (passa a ser o ponto de conexão); os demais se reconectam a ele sozinhos, sem nova aprovação, com a música, a posição, o loop e o metrônomo mantidos; o Mestre antigo vira Cantor e pode sair sem encerrar a sala | Escolha do usuário (2026-11-29) | y |
| O que mantém a sala aberta | Qualquer ação do Mestre (iniciar, pausar, continuar, loop, metrônomo, trocar música, aprovar ou recusar entrada, passar mestre, "Manter aberta") ou a música tocando | Escolha do usuário (2026-11-29); RNF-CONF-05 "atividade de controle ou presença" | y |
| Marcar o loop | Igual ao Modo solo: "Marcar início do loop" → "Marcar fim do loop" → "Desligar loop", só com a música tocando; o início marcado fica só no aparelho do Mestre até o fim ser marcado | Mesmo gesto que o Mestre já conhece no Modo solo (UI_SPEC §6.12) | n |
| Fim antes do início | Recusa com o banner "Trecho recusado", nenhum loop enviado e o início marcado é descartado | Mesma regra do Modo solo; PRD §7.3 | n |
| Pausar com o loop ativo | O loop continua ativo; "Continuar para todos" retoma dentro do trecho | O Mestre pausa para corrigir e repete o mesmo trecho | n |
| Trocar música | Desliga o loop, descarta um início marcado e volta o metrônomo ao "ligar ao abrir" da nova música | O loop e o clique pertencem à música | n |
| Metrônomo sem andamento | Botão "Metrônomo" desativado com a frase "Esta música não tem andamento." | A sala não ajusta andamento (Out of Scope) | n |
| Volume do clique | Linha "Metrônomo" com volume e M, só neste aparelho, começando em 100 % a cada sala; aparece para Mestre e Cantor enquanto o metrônomo da sala está ligado | RF53; mesmo `MixTrackRow` do Modo solo (sem S) | n |
| "Silenciar" | Também silencia o clique | "Silenciar" zera o áudio deste aparelho | n |
| Quem pode receber o mestre | Só quem está conectado e com a música pronta (ou qualquer conectado quando a sala não tem música) | O novo Mestre precisa ter os arquivos para enviar a quem entrar depois | n |
| Prazo para assumir | 10 s; sem confirmação o Mestre antigo continua Mestre e vê "Não deu para passar o mestre." | Mesmo prazo da troca de chaves da sessão (`handshakeTtl`) | n |
| Confirmação da troca no novo Mestre | Depois de responder que assume, o aparelho escolhido espera até 25 s a conexão antiga fechar; um cancelamento ou o prazo vencido o fazem voltar ao Mestre antigo como Cantor | Uma resposta que chega depois dos 10 s não pode deixar duas salas abertas; 25 s = os 10 s do Mestre antigo mais os envios de troca, com margem (`defaultHandoverConfirmTimeout`) | y |
| Códigos de falha | `room.no-loop-start` (fim sem início marcado), `room.loop-invalid` (fim ≤ início, CTL-03), `room.no-loop` (desligar sem loop ativo), `room.handing-over` (controle durante a troca, CTL-38), `room.handover-not-eligible` (pessoa que não pode receber, CTL-31), `room.handover-failed` (troca cancelada, CTL-39) | Códigos usados no código; a UI os traduz, o domínio não conhece texto | n |
| Código e nome da sala após passar | O código continua o mesmo; o anúncio passa a "Sala de <novo Mestre>" e o aparelho antigo para de anunciar | Quem já tem o código continua conseguindo entrar | n |
| Pedidos de entrada pendentes ao passar | São recusados; quem pediu vê "A sala mudou de Mestre. Peça para entrar de novo." | A aprovação é do Mestre que recebeu o pedido | n |
| Aviso de inatividade | Só o Mestre vê, aos 25 min parado; os Cantores só ficam sabendo quando a sala fecha | Só o Mestre pode manter a sala aberta | n |
| Fechar por inatividade | Igual a "Encerrar": todos voltam à Biblioteca com o toast "A sala fechou depois de 30 min sem atividade." | Mesmo caminho já testado do encerramento (REH-53–55) | n |
| Inatividade por pessoa | Continua como está: qualquer mensagem autenticada da pessoa renova o prazo dela, e a resposta à sondagem a cada 2 s chega sempre; CTL-24 vira teste de guarda | `room_session_state_machine.dart:185-188` já renova `lastActivityAt`; nada a corrigir | n |
| Versão do protocolo | Mensagens novas sobem `roomProtocolVersion` para 3; aparelho com versão 2 recebe a recusa de protocolo existente | AD-015 | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Loop na sala ⭐ MVP

**User Story**: Como Mestre, quero marcar um trecho e fazer todos repetirem esse trecho juntos, para ensaiar a passagem difícil sem voltar a música na mão.

**Why P1**: RF08–RF10 são Must; repetir trechos é o uso principal de um ensaio.

**Acceptance Criteria**:

1. WHEN o Mestre toca "Marcar início do loop" com a música tocando THEN o app SHALL guardar a posição atual da sala como início, trocar o botão para "Marcar fim do loop" e não enviar nada aos Cantores. (CTL-01)
2. WHEN o Mestre toca "Marcar fim do loop" numa posição maior que o início THEN o Mestre SHALL enviar a todos o estado da sala com o loop (início, fim) e trocar o botão para "Desligar loop" (positivo). (CTL-02)
3. IF o fim marcado é menor ou igual ao início THEN o app SHALL mostrar o banner "Trecho recusado", não enviar loop e voltar o botão para "Marcar início do loop". (CTL-03)
4. WHILE a música não está tocando e não há loop ativo, o botão de loop SHALL ficar desativado com a frase "Inicie a música para marcar o loop.". (CTL-04)
5. WHILE o loop está ativo e a sala toca, cada aparelho SHALL voltar do fim ao início do trecho pelo próprio relógio, sem receber mensagem a cada volta. (CTL-05)
6. WHILE o loop está ativo, depois de passar o fim a posição da sala SHALL ser `início + max(0, (e mod C) − 500)`, com `e = posição sem loop − fim` e `C = (fim − início) + 500` (cada volta segura 500 ms no início, AD-019), igual em todos os aparelhos para o mesmo estado e instante. (CTL-06)
7. WHEN o Mestre toca "Desligar loop" THEN todos os aparelhos SHALL continuar da posição atual da sala, sem voltar ao início da música, e o botão SHALL voltar a "Marcar início do loop". (CTL-07)
8. WHILE o loop está ativo, o `PlaybackProgress` do Mestre e do Cantor SHALL mostrar a região do trecho; a legenda do Mestre SHALL ser "Repetindo trecho 0:41–1:12" e a do Cantor "Repetindo trecho 0:41–1:12 · Mestre: Marina" (tempos em Geist Mono). (CTL-08)
9. WHEN o Mestre pausa e continua com o loop ativo THEN o loop SHALL continuar ativo e a reprodução SHALL retomar na posição pausada, dentro do trecho. (CTL-09)
10. WHEN um Cantor fica pronto ou volta à sala com o loop ativo THEN ele SHALL tocar sincronizado na posição da sala dentro do trecho. (CTL-10)
11. WHEN o Mestre troca a música THEN o app SHALL desligar o loop e descartar um início marcado. (CTL-11)
12. IF chega um loop com início < 0, fim ≤ início, fim maior que a duração da música ou de quem não é o Mestre THEN o aparelho SHALL ignorá-lo sem mudar a reprodução. (CTL-12)

**Independent Test**: E2E com dois controladores e relógio de teste: o Mestre marca 0:10–0:20, o relógio avança 25 s e os dois motores recebem o mesmo salto para 0:10 no mesmo instante, sem mensagem nova na rede; "Desligar loop" deixa os dois seguindo da posição atual.

---

### P1: Metrônomo da sala ⭐ MVP

**User Story**: Como Mestre, quero ligar o metrônomo para todos com um toque, e como Cantor quero ajustar o volume do clique só no meu fone.

**Why P1**: RF51 e RF52 são Must; RF53 (volume local) é Should mas sai junto, pela mesma linha de mix.

**Acceptance Criteria**:

1. WHEN o Mestre envia os dados da música e ela tem andamento THEN os dados SHALL incluir BPM, tempos por compasso e acento no primeiro tempo. (CTL-13)
2. WHERE a música da sala tem andamento, o Mestre SHALL ver o botão "Metrônomo ♩ 72" (BPM em Geist Mono), positivo quando ligado. (CTL-14)
3. WHEN o Mestre toca o botão do metrônomo THEN o Mestre SHALL enviar a todos o estado da sala com o metrônomo ligado ou desligado e mostrar o toast "Metrônomo ligado para todos" ou "Metrônomo desligado para todos". (CTL-15)
4. WHILE o metrônomo da sala está ligado, cada aparelho pronto SHALL tocar o clique na linha do tempo da música, seguindo iniciar, pausar, continuar e o loop. (CTL-16)
5. IF a música da sala não tem andamento THEN o botão "Metrônomo" SHALL ficar desativado com a frase "Esta música não tem andamento.". (CTL-17)
6. WHILE o metrônomo da sala está ligado, o Mestre e o Cantor SHALL ver uma linha "Metrônomo" com volume e M que mudam o clique só no próprio aparelho, começando em 100 %. (CTL-18)
7. IF o clique não puder ser preparado num aparelho THEN esse aparelho SHALL continuar tocando as vozes sem o clique e mostrar o banner "Metrônomo desligado" com "Não foi possível preparar o metrônomo.". (CTL-19)
8. WHILE o aparelho está em "Silenciar", o clique SHALL ficar mudo também. (CTL-20)
9. WHEN o Mestre escolhe uma música THEN o metrônomo da sala SHALL começar ligado só se a música tem andamento com "ligar ao abrir". (CTL-21)
10. WHEN um Cantor fica pronto ou volta à sala com o metrônomo ligado THEN ele SHALL tocar o clique alinhado à posição da sala. (CTL-22)
11. IF chega um estado de metrônomo de quem não é o Mestre THEN o aparelho SHALL ignorá-lo. (CTL-23)

**Independent Test**: E2E com dois controladores: o Mestre liga o metrônomo; os dois motores recebem a faixa de clique e o mesmo `playAt`; o volume do clique mudado no Cantor não muda o do Mestre.

---

### P1: Sala aberta enquanto há ensaio ⭐ MVP

**User Story**: Como Mestre, quero que a sala só feche quando ninguém está ensaiando, com aviso antes, para não perder o grupo no meio de um ensaio longo.

**Why P1**: RNF-CONF-05; hoje a sala em si nunca fecha por inatividade.

**Acceptance Criteria**:

1. WHILE a sala está aberta, uma pessoa conectada SHALL continuar na sala independentemente do tempo desde que entrou; ela só sai por queda, saída, encerramento ou fechamento da sala. (CTL-24)
2. WHEN o Mestre faz uma ação (iniciar, pausar, continuar, loop, metrônomo, trocar música, aprovar ou recusar entrada, passar mestre, "Manter aberta") THEN o app SHALL zerar o tempo sem atividade da sala. (CTL-25)
3. WHILE a sala toca, o tempo sem atividade SHALL ficar zerado. (CTL-26)
4. WHEN a sala completa 25 min sem atividade THEN o Mestre SHALL ver o banner warning "A sala fecha em 5 min sem atividade" com o botão tonal "Manter aberta". (CTL-27)
5. WHEN o Mestre toca "Manter aberta" THEN o app SHALL zerar o tempo sem atividade e tirar o banner. (CTL-28)
6. WHEN a sala completa 30 min sem atividade THEN o Mestre SHALL encerrar a sala para todos pelo mesmo caminho de "Encerrar", e todos SHALL voltar à Biblioteca com o toast "A sala fechou depois de 30 min sem atividade.". (CTL-29)
7. WHEN o Mestre faz qualquer ação com o banner visível THEN o banner SHALL sumir. (CTL-30)

**Independent Test**: Teste com relógio falso: um Cantor conectado há 40 min com a música tocando continua na sala; com a sala parada, o aviso aparece aos 25 min, "Manter aberta" adia, e aos 30 min sem ação todos recebem o encerramento.

---

### P2: Passar mestre

**User Story**: Como Mestre, quero passar o comando da sala para outra pessoa, para eu poder cantar ou ir embora sem acabar o ensaio de todos.

**Why P2**: RF28 é Should; o MVP aceita um Mestre único com transferência manual (PRD, riscos).

**Acceptance Criteria**:

1. WHEN o Mestre toca "Passar mestre" THEN o app SHALL abrir a folha "Passar mestre" com as pessoas conectadas e com a música pronta (sem música, todas as conectadas). (CTL-31)
2. IF ninguém pode receber THEN a folha SHALL mostrar "Ninguém pode receber agora. Só quem já carregou a música." (CTL-32)
3. WHEN o Mestre escolhe uma pessoa THEN o app SHALL pedir confirmação com a `ConfirmSheet` "Passar mestre para Pedro?" / "Pedro passa a controlar a sala. Você continua cantando.", botões "Continuar como mestre" e "Passar mestre". (CTL-33)
4. WHEN o Mestre confirma THEN o aparelho escolhido SHALL assumir a sala com o mesmo código e a mesma música, fase, posição, loop e metrônomo, e passar a anunciá-la como "Sala de Pedro"; o aparelho antigo SHALL parar de anunciar. (CTL-34)
5. WHEN o novo Mestre assume THEN cada outra pessoa da sala SHALL se reconectar a ele sem pedido de aprovação, provando que estava na sala, e o áudio SHALL continuar tocando durante a troca. (CTL-35)
6. WHEN o novo Mestre assume THEN o Mestre antigo SHALL ir para a Tela do Cantor mantendo naipe e mix, e o novo Mestre SHALL ir para a Sala do Mestre mantendo naipe e mix. (CTL-36)
7. WHEN o novo Mestre assume THEN o novo Mestre SHALL ver o toast "Você agora é o Mestre." e as demais pessoas "Pedro agora é o Mestre.". (CTL-37)
8. WHILE a troca está em andamento, a Sala do Mestre antiga SHALL desativar iniciar, pausar, loop, metrônomo, trocar música e passar mestre, com a frase "Passando o mestre para Pedro…". (CTL-38)
9. IF o aparelho escolhido não assume em 10 s, recusa ou sai da sala antes THEN o Mestre antigo SHALL continuar Mestre, com todos ainda conectados a ele, e ver o toast "Não deu para passar o mestre.". Se o aparelho escolhido já respondeu que assume, ele SHALL esperar até 25 s pela confirmação do Mestre antigo (o fim da conexão antiga); se recebe o cancelamento ou o prazo passa, ele SHALL fechar a sua cópia da sala e voltar ao Mestre antigo como Cantor, com a música, o naipe e o mix mantidos e sem novo pedido de aprovação (rodada de bugs #4, opção B). (CTL-39)
10. IF uma pessoa não consegue alcançar o novo Mestre THEN ela SHALL seguir o caminho de volta existente (tentativas por 2 min, depois "Não deu para voltar à sala."). (CTL-40)
11. WHEN o Mestre passa o mestre com pedidos de entrada pendentes THEN cada pedido SHALL ser recusado e quem pediu SHALL ver "A sala mudou de Mestre. Peça para entrar de novo.". (CTL-41)
12. IF uma mensagem de passar mestre vem de quem não é o Mestre, aponta para quem não está conectado ou uma pessoa tenta se reconectar ao novo Mestre sem ter estado na sala THEN o aparelho SHALL ignorá-la ou recusar a conexão, sem mudar a sala. (CTL-42)
13. WHEN o novo Mestre assume THEN a notificação da tela bloqueada de todos SHALL mostrar "Sala de Pedro", com Tocar/Pausar para todos só no novo Mestre. (CTL-43)

**Independent Test**: E2E com três controladores (Mestre, Pedro, Ana) e relógio de teste: com a música tocando em loop, o Mestre passa para Pedro; Ana se reconecta a Pedro sem pedido, nenhum motor recebe `pause`, Pedro pausa para todos e o Mestre antigo (agora Cantor) pausa junto.

---

## Edge Cases

- IF o Mestre marca o início e a música chega ao fim antes do fim ser marcado THEN o app SHALL descartar o início marcado. (CTL-44)
- WHEN o fim do loop é igual à duração da música THEN o loop SHALL ser aceito e a volta SHALL acontecer no fim da música em vez de parar. (CTL-45)
- IF um aparelho com `roomProtocolVersion` 2 pede para entrar THEN o Mestre SHALL recusar com a recusa de protocolo existente. (CTL-46)
- IF o estado de loop ou metrônomo chega com revisão de estado menor ou igual à última aplicada THEN o aparelho SHALL ignorá-lo. (CTL-47)
- WHEN o Mestre passa o mestre com a sala parada há 20 min THEN o tempo sem atividade SHALL zerar no novo Mestre. (CTL-48)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| CTL-01 | P1: Loop | - | Verified |
| CTL-02 | P1: Loop | - | Verified |
| CTL-03 | P1: Loop | - | Verified |
| CTL-04 | P1: Loop | - | Verified |
| CTL-05 | P1: Loop | - | Verified |
| CTL-06 | P1: Loop | - | Verified |
| CTL-07 | P1: Loop | - | Verified |
| CTL-08 | P1: Loop | - | Verified |
| CTL-09 | P1: Loop | - | Verified |
| CTL-10 | P1: Loop | - | Verified |
| CTL-11 | P1: Loop | - | Verified |
| CTL-12 | P1: Loop | - | Verified |
| CTL-13 | P1: Metrônomo | - | Verified |
| CTL-14 | P1: Metrônomo | - | Verified |
| CTL-15 | P1: Metrônomo | - | Verified |
| CTL-16 | P1: Metrônomo | - | Verified |
| CTL-17 | P1: Metrônomo | - | Verified |
| CTL-18 | P1: Metrônomo | - | Verified |
| CTL-19 | P1: Metrônomo | - | Verified |
| CTL-20 | P1: Metrônomo | - | Verified |
| CTL-21 | P1: Metrônomo | - | Verified |
| CTL-22 | P1: Metrônomo | - | Verified |
| CTL-23 | P1: Metrônomo | - | Verified |
| CTL-24 | P1: Sala aberta | - | Verified |
| CTL-25 | P1: Sala aberta | - | Verified |
| CTL-26 | P1: Sala aberta | - | Verified |
| CTL-27 | P1: Sala aberta | - | Verified |
| CTL-28 | P1: Sala aberta | - | Verified |
| CTL-29 | P1: Sala aberta | - | Verified |
| CTL-30 | P1: Sala aberta | - | Verified |
| CTL-31 | P2: Passar mestre | - | Verified |
| CTL-32 | P2: Passar mestre | - | Verified |
| CTL-33 | P2: Passar mestre | - | Verified |
| CTL-34 | P2: Passar mestre | - | Verified |
| CTL-35 | P2: Passar mestre | - | Verified |
| CTL-36 | P2: Passar mestre | - | Verified |
| CTL-37 | P2: Passar mestre | - | Verified |
| CTL-38 | P2: Passar mestre | - | Verified |
| CTL-39 | P2: Passar mestre | - | Verified |
| CTL-40 | P2: Passar mestre | - | Verified |
| CTL-41 | P2: Passar mestre | - | Verified |
| CTL-42 | P2: Passar mestre | - | Verified |
| CTL-43 | P2: Passar mestre | - | Verified |
| CTL-44 | Edge | - | Verified |
| CTL-45 | Edge | - | Verified |
| CTL-46 | Edge | - | Verified |
| CTL-47 | Edge | - | Verified |
| CTL-48 | Edge | - | Verified |

**Coverage:** 48 total, 0 mapped to tasks, 48 unmapped ⚠️ (mapeamento no Tasks)

---

## Implicit-requirement dimensions

| Dimension | Coverage |
| --- | --- |
| Input validation & bounds | CTL-03/12 (limites do loop), CTL-45 (fim = duração), CTL-17 (sem andamento) |
| Failure / partial-failure | CTL-19 (clique não prepara), CTL-39 (troca de mestre falha), CTL-40 (não alcança o novo Mestre) |
| Idempotency / retry / dedup | CTL-47 (revisão de estado), CTL-40 (tentativas de volta existentes) |
| Auth boundaries | CTL-12/23/42 (só o Mestre controla e passa), CTL-35 (reconexão prova que estava na sala) |
| Concurrency / ordering | CTL-38 (controles travados durante a troca), CTL-41 (pedidos pendentes), CTL-11 (troca de música com loop) |
| Data lifecycle / expiry | CTL-24–29 (inatividade da sala), CTL-48 (tempo zera no novo Mestre) |
| Observability | N/A because o app não tem telemetria nem servidor; o estado aparece na UI (CTL-08, CTL-27, CTL-38) |
| External-dependency failure | CTL-35/40 (rede na troca de mestre), CTL-05 (loop sem rede) |
| State-transition integrity | CTL-01–04/07 (estados do botão de loop), CTL-09 (pausa com loop), CTL-36 (papéis após a troca), CTL-46 (versão do protocolo) |

---

## Success Criteria

- [ ] Em teste E2E, dois motores recebem o mesmo salto de loop no mesmo instante sem mensagem nova na rede, e "Desligar loop" deixa os dois seguindo da posição atual.
- [ ] Em teste E2E, o metrônomo ligado pelo Mestre chega aos dois motores com o mesmo `playAt`, e o volume do clique de um não muda o do outro.
- [ ] Em teste com relógio falso, um Cantor fica conectado 40 min com a sala ativa; a sala parada fecha aos 30 min com aviso aos 25 min.
- [ ] Em teste E2E com três controladores, passar o mestre não envia `pause` a nenhum motor e o novo Mestre passa a controlar todos.
- [ ] Roteiro de teste em aparelho cobre a volta do loop e a troca de mestre em celulares reais (não executado sem aparelho).
