# Room Low Screens Specification

Cobre a #17 (sobras da #14 / `telas-sala`): ajustes da Tela do Cantor e da Sala do Mestre em telas baixas com fonte grande, os dois testes de rede instáveis e o `NavPill` que ocupa a largura toda. Medições de origem: relatório do ui-reviewer rodada 4 e `.specs/features/telas-sala/validation.md`.

## Problem Statement

Em celulares de 640 dp de altura com fonte de 130% a 200%, e em alguns estados raros, a sala esconde coisas que deveria mostrar: a palavra da linha atual da letra, os controles "Silenciar", "Reconectar agora" e "Trocar" (que a SAL-10 manda ficar inteiros a 130%), e na Sala do Mestre o próprio "Iniciar para todos" fica cortado no pior caso. Dois testes de sala real falham às vezes sob carga com o erro 10054 do Windows. E o `NavPill` ocupa toda a largura que recebe, o que já obrigou dois contornos com `IntrinsicWidth`.

## Goals

- [ ] Na Tela do Cantor, a palavra da linha atual fica à vista sempre que há área de letra, e os controles que a SAL-10 manda mostrar inteiros a 130% ficam inteiros.
- [ ] Na Sala do Mestre, "Iniciar/Pausar/Continuar para todos" e "Silenciar" nunca ficam cortados, em nenhum tamanho e escala da matriz.
- [ ] Os dois testes de sala real param de falhar sob carga, pela causa e não por espera maior.
- [ ] `NavPill` ocupa só a largura do rótulo, sem contorno nas telas.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Foco no campo do código em "Entrar na sala" (320 dp, 200%) | Decisão do usuário: fica fora desta etapa |
| Letra antes de escolher o naipe em 640 dp com 170–200% | Decisão do usuário: vira exceção registrada na UI_SPEC, não correção (RLS-04) |
| Nova regra de layout além das que a SAL-01..15 e esta spec definem | A #17 é de ajustes; a estrutura de `telas-sala` fica |
| Tela do Visitante | Não aparece na #17; só não pode quebrar (RLS-17) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Letra sem naipe (item 3) | Registrar na UI_SPEC §6.10: antes de escolher o naipe, em modo compacto, a escolha do naipe ganha o espaço e a área da letra pode ficar sem linha; a letra volta depois da escolha | Decisão do usuário: a escolha é o próximo passo | y |
| Prioridade no Mestre quando falta espaço (itens 6–8) | 1) "Iniciar/Pausar/Continuar para todos" e "Silenciar"; 2) aviso de 25 min com "Manter aberta"; 3) "Trecho recusado"; 4) botão de pedidos. O que não cabe fixo vai para a área que rola, nunca é cortado | Decisão do usuário | y |
| `NavPill` | Ocupa só a largura do rótulo (com padding e área de toque ≥ 48 dp) em todas as telas; os dois `IntrinsicWidth` em volta dele saem | Decisão do usuário (incluir) | y |
| "Pior caso" do Mestre | Aviso de 25 min + pelo menos 1 pedido + "Trecho recusado" + música carregada, juntos | Combinação citada na #17, item 7 | y (issue #17) |
| Itens 4 e 5 | Tratados como violação da SAL-10 a 130% (já é requisito); corrigir, não registrar exceção | SAL-10 manda os controles inteiros sem rolar a 100% e 130% | y (spec telas-sala) |
| Testes instáveis (item 9) | Achar e corrigir a condição de corrida em `TcpSessionTransport.send` quando o cantor sai, com teste de regressão vermelho primeiro; nunca só aumentar espera | Regra do projeto: bug ganha teste de regressão; estabilidade pela causa (stabilize-flaky-tests) | y (memória do projeto) |
| Letra em 320×640 a 200% sem rede | A área da letra tem 57 dp e uma linha precisa de 69 dp: basta o topo das palavras à vista; a linha pode ficar cortada embaixo. Prioridade de 23/12 mantida (controles, mix, letra) | Decisão do usuário (2026-12-24) | y |
| Medição | Com a fonte Geist real, como na `telas-sala` | Medidas sem Geist mentem a largura | y (telas-sala) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Tela do Cantor mostra a linha e os controles ⭐ MVP

**User Story**: Como cantor com o celular pequeno e fonte grande, quero ver a palavra que estou cantando e alcançar "Silenciar", "Reconectar agora" e "Trocar" sem procurar, para não me perder no ensaio.

**Why P1**: Itens 1, 2, 4 e 5 da #17; os itens 4 e 5 já violam a SAL-10.

**Acceptance Criteria**:

