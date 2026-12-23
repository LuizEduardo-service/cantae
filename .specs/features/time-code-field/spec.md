# TimeCodeField Specification

Etapa 6 da épica #16. Cobre a #7 (campo de tempo com máscara e teclado numérico). Depende da #1 (`d4210be`, já no `develop`).

## Problem Statement

Os três campos de tempo do app são `TextField` soltos, sem máscara: ao corrigir um valor é preciso apagar e redigitar `:` e `.`, e o teclado que abre é o de letras. São eles:
- Studio: `_TimeField` em `segment_row.dart:240`.
- Alinhar entradas: o atraso em `track_align_row.dart:167`.
- Alinhar entradas, "Testar trecho": `_LoopField` em `track_align_screen.dart:331`.

Os formatos divergem: o Studio usa `mm:ss.s` (`TimeCode`) e o alinhamento usa `m:ss.s` (`TrackAlignDuration`). O atraso também não parece editável: é texto sem caixa nem rótulo (comentário da #7, protótipo aprovado).

## Goals

- [ ] Um componente compartilhado `TimeCodeField` nos três lugares, com teclado numérico e máscara `mm:ss.s` que se mantém sozinha.
- [ ] Os três campos enviam o valor só ao confirmar ou ao sair do campo, inclusive tocando fora dele.
- [ ] Um único formato de exibição e leitura (`TimeCode`) nos três campos.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Trocar M/S por Mudo/Ouvir no alinhamento | É a #4 |
| Posição e duração da música no alinhamento | É a #3 |
| Formato `m:ss.s` da barra de progresso, do editor de letra e da linha de letra (`TrackAlignDuration.format`) | São exibições, não campos; a #7 só trata campos (decisão do usuário, 2026-12-23) |
| Teclado cobrindo os campos | Tratado pelo layout-base (#2) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Quando enviar | Ao confirmar no teclado ou ao sair do campo, nos três campos | A máscara gera valores válidos a cada tecla; enviar a cada tecla faria a onda e o trecho pularem | y (usuário, 2026-12-23) |
| Segundos de 60 a 99 | Ficam como digitados; ao enviar são "tempo inválido": a mensagem aparece nos três campos; Atraso e Testar trecho voltam ao valor anterior (revisão de UI, 2026-12-23) | Comportamento previsível que já existe | y (usuário, 2026-12-23) |
| Formato | `mm:ss.s` nos três campos; a leitura aceita minutos com 1 ou 2 dígitos | Pedido da #7 | y (usuário, 2026-12-23) |
| Visual | Variante `pill` (Início/Fim do Studio, como hoje) e `compact` (Atraso e Testar trecho: caixa `fillSecondary`, borda 1 dp, raio `radiusMd`, altura mínima 44 dp, rótulo pequeno acima do número) | Comentário da #7 e protótipo aprovado; Testar trecho segue o Atraso | y (usuário, 2026-12-23) |
| Tocar fora | O campo perde o foco (e envia) ao toque fora dele | No celular o Flutter não tira o foco ao toque fora (`EditableText.onTapOutside`, api.flutter.dev); o teclado numérico do iOS não tem tecla de confirmar | y (docs Flutter, Context7) |
| Dígitos além de 5 | Cronômetro: o novo dígito entra à direita e o mais antigo sai pela esquerda; máximo `99:59.9` | Comportamento de cronômetro pedido na #7 | y (issue #7) |
| Início depois do Fim em Testar trecho | O Fim anda junto, mesmo tamanho de trecho, limitado ao fim da música; Fim além da música vira o fim da música | Antes a tela recusava em silêncio e prendia quem digita na ordem de leitura (ui-reviewer, sev. 3) | y (usuário, 2026-12-23) |
| Rótulo do Atraso | Visível "Atraso"; leitor de tela "Atraso de {naipe}" | Várias linhas com o mesmo rótulo ficariam ambíguas no leitor | y (AGENTS.md §3, semântica) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Campo com máscara e teclado numérico ⭐ MVP

**User Story**: Como quem corta ou alinha faixas, quero digitar só números e ver o tempo formado sozinho, para corrigir um tempo sem brigar com `:` e `.`.

**Why P1**: É o problema da issue.

**Acceptance Criteria**:

1. The `TimeCodeField` SHALL abrir o teclado numérico (`TextInputType.number`) e aceitar só dígitos. <!-- TCF-01 -->
2. WHEN o campo recebe foco THEN ele SHALL selecionar todo o texto. <!-- TCF-02 -->
3. WHEN o texto todo está selecionado e a pessoa digita `1`,`5`,`2`,`3`,`5` THEN o campo SHALL mostrar `00:00.1`, `00:01.5`, `00:15.2`, `01:52.3`, `15:23.5`, nessa ordem. <!-- TCF-03 -->
4. WHEN a pessoa apaga um caractere THEN o campo SHALL remover o último dígito e manter a máscara (`15:23.5` → `01:52.3`). <!-- TCF-04 -->
5. WHEN o campo já tem 5 dígitos e a pessoa digita outro THEN o dígito mais antigo SHALL sair pela esquerda (`15:23.5` + `6` → `52:35.6`). <!-- TCF-05 -->
6. WHEN a pessoa digita ou cola algo com qualquer caractere que não é dígito, `:` ou `.` THEN a edição inteira SHALL ser recusada e o texto SHALL ficar como estava (`1a2` colado sobre `00:01.5` → `00:01.5`). <!-- TCF-06 -->
7. The `TimeCodeField` SHALL mostrar o número em Geist Mono, ter área de toque de pelo menos 44 dp de altura e ser lido pelo leitor de tela como campo de texto com o rótulo dado. <!-- TCF-07 -->

**Independent Test**: Teste de widget do `TimeCodeField` digitando a sequência da issue.

---

### P1: Envio ao confirmar ou sair ⭐ MVP

**User Story**: Como quem corta ou alinha faixas, quero que o valor só valha quando eu terminar de digitar, para a onda e o trecho não pularem a cada dígito.

**Why P1**: Sem isso a máscara gera valores intermediários.

**Acceptance Criteria**:

1. WHEN a pessoa confirma no teclado ou o campo perde o foco THEN o `TimeCodeField` SHALL enviar o texto uma vez; enquanto digita, SHALL não enviar nada. <!-- TCF-08 -->
2. WHEN o campo está em foco e a pessoa toca fora dele THEN o campo SHALL perder o foco (e assim enviar). <!-- TCF-09 -->
3. WHEN o texto é o mesmo valor atual e o campo não está inválido THEN o campo SHALL não enviar. <!-- TCF-10 -->
4. WHEN o valor é recusado THEN o mesmo texto SHALL poder ser enviado de novo (regra da #1, mantida). <!-- TCF-11 -->
5. WHEN o valor muda por fora (arraste da alça, Fim empurrado) e o campo não está em foco, ou está em foco sem nada digitado, THEN o campo SHALL mostrar o novo valor; em foco, selecionado, e sair sem digitar SHALL não enviar nada. <!-- TCF-12 -->

**Independent Test**: Teste de widget contando envios ao digitar, confirmar, sair e tocar fora.

---

### P1: Um formato só ⭐ MVP

**User Story**: Como quem usa o Studio e o alinhamento, quero ver o tempo do mesmo jeito nos dois, para não estranhar.

**Why P1**: Pedido da issue; sem ele o componente teria dois formatos.

**Acceptance Criteria**:

1. The `TimeCode.parse` SHALL aceitar minutos com 1 ou 2 dígitos (`1:05.4` e `01:05.4` → 65 400 ms) e SHALL recusar segundos acima de 59 com `time.format`. <!-- TCF-13 -->
2. The três campos SHALL exibir o valor com `TimeCode.format` (`mm:ss.s`). <!-- TCF-14 -->

**Independent Test**: Teste do `TimeCode` e dos três campos exibindo `00:01.5` para 1 500 ms.

---

### P1: Uso nos três lugares ⭐ MVP

**User Story**: Como quem corta ou alinha faixas, quero o mesmo campo em toda parte.

**Why P1**: É o objetivo do componente compartilhado.

**Acceptance Criteria**:

1. The `SegmentRow` SHALL usar o `TimeCodeField` na variante `pill` para Início e Fim; valor recusado mostra "Tempo inválido." abaixo do campo (STU-17 mantido). <!-- TCF-15 -->
2. The `TrackAlignRow` SHALL usar o `TimeCodeField` na variante `compact` para o atraso, com rótulo visível "Atraso" e leitor de tela "Atraso de {naipe}"; um valor válido enviado SHALL chamar `onOffsetChanged` uma vez. <!-- TCF-16 -->
3. The "Testar trecho" SHALL usar o `TimeCodeField` na variante `compact` para Início e Fim; um valor válido enviado SHALL chamar `setLoopStart`/`setLoopEnd` uma vez. <!-- TCF-17 -->
4. WHEN um valor inválido é enviado no Atraso ou em Testar trecho, ou a tela o recusa, THEN o campo SHALL voltar ao valor anterior e SHALL mostrar "Tempo inválido." abaixo dele até a próxima edição. <!-- TCF-18 -->
6. WHEN o Início enviado em Testar trecho fica no Fim ou depois dele THEN o Fim SHALL andar junto, mantendo o tamanho do trecho, limitado ao fim da música (decisão do usuário, 2026-12-23). <!-- TCF-22 -->
7. WHEN o Fim enviado em Testar trecho passa do fim da música THEN ele SHALL virar o fim da música. <!-- TCF-23 -->
8. WHEN a pessoa usa o voltar do sistema com um campo de tempo em edição THEN o valor digitado SHALL ser enviado antes, e a tela SHALL pedir confirmação se houver alteração não salva. <!-- TCF-25 -->
9. WHILE a largura não deixa o nome do naipe inteiro numa linha ao lado do Atraso THEN o Atraso SHALL ficar abaixo do nome (o nome não quebra no meio da palavra em 360 dp). <!-- TCF-26 -->
10. The borda do `compact` SHALL ter contraste de pelo menos 3:1 com o `surface` nos dois temas (WCAG 1.4.11). <!-- TCF-27 -->
5. The telas Studio e Alinhar entradas SHALL passar na matriz de layout (`expectLayoutMatrix`: 320/360/390/600 dp, fonte 1.0/1.3/2.0, dois temas) com os novos campos. <!-- TCF-19 -->

**Independent Test**: Testes de widget de `SegmentRow`, `TrackAlignRow` e da tela de alinhamento.

---

## Edge Cases

- WHEN o campo está vazio (tudo apagado) THEN ele SHALL mostrar `00:00.0`. <!-- TCF-20 -->
- WHEN o campo está em foco com o cursor no meio do número e a pessoa digita THEN o dígito SHALL entrar pela direita, como num cronômetro (`00:15.2` + `9` → `01:52.9`); apagar SHALL tirar o último dígito. <!-- TCF-24 -->
- WHEN o valor vindo de fora passa de 99:59.9 (fonte de mais de 100 min) THEN o campo SHALL mostrar o que `TimeCode.format` devolve, sem cortar. <!-- TCF-21 -->

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| TCF-01 | P1: Máscara | T2 | Done |
| TCF-02 | P1: Máscara | T2 | Done |
| TCF-03 | P1: Máscara | T2 | Done |
| TCF-04 | P1: Máscara | T2 | Done |
| TCF-05 | P1: Máscara | T2 | Done |
| TCF-06 | P1: Máscara | T2, T7 | Done |
| TCF-07 | P1: Máscara | T2 | Done |
| TCF-08 | P1: Envio | T2 | Done |
| TCF-09 | P1: Envio | T2 | Done |
| TCF-10 | P1: Envio | T2 | Done |
| TCF-11 | P1: Envio | T2 | Done |
| TCF-12 | P1: Envio | T2, T16 | Done |
| TCF-13 | P1: Formato | T1 | Done |
| TCF-14 | P1: Formato | T3–T5 | Done |
| TCF-15 | P1: Uso | T3 | Done |
| TCF-16 | P1: Uso | T4 | Done |
| TCF-17 | P1: Uso | T5 | Done |
| TCF-18 | P1: Uso | T4, T5, T11, T14 | Done |
| TCF-19 | P1: Uso | T6 | Done |
| TCF-20 | Edge | T2 | Done |
| TCF-21 | Edge | T2 | Done |
| TCF-22 | P1: Uso | T12 | Done |
| TCF-23 | P1: Uso | T12 | Done |
| TCF-24 | Edge | T7 | Done |
| TCF-25 | P1: Uso | T10 | Done |
| TCF-26 | P1: Uso | T8 | Done |
| TCF-27 | P1: Uso | T9 | Done |

**Coverage:** 27 total, 27 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Digitar `15235` num campo com o texto selecionado dá `15:23.5` sem tocar em `:` ou `.`.
- [ ] Suíte completa, `flutter analyze` e matriz de layout verdes.
- [ ] `COMPONENTS.md` descreve o `TimeCodeField`; `UI_SPEC.md` (Studio e Alinhamento) cita a máscara e o envio ao sair.
