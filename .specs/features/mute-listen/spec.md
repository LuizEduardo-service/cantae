# Mute Listen Specification

Etapa 6 da épica #16. Cobre a #4 (trocar M/S por um botão Mudo/Ouvir no Alinhar entradas). Visual aprovado no comentário da #4 (protótipo "Alinhar entradas — proposta").

## Problem Statement

No Alinhar entradas cada faixa tem dois botões de uma letra: "M" (mudo) e "S" (solo), via `MuteSoloToggle` (`track_align_row.dart`). A letra "M" não diz que é mudo, e o solo é redundante: desligando o som das outras faixas a pessoa já escolhe o que ouvir no loop. A instrução da tela ainda fala em "mudo, solo e loop".

## Goals

- [ ] Um único botão por faixa, com ícone e texto ("Ouvir" / "Mudo"), que liga e desliga o som da faixa no teste.
- [ ] Sem solo no alinhamento (estado, ação e borda de destaque).
- [ ] Instrução da tela no texto aprovado.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| M/S do mixer da sala (`MixTrackRow`) | A #4 é só do Alinhar entradas; `MuteSoloToggle` continua lá |
| Solo no motor de áudio (`setTrackSolo`) | Usado por outras telas; o alinhamento só deixa de chamar |
| Guardar quais faixas estavam mudas | Mudo continua estado de teste, nunca salvo (spec do alinhamento) |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Visual do botão | Ouvir: alto-falante + "Ouvir", fundo `accentSoft`, texto `onAccentSoft`. Mudo: alto-falante cortado + "Mudo", fundo `fillSecondary`, texto `text2` | Visual aprovado | y (comentário da #4) |
| Altura | `minTouchTarget` (48 dp), igual ao campo de atraso | AGENTS.md §3 pede ≥ 48; o protótipo usava 44 | y (AGENTS.md) |
| Largura | Fixa, a do rótulo mais largo ("Ouvir"/"Mudo") na escala de fonte atual | Trocar o estado não pode empurrar o resto da linha | y (regra de feedback sem salto) |
| Semântica | Switch "Som de {naipe}", marcado quando está ouvindo | Visual aprovado | y (comentário da #4) |
| Faixa muda | Nome em `text2` e onda a 25%; o tempo continua com contraste normal (ALT-10) | Visual aprovado | y (comentário da #4) |
| Sem espaço na linha do nome | Atraso e botão descem juntos para uma segunda linha, alinhados à direita; se não couberem lado a lado, o botão vai para baixo do atraso | Amplia a regra atual do atraso (TCF-19, TCF-26) para o botão | y (decisão de implementação, sem efeito visual na largura comum) |
| Componente | Novo `ListenToggle` em `widgets/`, com teste e entrada em COMPONENTS.md | AGENTS.md §5: componente que falta vira reutilizável | y (AGENTS.md) |
| Instrução | "Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste." | Visual aprovado | y (comentário da #4) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Um botão de som por faixa ⭐ MVP

**User Story**: Como quem alinha as faixas, quero ligar e desligar o som de cada faixa com um botão que diz o que faz, para ouvir no loop só o que me interessa.

**Why P1**: É o pedido da issue.

**Acceptance Criteria**:

1. The `TrackAlignRow` SHALL mostrar um único botão de som por faixa e SHALL NOT mostrar os botões "M" e "S". <!-- LST-01 -->
2. WHEN a faixa está ouvindo THEN o botão SHALL mostrar o ícone de alto-falante e "Ouvir", com fundo `accentSoft` e texto `onAccentSoft`. <!-- LST-02 -->
3. WHEN a faixa está muda THEN o botão SHALL mostrar o ícone de alto-falante cortado e "Mudo", com fundo `fillSecondary` e texto `text2`. <!-- LST-03 -->
4. WHEN a pessoa toca o botão THEN a linha SHALL pedir o estado oposto (`onMuteChanged(!muted)`) num só toque. <!-- LST-04 -->
5. The botão SHALL ter altura de pelo menos `minTouchTarget` e a mesma largura nos dois estados. <!-- LST-05 -->
6. The botão SHALL ser um switch para o leitor de tela, com rótulo "Som de {naipe}" e marcado quando está ouvindo. <!-- LST-06 -->
7. WHEN a faixa está muda THEN o nome SHALL ficar em `text2` e a onda a 25%; ouvindo, o nome fica em `text`. <!-- LST-07 -->
8. WHEN a linha do nome não comporta atraso e botão THEN os dois SHALL descer para baixo do nome, alinhados à direita, sem estouro de layout em 320 e 390 dp com fonte a 100%, 130% e 200%. <!-- LST-08 -->

**Independent Test**: Abrir Alinhar entradas, tocar "Ouvir" do Tenor: vira "Mudo", o nome do Tenor fica cinza, a onda apaga e o Tenor não soa no loop.

---

### P1: Sem solo no alinhamento ⭐ MVP

**User Story**: Como quem alinha as faixas, quero um só jeito de escolher o que ouvir, para não ter dois controles que se confundem.

**Why P1**: Parte do pedido da issue.

**Acceptance Criteria**:

1. The `TrackAlignNotifier` SHALL NOT ter estado nem ação de solo e SHALL NOT chamar `setTrackSolo` no motor. <!-- LST-09 -->
2. The card da linha SHALL ter sempre a mesma borda (`divider`, 1 dp), sem destaque de solo. <!-- LST-10 -->
3. WHEN a pessoa toca o botão de som THEN o notifier SHALL chamar `setTrackMuted` no motor só para aquela faixa e o estado de mudo das outras SHALL ficar igual. <!-- LST-11 -->

**Independent Test**: Silenciar Soprano e Contralto e tocar o loop: só as outras faixas soam; nenhuma chamada de solo chega ao motor.

---

### P2: Instrução da tela

**User Story**: Como quem abre o Alinhar entradas, quero uma instrução que descreva os controles que vejo.

**Why P2**: Texto atual cita solo, que deixa de existir.

**Acceptance Criteria**:

1. The tela SHALL mostrar a instrução "Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste." <!-- LST-12 -->

**Independent Test**: Abrir a tela e ler a instrução abaixo do título.

---

## Edge Cases

- WHEN todas as faixas estão mudas e o teste toca THEN o loop SHALL continuar rodando em silêncio (posição e agulha andam), sem aviso.
- WHEN o estado muda THEN o botão SHALL manter a largura, sem empurrar o atraso.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| LST-01 | P1: Um botão de som por faixa | Tasks (T2) | Implemented |
| LST-02 | P1: Um botão de som por faixa | Tasks (T1) | Implemented |
| LST-03 | P1: Um botão de som por faixa | Tasks (T1) | Implemented |
| LST-04 | P1: Um botão de som por faixa | Tasks (T2) | Implemented |
| LST-05 | P1: Um botão de som por faixa | Tasks (T1) | Implemented |
| LST-06 | P1: Um botão de som por faixa | Tasks (T1) | Implemented |
| LST-07 | P1: Um botão de som por faixa | Tasks (T2) | Implemented |
| LST-08 | P1: Um botão de som por faixa | Tasks (T2) | Implemented |
| LST-09 | P1: Sem solo no alinhamento | Tasks (T3) | Implemented |
| LST-10 | P1: Sem solo no alinhamento | Tasks (T2) | Implemented |
| LST-11 | P1: Sem solo no alinhamento | Tasks (T3) | Implemented |
| LST-12 | P2: Instrução da tela | Tasks (T4) | Implemented |

**Coverage:** 12 total, 12 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Cada faixa tem um único botão "Ouvir"/"Mudo" que funciona em um toque.
- [ ] Nada de solo resta no alinhamento.
- [ ] UI_SPEC §6.5 e COMPONENTS (`ListenToggle`, `TrackAlignRow`) atualizados.