1. WHILE a área da letra tem altura de pelo menos uma linha de texto da letra, a Tela do Cantor SHALL manter à vista o topo das palavras da linha atual, não só o topo do cartão. <!-- RLS-01 -->
2. WHEN a Tela do Cantor está em 320×640 ou 360×640 com fonte 200% (com ou sem rede, metrônomo e naipe) THEN o topo das palavras da linha atual SHALL estar dentro da área da letra; a primeira linha de texto só precisa caber inteira quando a área tem altura para ela (RLS-01). <!-- RLS-02 -->
3. The teste de letra da Tela do Cantor SHALL conferir a posição do texto da linha atual (`find.text`) e não a do cartão, e SHALL incluir o estado "sem rede + metrônomo + naipe" em 320×640 com 200%. <!-- RLS-03 -->
4. WHILE o cantor ainda não escolheu o naipe, em modo compacto, a Tela do Cantor SHALL mostrar as opções de naipe inteiras, e a área da letra PODE ficar sem linha; a UI_SPEC §6.10 SHALL registrar essa exceção. <!-- RLS-04 -->
5. WHEN a Tela do Cantor está em 390×844 com fonte de 115% a 130%, sem rede e sem naipe escolhido THEN "Silenciar" e "Reconectar agora" SHALL estar inteiros à vista, sem rolar. <!-- RLS-05 -->
6. WHEN a Tela do Cantor está em 390×844 com fonte 130%, sem rede, com metrônomo e naipe escolhido THEN "Trocar" SHALL estar inteiro à vista, sem rolar. <!-- RLS-06 -->
7. The Tela do Cantor SHALL continuar cumprindo SAL-09 e SAL-10 em toda a matriz (320×640, 360×640, 390×844, 600×960; 100%, 130%, 200%; claro e escuro). <!-- RLS-07 -->

**Independent Test**: Em 390×844 com fonte 130%, sem rede: "Silenciar", "Reconectar agora" e "Trocar" aparecem inteiros sem rolar. Em 320×640 com 200%, sem rede, metrônomo e naipe: a primeira palavra da linha atual aparece.

---

### P1: Sala do Mestre nunca corta os controles ⭐ MVP

**User Story**: Como Mestre com o celular pequeno e fonte grande, quero que "Iniciar para todos" e "Silenciar" fiquem sempre inteiros, e que os avisos importantes não sumam, para conduzir o ensaio mesmo com tudo acontecendo ao mesmo tempo.

**Why P1**: Itens 6, 7 e 8 da #17; o item 7 fere a métrica M1 (ação crítica a 1 toque).

**Acceptance Criteria**:

1. The Sala do Mestre SHALL mostrar a ação primária ("Iniciar/Pausar/Continuar para todos") e "Silenciar"/"Voltar o áudio" inteiras e sem rolar em toda a matriz, incluindo o pior caso. <!-- RLS-08 -->
2. WHEN não cabe tudo fixo THEN a Sala do Mestre SHALL manter fixos, nesta ordem de prioridade: 1) ação primária e "Silenciar"; 2) aviso de 25 min com "Manter aberta"; 3) "Trecho recusado"; 4) botão de pedidos. <!-- RLS-09 -->
3. IF um item de prioridade 2 a 4 não cabe fixo THEN a Sala do Mestre SHALL movê-lo para a área que rola, inteiro, e SHALL NOT cortá-lo. <!-- RLS-10 -->
4. WHEN o aviso de 25 min e um pedido aparecem juntos em 640 dp de altura com fonte 200% THEN o aviso e "Manter aberta" SHALL estar inteiros à vista, sem rolar. <!-- RLS-11 -->
5. WHEN um "Marcar fim do loop" é recusado THEN o banner "Trecho recusado" SHALL estar inteiro à vista em seguida, em 320×640 e 360×640 com 130%, e em 390×844 com 200%. <!-- RLS-12 -->
6. The Sala do Mestre SHALL continuar cumprindo SAL-01 a SAL-04 nos casos sem falta de espaço (existing tests stay green). <!-- RLS-13 -->

**Independent Test**: Em 320×640 com 200%, com aviso de 25 min, um pedido e "Trecho recusado": "Iniciar para todos" e "Silenciar" aparecem inteiros; o aviso e "Manter aberta" também; o botão de pedidos está na área que rola.

---

### P1: Testes de sala real estáveis ⭐ MVP

**User Story**: Como quem roda a suíte, quero que os testes de sala real passem sempre, para confiar no gate.

**Why P1**: Item 9 da #17; um gate instável esconde falhas reais.

**Acceptance Criteria**:

