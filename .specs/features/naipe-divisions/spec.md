# Naipe Divisions Specification

Etapa 3 da épica #16, segunda parte. Cobre a #6: um naipe padrão pode ser dividido em 1 e 2 (Soprano 1 / Soprano 2), comum em coral.

## Problem Statement

Hoje uma música tem no máximo uma faixa por naipe padrão (`song_editor_notifier.dart:279`, `TrackSlot` sem divisão). Um coro com Soprano 1 e Soprano 2 precisa criar dois naipes extras, que aparecem com selo neutro, sem a cor do naipe, e contam no limite de 4 extras. Na sala, quem canta Soprano 2 não tem como escolher a própria voz com destaque sem esse desvio.

## Goals

- [ ] Cada um dos 6 naipes padrão pode ser dividido em 1 e 2 numa música, com a cor do naipe e o número no selo (S1, S2, Mz1...).
- [ ] Na sala, o cantor escolhe "Soprano 2" e ouve a própria voz em destaque.
- [ ] A divisão vale em todo lugar que lista faixas: editor, Detalhe, Biblioteca, Alinhamento, Modo solo, Studio, sala, pacote.
- [ ] App antigo recusa sala e pacote do app novo com a mensagem de versão, sem quebrar.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Dividir naipes extras | Usuário, 2026-12-22: só os 6 padrão; quem precisa cria "Solista 1" como extra |
| Divisão no naipe da linha de letra | Usuário, 2026-12-22: a linha continua com os 6 naipes; "Soprano" vale para S1 e S2 |
| Divisão no naipe padrão do Perfil | Usuário, 2026-12-22: o Perfil guarda o naipe principal |
| Mais de 2 divisões (Soprano 3) | Não pedido |
| Teste em dois celulares reais | Fica para a validação manual da etapa |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Divisão e naipe inteiro | Dividir troca a linha "Soprano" por "Soprano 1" e "Soprano 2". Uma música tem S ou divisões de S, nunca os dois | Menos combinações na sala e no mix | y (usuário, 2026-12-22) |
| Letra | Só os 6 naipes + Nenhum; uma linha "Soprano" é "minha" para quem canta S1 ou S2 | Mantém a folha da letra simples | y (usuário, 2026-12-22) |
| Extras | Não dividem | Escopo da #6 | y (usuário, 2026-12-22) |
| Perfil | Só os 6 | A divisão muda de música para música | y (usuário, 2026-12-22) |
| Modelo | Campo `division` (nulo, 1 ou 2) no `SongTrack`, na chave de naipe da sala (`NaipeKey`), no destino do Studio e no manifesto | A divisão é do mesmo naipe (mesma cor, mesma linha de letra); um naipe extra perderia isso | n/a (técnico, #6 pedia decidir) |
| Banco | Coluna `division` inteira e anulável em `song_tracks`; `schemaVersion` 8 → 9, migração só acrescenta | Regra do projeto: migração aditiva | n/a (técnico) |
| Versão do protocolo | `roomProtocolVersion` 5 → 6 | AD-015: mudança no fio sobe a versão | n/a (AD-015) |
| Versão do pacote | `SongPackage.formatVersion` 2 → 3; o leitor aceita 1, 2 e 3 | App antigo lê `newer-version` | n/a (técnico) |
| Dividir uma linha com arquivo | O arquivo vai para a divisão 1; a 2 fica "Sem faixa" | Nada se perde | n/a (UX, decorre da issue) |
| Juntar | "Juntar divisões" só aparece quando a divisão 2 não tem arquivo; o arquivo da 1 volta para o naipe inteiro | Juntar nunca apaga faixa | n/a (UX) |
| Divisão salva | A divisão existe enquanto uma das duas tem faixa salva; ao abrir a música no editor, as duas linhas aparecem (a vazia com "Sem faixa") | "As divisões só aparecem nas músicas que usam" (#6) | n/a (UX) |
| Nome e selo | "Soprano 1", "Mezzo-soprano 2"; selo S1, S2, Mz1, Mz2, C1, C2, T1, T2, Br1, Br2, B1, B2, com a cor do naipe | Pedido na #6 | y (#6) |

**Open questions:** nenhuma.

---

## User Stories

### P1: Dividir no editor ⭐ MVP

**User Story**: Como regente, quero dividir o Soprano em 1 e 2 ao cadastrar faixas, para enviar uma faixa para cada divisão.

**Acceptance Criteria**:

1. DIV-01: WHEN o editor mostra uma linha de naipe padrão sem divisão THEN a linha SHALL oferecer "Dividir em 1 e 2".
2. DIV-02: WHEN o usuário toca "Dividir em 1 e 2" numa linha sem arquivo THEN o editor SHALL trocar a linha por duas linhas, "<Naipe> 1" e "<Naipe> 2", ambas "Sem faixa", no lugar da linha original.
3. DIV-03: WHEN o usuário divide uma linha que tem arquivo (escolhido ou salvo) THEN o arquivo SHALL passar para a divisão 1, e a divisão 2 SHALL ficar "Sem faixa".
4. DIV-04: WHEN a divisão 2 de um naipe não tem arquivo THEN a divisão 1 SHALL oferecer "Juntar divisões", que troca as duas linhas por uma linha do naipe inteiro com o arquivo da divisão 1 (se houver).
5. DIV-05: WHEN um naipe está dividido THEN a folha "Adicionar naipe" SHALL não oferecer esse naipe de novo.
6. DIV-06: WHEN a música é salva THEN cada faixa SHALL guardar sua divisão (nula, 1 ou 2), e a música SHALL nunca ter faixa do naipe inteiro junto com faixa de divisão do mesmo naipe.
7. DIV-07: WHEN uma música com faixa em pelo menos uma divisão de um naipe é aberta no editor THEN o editor SHALL mostrar as duas linhas de divisão desse naipe, na ordem 1, 2, no lugar do naipe na ordem padrão.
8. DIV-08: WHEN um naipe extra aparece no editor THEN a linha SHALL não oferecer "Dividir em 1 e 2".

**Independent Test**: criar música, adicionar Soprano, dividir, escolher arquivo para S1 e S2, salvar, reabrir: as linhas S1 e S2 voltam com os arquivos.

---

### P1: Ver as divisões ⭐ MVP

**User Story**: Como cantor, quero ver "Soprano 2" com a cor do Soprano e o número no selo, em toda lista de faixas.

**Acceptance Criteria**:

1. DIV-09: WHEN uma faixa tem divisão THEN o nome SHALL ser "<Naipe> <n>" ("Soprano 2") e o selo SHALL mostrar a letra do naipe seguida do número ("S2", "Mz1"), com a cor do naipe.
2. DIV-10: WHEN o selo mostra 3 caracteres ("Mz1", "Br2") THEN o selo SHALL alargar para caber o texto inteiro, sem cortar, em qualquer tamanho e escala de fonte.
3. DIV-11: WHEN Detalhe, Biblioteca, Alinhamento ou Modo solo listam faixas THEN as divisões SHALL aparecer no lugar do naipe na ordem padrão, divisão 1 antes da 2.
4. DIV-12: WHEN uma música tem só faixas de divisão THEN ela SHALL contar como completa (as divisões são faixas de naipe).

**Independent Test**: música com S1, S2 e T: Detalhe, Biblioteca, Alinhamento e Modo solo mostram S1, S2, T nessa ordem, com selos S1, S2, T.

---

### P1: Escolher a divisão na sala ⭐ MVP

**User Story**: Como cantor, quero escolher "Soprano 2" na sala e ouvir minha voz em destaque.

**Acceptance Criteria**:

1. DIV-13: WHEN a música da sala tem divisões THEN "Seu naipe" SHALL listar cada divisão como opção própria ("Soprano 1", "Soprano 2"), na ordem padrão.
2. DIV-14: WHEN o cantor escolhe uma divisão THEN o mix SHALL tratar só a faixa dessa divisão como "minha voz", e a outra divisão do mesmo naipe como coro.
3. DIV-15: WHEN o cantor escolheu uma divisão THEN a letra SHALL marcar como dele as linhas do naipe inteiro ("Soprano" vale para S1 e S2).
4. DIV-16: WHEN o Mestre vê a lista de participantes THEN o naipe de quem escolheu uma divisão SHALL aparecer com o nome e o selo da divisão.
5. DIV-26: WHEN as opções de "Seu naipe" não cabem numa linha (o seletor as empilharia) E a pessoa já escolheu um naipe THEN o seletor SHALL mostrar só o naipe escolhido (selo + nome) e o botão "Trocar"; "Trocar" SHALL mostrar as opções, e escolher uma SHALL voltar ao naipe escolhido com "Trocar". Antes da escolha, as opções aparecem todas. (Revisão de UI, 2026-12-22: com 8 opções a lista empilhada empurrava a letra para fora da tela.)
6. DIV-27: WHEN as opções de "Seu naipe" cabem numa linha THEN trocar de naipe SHALL continuar em um toque, sem "Trocar".

**Independent Test**: teste do plano de mix com S1, S2, T e escolha S2: S2 é voz, S1 e T são coro.

---

### P2: Studio

**User Story**: Como regente, quero mandar um trecho cortado no Studio para "Soprano 2".

**Acceptance Criteria**:

1. DIV-17: WHEN a música do Studio tem um naipe dividido THEN a folha de destino SHALL oferecer as duas divisões desse naipe no lugar do naipe inteiro.
2. DIV-18: WHEN o Studio salva um trecho numa divisão THEN a faixa criada SHALL ter essa divisão, e o arquivo SHALL se chamar "<Naipe> <n>.m4a".

---

### P2: Compatibilidade

**User Story**: Como cantor com o app desatualizado, quero uma mensagem clara em vez de um erro.

**Acceptance Criteria**:

1. DIV-19: WHEN o protocolo da sala muda THEN `roomProtocolVersion` SHALL ser 6, e app com outra versão SHALL receber a recusa de versão que já existe.
2. DIV-20: WHEN o app exporta um pacote `.cantae` THEN `formatVersion` SHALL ser 3 e cada faixa SHALL levar a divisão; pacotes 1 e 2 SHALL continuar abrindo, com faixas sem divisão.
3. DIV-21: WHEN o banco abre na versão 8 THEN a migração SHALL acrescentar a coluna de divisão sem apagar dados, e as faixas existentes SHALL ficar sem divisão.
4. DIV-22: WHEN um pacote ou mensagem traz uma divisão fora de 1 e 2, divisão num naipe extra ou no playback, ou o mesmo naipe inteiro e dividido juntos THEN o app SHALL recusar como arquivo inválido / mensagem inválida, sem gravar nada.

---

## Edge Cases

- DIV-23: WHEN o usuário escolhe arquivo para S2 e depois toca "Juntar" com S2 vazio THEN nada se perde (S2 vazio não tem arquivo).
- DIV-24: WHEN a importação de pacote compara uma música recebida com uma do aparelho (conflito) THEN a divisão SHALL fazer parte da identidade da faixa (S1 ≠ S2 ≠ S).
- DIV-25: WHEN a fonte está em 200% numa tela de 320 dp THEN as linhas de divisão no editor e a linha da Biblioteca com selos de 3 caracteres SHALL caber sem corte nem estouro.

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| DIV-01 | P1: Dividir no editor | T6 | Implemented |
| DIV-02 | P1: Dividir no editor | T6 | Implemented |
| DIV-03 | P1: Dividir no editor | T6 | Implemented |
| DIV-04 | P1: Dividir no editor | T6 | Implemented |
| DIV-05 | P1: Dividir no editor | T6 | Implemented |
| DIV-06 | P1: Dividir no editor | T1, T2, T6 | Implemented |
| DIV-07 | P1: Dividir no editor | T6 | Implemented |
| DIV-08 | P1: Dividir no editor | T6 | Implemented |
| DIV-09 | P1: Ver as divisões | T5 | Implemented |
| DIV-10 | P1: Ver as divisões | T5 | Implemented |
| DIV-11 | P1: Ver as divisões | T7 | Implemented |
| DIV-12 | P1: Ver as divisões | T1 | Implemented |
| DIV-13 | P1: Sala | T1, T8 | Implemented |
| DIV-14 | P1: Sala | T1, T4 | Implemented |
| DIV-15 | P1: Sala | T8 | Implemented |
| DIV-16 | P1: Sala | T8 | Implemented |
| DIV-26 | P1: Sala | T11 | Implemented |
| DIV-27 | P1: Sala | T11 | Implemented |
| DIV-17 | P2: Studio | T9 | Implemented |
| DIV-18 | P2: Studio | T9 | Implemented |
| DIV-19 | P2: Compatibilidade | T4 | Implemented |
| DIV-20 | P2: Compatibilidade | T3 | Implemented |
| DIV-21 | P2: Compatibilidade | T2 | Implemented |
| DIV-22 | P2: Compatibilidade | T1, T3, T4 | Implemented |
| DIV-23 | Edge | T6 | Implemented |
| DIV-24 | Edge | T3 | Implemented |
| DIV-25 | Edge | T6, T7 | Implemented |

**Coverage:** 25 total, 0 mapped to tasks, 25 unmapped.

---

## Success Criteria

- [ ] Uma música com S1, S2, Mz, T sai do editor, aparece no Detalhe e na Biblioteca com os selos certos, vai num pacote e volta igual.
- [ ] Na sala, quem escolhe S2 ouve S2 em destaque e S1 no coro (teste do plano de mix; dois celulares na validação manual).
- [ ] Gate do build verde; `ui-reviewer` sem severidade 3 ou 4.
