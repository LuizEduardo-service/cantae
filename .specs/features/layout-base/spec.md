# Layout Base Specification

Etapa 2 da épica #16 (reformulação do frontend), parte 1 de 2. Cobre a #2 e a parte base da #8. A localização (#12) é a feature `l10n`, feita depois desta.

## Problem Statement

O `CantaeScaffold` usa `Material` + `SafeArea`: o teclado cobre os campos e o rodapé (#2). O título da Biblioteca divide a linha com as ações do topo, quebra no meio da palavra e empurra o avatar para fora da tela em fonte grande (#8). Os componentes compartilhados têm alvos de 42–44 dp e alturas fixas que cortam texto em 200%. Tudo o que vem depois (barra inferior, redesenho das telas) monta em cima desses componentes, então eles precisam estar certos antes.

## Goals

- [ ] Com o teclado aberto, o campo em foco e o rodapé ficam visíveis em todas as telas com campo.
- [ ] Nenhum título grande divide a linha com ações; em 320 dp e fonte 200%, "Biblioteca" fica inteiro numa linha e o avatar inteiro na tela.
- [ ] Todo componente compartilhado tocável tem alvo ≥ 48 × 48 dp e nenhum contêiner com texto corta em fonte 200%.
- [ ] Um helper de teste roda qualquer widget na matriz de tamanhos × escalas × temas, para as próximas etapas reutilizarem.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Localização e plural "1 música" | Feature `l10n` (#12), logo depois desta |
| Matriz de tamanho/escala nas telas | Etapa 5 (resto da #8 + #14); aqui só scaffold e componentes |
| Reorganizar filtros, contagem e linhas da Biblioteca | Redesenho #14 |
| Título da Sala do Mestre (`_RoomTitle` no topo) | Tela refeita na #14 |
| Barra inferior | #9 (etapa 4) |
| Toast no alto nas telas de ensaio | #14 |
| "Reduzir movimento" no `SegmentedControl` | Achado de severidade 1; fica registrado na #8 para a etapa 5 |
| Trocar `MuteSoloToggle` por Ouvir/Mudo | #4; aqui ele só ganha 48 dp |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Rodapé com teclado aberto | Sobe com o teclado, fica logo acima dele | Ação continua a um toque; padrão do Flutter | y (usuário, 2026-12-21) |
| Como o scaffold reage ao teclado | `Scaffold` com `resizeToAvoidBottomInset` no lugar de `Material` | Comportamento padrão e testável com `viewInsets`; as telas com campo já têm corpo rolável | y (issue #2) |
| Folhas inferiores com campo | Sem mudança | As 4 folhas com campo já usam `isScrollControlled` + `viewInsets` | y (verificado no código) |
| Teto da fonte do título | Título do scaffold limitado a 44 px (`titlePage` 32 × 1,375) com `MediaQuery.withClampedTextScaling`, só nesse widget | UI_GUIDELINES §2.1 permite teto em token ≥ 28; a prévia aprovada usa ~44 px em 200% | y (comentário da #8) |
| Largura máxima a partir de 600 dp | Conteúdo, topo e rodapé centralizados com largura máxima de 600 dp (novo token `maxContentWidth`) | UI_GUIDELINES §2.1 pede largura máxima; 600 é o limite do celular compacto | n (padrão do agente) |
| Componentes cobertos pelo alvo de 48 dp | `NavPill`, `PrimaryButton`, `SecondaryButton`, `TonalButton`, `SegmentedControl`, `SearchField`, `MuteSoloToggle` | Lista do `ui-reviewer` na #8 mais os componentes com `_height = 44`. `StatusPill` e `RoomPersonRow` não são tocáveis (as ações do `RoomPersonRow` são `TonalButton`s); o `StatusPill` continua no LAY-12 | y (issue #8; ajustado na Tasks e na iteração 1 do Verifier) |
| `VoicePartBadge` | Escala com a fonte do sistema em vez de 22 dp fixos; não é tocável | Achado de severidade 3 na #8 | y (issue #8) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Teclado não cobre o que estou digitando (#2) ⭐ MVP

**User Story**: Como regente ajustando atrasos ou cortes, quero ver o campo enquanto digito, para não digitar às cegas.

**Why P1**: Hoje o campo fica atrás do teclado em Alinhar entradas e no Studio; é um bug de uso diário.

**Acceptance Criteria**:

1. WHEN o teclado abre numa tela montada com `CantaeScaffold` THEN o scaffold SHALL posicionar o conteúdo e o rodapé inteiramente acima do teclado (borda de baixo do rodapé ≤ altura da tela − altura do teclado). <!-- LAY-01 -->
2. WHEN um campo dentro do conteúdo rolável recebe foco com o teclado aberto THEN o campo SHALL ficar inteiro na área visível entre o topo e o rodapé. <!-- LAY-02 -->
3. WHILE o teclado está aberto o scaffold SHALL manter o rodapé visível logo acima do teclado. <!-- LAY-03 -->
4. WHEN o teclado fecha THEN o scaffold SHALL voltar o rodapé à posição acima da área segura de baixo. <!-- LAY-04 -->

**Independent Test**: Teste de widget com `viewInsets` simulado em Alinhar entradas: focar o campo "Testar trecho" e conferir que ele e "Salvar atrasos" ficam acima do teclado.

---

### P1: Título sozinho na linha dele (#8) ⭐ MVP

**User Story**: Como cantor com fonte grande no celular, quero ler o título inteiro e alcançar os botões do topo, sem nada cortado.

**Why P1**: Hoje "Biblioteca" quebra no meio da palavra e o avatar sai da tela.

**Acceptance Criteria**:

1. The `CantaeScaffold` SHALL oferecer um slot `title` desenhado numa linha própria, abaixo da linha do topo, com a largura toda do conteúdo. <!-- LAY-05 -->
2. The `CantaeScaffold` SHALL desenhar o `title` em `titlePage` com tamanho de fonte efetivo ≤ 44 px em qualquer escala do sistema. <!-- LAY-06 -->
3. WHEN a Biblioteca é desenhada em 320 × 640 com fonte 2.0 THEN a tela SHALL mostrar "Biblioteca" numa única linha. <!-- LAY-07 -->
4. WHEN a Biblioteca é desenhada em 320 × 640 com fonte 2.0 THEN a tela SHALL mostrar "Importar" e o avatar inteiros dentro da largura da tela. <!-- LAY-08 -->
5. WHILE a largura disponível é ≥ 600 dp o scaffold SHALL centralizar topo, título, conteúdo e rodapé com largura máxima de `maxContentWidth` (600 dp). <!-- LAY-09 -->

**Independent Test**: Teste de widget da Biblioteca em 320 × 640, escala 2.0: título com uma linha, sem overflow, avatar dentro da tela.

---

### P1: Alvos de 48 dp e componentes que crescem com a fonte (#8) ⭐ MVP

**User Story**: Como cantor segurando o celular com uma mão no ensaio, quero acertar os botões de primeira, também com fonte grande.

**Why P1**: As regras novas pedem 48 dp; abaixo disso o toque erra, e altura fixa corta texto em 200%.

**Acceptance Criteria**:

1. The token `CantaeSpacing.minTouchTarget` SHALL valer 48, e o `DESIGN_SYSTEM.md` SHALL registrar 48. <!-- LAY-10 -->
2. The componentes tocáveis `NavPill`, `PrimaryButton`, `SecondaryButton`, `TonalButton`, cada segmento do `SegmentedControl`, `SearchField` e `MuteSoloToggle` SHALL ter área de toque ≥ 48 × 48 dp (`androidTapTarget` e `iOSTapTarget` passam). <!-- LAY-11 -->
3. WHEN esses componentes e o `VoicePartBadge` são desenhados com fonte 2.0 em 320 dp THEN eles SHALL crescer em altura para caber o texto, sem overflow e sem texto cortado. <!-- LAY-12 -->
4. WHEN o `VoicePartBadge` é desenhado com fonte 2.0 THEN a letra do naipe SHALL ficar inteira dentro do selo. <!-- LAY-13 -->

**Independent Test**: Teste de catálogo com todos os componentes da lista na matriz; `meetsGuideline` e nenhum overflow.

---

### P2: Matriz de verificação reutilizável

**User Story**: Como quem implementa as próximas etapas, quero um único helper que roda um widget em todos os tamanhos, escalas e temas, para não reescrever esse teste em cada tela.

**Why P2**: As etapas 4 e 5 dependem dele; esta etapa só precisa dele para scaffold e componentes.

**Acceptance Criteria**:

1. The helper de teste SHALL desenhar o widget em 320 × 640, 360 × 640, 390 × 844 e 600 × 960, nas escalas 1.0, 1.3 e 2.0, nos temas claro e escuro (24 combinações). <!-- LAY-14 -->
2. IF alguma combinação gera exceção de layout (overflow) THEN o helper SHALL falhar indicando tamanho, escala e tema. <!-- LAY-15 -->
3. The helper SHALL conferir `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget` e `textContrast` em cada combinação. <!-- LAY-16 -->
4. The `CantaeScaffold` (com topo, título, conteúdo e rodapé) e os componentes do LAY-11 SHALL passar na matriz. <!-- LAY-17 -->

**Independent Test**: Introduzir um `SizedBox` largo demais num widget de prova e ver o helper falhar com a combinação no nome.

---

## Edge Cases

- WHEN não há `title` THEN o scaffold SHALL desenhar só a linha do topo, como hoje. <!-- LAY-18 -->
- WHEN não há rodapé e o teclado abre THEN o scaffold SHALL encolher só o conteúdo até a borda do teclado. <!-- LAY-19 -->
- IF a escala do sistema é menor que 1.0 THEN o título SHALL seguir a escala, sem piso. <!-- LAY-20 -->

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| LAY-01 | P1: Teclado | T1–T11 | Implementing |
| LAY-02 | P1: Teclado | T1–T11 | Implementing |
| LAY-03 | P1: Teclado | T1–T11 | Implementing |
| LAY-04 | P1: Teclado | T1–T11 | Implementing |
| LAY-05 | P1: Título | T1–T11 | Implementing |
| LAY-06 | P1: Título | T1–T11 | Implementing |
| LAY-07 | P1: Título | T1–T11 | Implementing |
| LAY-08 | P1: Título | T1–T11 | Implementing |
| LAY-09 | P1: Título | T1–T11 | Implementing |
| LAY-10 | P1: Alvos 48 dp | T1–T11 | Implementing |
| LAY-11 | P1: Alvos 48 dp | T1–T11 | Implementing |
| LAY-12 | P1: Alvos 48 dp | T1–T11 | Implementing |
| LAY-13 | P1: Alvos 48 dp | T1–T11 | Implementing |
| LAY-14 | P2: Matriz | T1–T11 | Implementing |
| LAY-15 | P2: Matriz | T1–T11 | Implementing |
| LAY-16 | P2: Matriz | T1–T11 | Implementing |
| LAY-17 | P2: Matriz | T1–T11 | Implementing |
| LAY-18 | Edge | T1–T11 | Implementing |
| LAY-19 | Edge | T1–T11 | Implementing |
| LAY-20 | Edge | T1–T11 | Implementing |

**Coverage:** 20 total, 20 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Suíte completa e `flutter analyze` limpos.
- [ ] `ui-reviewer` na Biblioteca sem achado de severidade 3 ou 4 sobre topo, título ou alvos.
- [ ] Docs atualizadas: `COMPONENTS.md` (CantaeScaffold e componentes), `DESIGN_SYSTEM.md` (48 dp, `maxContentWidth`, teto do título).