1. IF o cantor sai da sala enquanto o transporte ainda envia THEN `TcpSessionTransport.send` SHALL NOT propagar o erro de conexão reiniciada (10054) como falha não tratada, e o estado da sala SHALL ficar como num "Sair" normal. <!-- RLS-14 -->
2. The causa SHALL ter um teste de regressão que falha antes da correção e passa depois. <!-- RLS-15 -->
3. WHEN a suíte inteira roda 10 vezes seguidas THEN "with a real room 'Sair' leaves…" (`singer_room_notifier_test`) e o REH-56 (`active_room_rehearsal_test`) SHALL passar todas as vezes. <!-- RLS-16 -->

**Independent Test**: 10 execuções seguidas da suíte inteira, todas verdes, com o log guardado.

---

### P2: `NavPill` do tamanho do rótulo

**User Story**: Como quem monta uma tela, quero que o `NavPill` ocupe só o próprio rótulo, para o status caber na mesma linha sem contorno.

**Why P2**: Anotado na #17 como "fora daqui"; o usuário incluiu.

**Acceptance Criteria**:

1. The `NavPill` SHALL ocupar só a largura do próprio conteúdo (ícone, rótulo e padding), com área de toque ≥ 48 dp. <!-- RLS-18 -->
2. The Sala do Mestre e a Tela do Cantor SHALL NOT embrulhar o `NavPill` em `IntrinsicWidth`. <!-- RLS-19 -->
3. The telas que usam `NavPill` SHALL passar na matriz de layout sem estouro, como antes. <!-- RLS-20 -->
4. The COMPONENTS.md SHALL descrever a largura do `NavPill`. <!-- RLS-21 -->

**Independent Test**: Na Tela do Cantor em 320×640, "Sair" e o status dividem a linha de cima sem `IntrinsicWidth` no código.

---

## Edge Cases

- WHEN o Mestre está no pior caso e o aviso de 25 min some (alguém tocou "Manter aberta") THEN os itens de menor prioridade SHALL voltar a ficar fixos se couberem. <!-- coberto por RLS-09/RLS-10 -->
- IF a Tela do Visitante usa um widget de sala alterado aqui THEN ela SHALL continuar passando nos testes de antes. <!-- RLS-17 -->
- WHEN a pessoa muda a escala de fonte com a sala aberta THEN a prioridade do Mestre e a medição do Cantor SHALL ser refeitas (como a `telas-sala` já faz para o rodapé).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| RLS-01 | P1: Tela do Cantor | Tasks (T1) | Implemented |
| RLS-02 | P1: Tela do Cantor | Tasks (T1) | Implemented |
| RLS-03 | P1: Tela do Cantor | Tasks (T1) | Implemented |
| RLS-04 | P1: Tela do Cantor | Tasks (T3) | Implemented |
| RLS-05 | P1: Tela do Cantor | Tasks (T2) | Implemented |
| RLS-06 | P1: Tela do Cantor | Tasks (T2) | Implemented |
| RLS-07 | P1: Tela do Cantor | Tasks (T2) | Implemented |
| RLS-08 | P1: Sala do Mestre | Tasks (T4) | Implemented |
| RLS-09 | P1: Sala do Mestre | Tasks (T5, T6) | Implemented |
| RLS-10 | P1: Sala do Mestre | Tasks (T5) | Implemented |
| RLS-11 | P1: Sala do Mestre | Tasks (T5) | Implemented |
| RLS-12 | P1: Sala do Mestre | Tasks (T6) | Implemented |
| RLS-13 | P1: Sala do Mestre | Tasks (T4) | Implemented |
| RLS-14 | P1: Testes estáveis | Tasks (T7) | Implemented |
| RLS-15 | P1: Testes estáveis | Tasks (T7) | Implemented |
| RLS-16 | P1: Testes estáveis | Tasks (T8) | Implemented |
| RLS-17 | Edge | Tasks (T8) | Implemented |
| RLS-18 | P2: NavPill | Tasks (T9) | Implemented |
| RLS-19 | P2: NavPill | Tasks (T9) | Implemented |
| RLS-20 | P2: NavPill | Tasks (T9) | Implemented |
| RLS-21 | P2: NavPill | Tasks (T9) | Implemented |

**Coverage:** 21 total, 21 mapped to tasks, 0 unmapped

Implicit dimensions: concurrency / ordering → RLS-14..16 (send racing the leave); state-transition integrity → RLS-09/10 and the edge case on the warning going away; failure states → RLS-14; remaining dimensions N/A for this scope (layout and one transport race, no persistence, auth or external service).

---

## Success Criteria

- [ ] Nenhum item da #17 (1 a 9, mais o NavPill) reproduz nas medições da matriz.
- [ ] A ação primária do Mestre e "Silenciar" nunca cortados em nenhum ponto da matriz.
- [ ] 10 execuções seguidas da suíte inteira, todas verdes.
- [ ] UI_SPEC §6.9 e §6.10 e COMPONENTS.md (`NavPill`) atualizados.
