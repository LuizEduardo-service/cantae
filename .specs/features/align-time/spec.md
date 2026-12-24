# Align Time Specification

Etapa 6 da épica #16. Cobre a #3 (posição e duração da música no Alinhar entradas). Visual aprovado no comentário da #3 (protótipo "Alinhar entradas — proposta").

## Problem Statement

Na tela Alinhar entradas não aparece tempo nenhum: quem ajusta o atraso de um naipe não sabe em que ponto da música o teste está, nem quando cada faixa entra. O `TrackAlignNotifier` já assina `_engine.positionMs` durante o teste em loop, mas só para voltar ao Início; a posição não chega à tela. A onda de cada faixa é decorativa e se desloca por uma escala fixa (6 px por segundo, até 48 px) que não tem relação com o trecho testado.

## Goals

- [ ] Cada faixa mostra a própria posição e a própria duração (`0:03.9 / 3:13.8`), já descontado o atraso, e avisa quando ainda não entrou.
- [ ] A onda de cada faixa representa o trecho testado, com uma agulha que corre durante o teste.
- [ ] A cada atualização de posição, só o tempo e a agulha se redesenham.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Trocar M/S por Mudo/Ouvir | É a #4 (o protótipo já mostra, mas fica para lá) |
| Onda real decodificada do áudio | Continua estilizada (spec do alinhamento, Out of Scope) |
| Painel geral "Tocando agora" | Descartado no visual aprovado |
| Tocar ou arrastar a onda para mudar a posição | Não pedido |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Posição de cada faixa | `max(0, posição da timeline − atraso da faixa)`, limitada à duração da faixa | Visual aprovado na #3 | y (comentário da #3) |
| Duração de cada faixa | Duração do arquivo da faixa, lida pelo motor de áudio (novo `trackDurationMs(trackId)`); desconhecida, mostra só a posição | O protótipo mostra durações diferentes por faixa (3:15.0, 3:14.2, 3:13.8); a duração da música inteira já inclui atrasos | y (usuário, 2026-12-23) |
| Fora do teste | Posição = Início do trecho; agulha no começo da onda. Ao parar, volta para o Início | Mostra de onde o próximo teste vai partir | y (usuário, 2026-12-23) |
| Onda | Ocupa o trecho Início–Fim; as barras começam onde a faixa entra dentro do trecho (`(atraso − Início) / (Fim − Início)`, entre 0 e 1). Substitui o deslocamento fixo de 6 px/s | A agulha e o "entra em" precisam bater com a onda | y (usuário, 2026-12-23) |
| Parte tocada | Barras antes da agulha em `accent`, depois em `text3` (≥ 3:1 com `surface` nos dois temas; `accentTrack` dava 1,5:1, ui-reviewer) | Visual aprovado | y (comentário da #3) |
| Faixa muda | Só a onda e a agulha ficam esmaecidas (25%, como hoje); o tempo fica com contraste normal | Visual aprovado | y (comentário da #3) |
| Formato | `m:ss.s` (`TrackAlignDuration.format`), Geist Mono | Exibições usam `m:ss.s`; campos usam `TimeCode` (TCF-14) | y (decisão da #7) |
| Leitor de tela | Um rótulo por faixa, "Tempo de Tenor: 0:03.9 de 3:13.8" (ou "entra em 0:00.8"), sem região viva | Anunciar a cada tick seria ruído contínuo | y (usuário, 2026-12-23) |
| Atualização por tick | A posição fica fora do `TrackAlignState`, num `ValueListenable<int>` do notifier (padrão de `MasterRoomNotifier.position`) | Pedido da #3: redesenhar só o tempo e a agulha (`flutter-widget-performance`) | y (issue #3) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Tempo de cada faixa ⭐ MVP

**User Story**: Como quem alinha as faixas, quero ver em que ponto cada faixa está durante o teste, para saber quando cada naipe entra e acertar o atraso.

**Why P1**: É o pedido da issue.

**Acceptance Criteria**:

1. WHEN o teste está tocando e o motor informa a posição `P` THEN cada `TrackAlignRow` SHALL mostrar `posição / duração` em Geist Mono, com posição = `max(0, P − atraso da faixa)` no formato `m:ss.s`. <!-- ALT-01 -->
2. WHEN `P` é 5100 e as faixas têm atraso 0 e 1200 THEN elas SHALL mostrar `0:05.1` e `0:03.9`. <!-- ALT-02 -->
3. WHEN `P` é menor que o atraso da faixa THEN a linha SHALL mostrar `0:00.0` e "entra em {atraso − P}" (ex.: atraso 1200, `P` 400 → "entra em 0:00.8"). <!-- ALT-03 -->
4. WHEN `P` é maior ou igual ao atraso THEN a linha SHALL NOT mostrar "entra em". <!-- ALT-04 -->
5. The duração SHALL ser a duração do arquivo daquela faixa informada pelo motor; WHEN o motor não a conhece THEN a linha SHALL mostrar só a posição. <!-- ALT-05 -->
6. WHEN `P − atraso` passa da duração da faixa THEN a posição SHALL parar na duração. <!-- ALT-06 -->
7. WHEN não há teste tocando THEN cada linha SHALL calcular a posição com `P` = Início do trecho. <!-- ALT-07 -->
8. WHEN o teste para THEN as linhas SHALL voltar a mostrar a posição do Início. <!-- ALT-08 -->
9. WHEN o atraso de uma faixa ou o Início muda THEN a posição e o "entra em" daquela linha SHALL refletir o novo valor sem precisar de novo tick. <!-- ALT-09 -->
10. WHEN a faixa está muda THEN o texto do tempo SHALL ficar com opacidade total (só a onda e a agulha esmaecem). <!-- ALT-10 -->
11. The tempo de cada linha SHALL ter um rótulo de leitor de tela "Tempo de {naipe}: {posição} de {duração}", ou "Tempo de {naipe}: entra em {tempo}" antes de entrar, e SHALL NOT ser região viva. <!-- ALT-11 -->

**Independent Test**: Abrir Alinhar entradas com Soprano (atraso 0) e Tenor (atraso 1,2 s), tocar "Ouvir em loop" e ver Soprano em `0:05.1` enquanto Tenor mostra `0:03.9`; no começo do trecho, Tenor mostra "entra em".

---

### P1: Onda do trecho com agulha ⭐ MVP

**User Story**: Como quem alinha as faixas, quero ver na onda onde o teste está e onde cada faixa começa, para comparar as entradas de relance.

**Why P1**: Faz parte do visual aprovado; sem ela, a onda deslocada por uma escala fixa contradiz o tempo mostrado.

**Acceptance Criteria**:

1. The onda de cada linha SHALL representar o trecho Início–Fim: a agulha fica em `(P − Início) / (Fim − Início)` da largura, entre 0 e 1. <!-- ALT-12 -->
2. The barras SHALL começar em `(atraso − Início) / (Fim − Início)` da largura, entre 0 e 1; antes disso a onda fica vazia. <!-- ALT-13 -->
3. The barras antes da agulha SHALL usar `accent`, e as depois, `text3`, nos dois temas. <!-- ALT-14 -->
4. WHEN a faixa está muda THEN a onda e a agulha SHALL ficar com opacidade 25%. <!-- ALT-15 -->
5. WHEN Início, Fim ou o atraso mudam THEN a onda SHALL redesenhar as barras na nova posição. <!-- ALT-16 -->
6. The legenda "Testar trecho" SHALL ganhar o complemento "as ondas acima mostram este trecho". <!-- ALT-17 -->

**Independent Test**: Com trecho 0:00.0–0:15.0 e Tenor com atraso 0:01.2, as barras do Tenor começam em 8% da largura; durante o teste a agulha anda e as barras atrás dela ficam verdes.

---

### P1: Só o tempo redesenha ⭐ MVP

**User Story**: Como quem ensaia num celular simples, quero que a tela não trave durante o teste, para ouvir o loop sem engasgos.

**Why P1**: Pedido explícito da #3 (`flutter-widget-performance`).

**Acceptance Criteria**:

1. WHEN o motor informa uma nova posição THEN o `TrackAlignState` SHALL NOT mudar (a posição sai por um `ValueListenable<int>` do notifier). <!-- ALT-18 -->
2. WHEN o motor informa uma nova posição THEN só o texto do tempo e a onda de cada linha SHALL ser reconstruídos; o cabeçalho da linha (selo, nome, atraso, M/S) SHALL NOT. <!-- ALT-19 -->
3. WHEN a tela é fechada THEN a escuta da posição SHALL ser cancelada e o `ValueListenable` descartado. <!-- ALT-20 -->

**Independent Test**: Contar reconstruções do cabeçalho de uma linha durante 10 ticks: continua em 1.

---

## Edge Cases

- WHEN o trecho testado volta ao Início no fim do loop THEN a agulha e o tempo SHALL voltar junto (posição vem do motor).
- WHEN o atraso é maior ou igual ao Fim THEN a onda SHALL ficar vazia e o "entra em" SHALL continuar contando.
- WHEN a fonte do sistema está em 200% ou a tela tem 320 dp THEN o tempo e o "entra em" SHALL caber sem cortar (quebram em duas linhas se preciso).
- WHEN a música não carrega a duração (motor devolve `null`) THEN nada quebra: só a posição aparece.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| ALT-01 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-02 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-03 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-04 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-05 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-06 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-07 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-08 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-09 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-10 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-11 | P1: Tempo de cada faixa | Execute | Implemented |
| ALT-12 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-13 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-14 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-15 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-16 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-17 | P1: Onda do trecho com agulha | Execute | Implemented |
| ALT-18 | P1: Só o tempo redesenha | Execute | Implemented |
| ALT-19 | P1: Só o tempo redesenha | Execute | Implemented |
| ALT-20 | P1: Só o tempo redesenha | Execute | Implemented |

**Coverage:** 20 total, 20 mapped to tasks (T1-T5), 0 unmapped

---

## Success Criteria

- [ ] Durante o teste, cada faixa mostra a posição já descontada do atraso, e a agulha anda sobre a onda do trecho.
- [ ] Um tick de posição não reconstrói o `TrackAlignState` nem o cabeçalho das linhas.
- [ ] UI_SPEC §6.5 e COMPONENTS (`TrackAlignRow`) atualizados.
