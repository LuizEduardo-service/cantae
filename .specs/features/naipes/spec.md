# Naipes Specification

Etapa 3 da épica #16. Cobre a #5: Mezzo-soprano e Barítono passam a ser naipes padrão, e uma música fica completa com 1 faixa de naipe. A #6 (dividir em 1 e 2) vem depois, numa feature própria.

## Problem Statement

O app conhece 4 naipes padrão (`lib/domain/entities/naipe.dart`). Coros com Mezzo-soprano ou Barítono precisam criar um naipe extra, que aparece com selo neutro e sem cor. A regra de completude exige os 4 naipes (`song.dart:33`), então uma música para um quarteto incompleto ou para um naipe só fica marcada "Incompleta" para sempre. A lista dos naipes padrão está copiada em 8 lugares (`room_mix_plan.dart:39`, `song_editor_notifier.dart:203`, `song_detail_screen.dart:35`, `track_align_screen.dart:20`, `segment_target_sheet.dart:13`, `profile_form.dart:35`, `lyric_line_row.dart:16`, `studio_extractor.dart:283`).

## Goals

- [ ] Mezzo-soprano e Barítono funcionam como os outros naipes padrão: cor, selo, nome, sala, pacote, Studio, letra.
- [ ] Música com pelo menos 1 faixa de naipe é completa.
- [ ] Detalhe e editor mostram só os naipes com faixa; os outros entram por "Adicionar naipe".
- [ ] A ordem dos naipes padrão vem de um único lugar no domínio.
- [ ] App antigo recusa sala e pacote do app novo com a mensagem de versão, sem quebrar.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Dividir naipe em 1 e 2 (#6) | Feature própria depois desta (usuário, 2026-12-22) |
| Redesenho das telas da #14 (Biblioteca, Perfil, Salas) | Aqui elas só recebem os 6 naipes nas listas que já têm |
| Mudar o limite de 4 naipes extras por música | Não pedido |
| Teste em dois celulares reais | Pedido na #5; fica para a validação manual da etapa, registrado no fechamento |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Completude | Completa com ≥ 1 faixa de naipe (padrão ou extra). Só playback continua "Incompleta" | Sem voz não há destaque na sala | y (usuário, 2026-12-22) |
| Naipes sem faixa no Detalhe e no editor | Só aparecem os naipes com faixa; o editor ganha os padrões livres na folha "Adicionar naipe" | Com 6 padrões, espaços vazios alongam a tela; combina com completa = 1 faixa | y (usuário, 2026-12-22) |
| Naipe da linha de letra | Botão com o selo atual abre uma folha com os nomes completos | 7 segmentos não cabem em 320 dp | y (usuário, 2026-12-22) |
| Ordem de exibição | Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo, numa constante `standardNaipes` do domínio | Pedido na #5; tira as 8 cópias | y (#5) |
| Enum e fio | `mezzoSoprano` e `baritone` entram no fim do `enum Naipe`, depois de `custom`; os índices antigos não mudam | O protocolo da sala grava `naipe.index` (`room_application_message.dart:390`) | n/a (técnico) |
| Versão do protocolo | `roomProtocolVersion` 4 → 5 | AD-015: mudança no fio sobe a versão; app antigo recebe recusa clara | n/a (AD-015) |
| Versão do pacote `.cantae` | `SongPackage.formatVersion` 1 → 2; o leitor aceita 1 e 2 | App antigo lê `newer-version` em vez de "arquivo corrompido" ao ver um naipe novo | n/a (técnico) |
| Banco | Sem migração | Naipe é gravado pelo nome (`song_track_mapper.dart:45`) | n/a (técnico) |
| Selo | Mz e Br (os outros seguem S, C, T, B) | Pedido na #5; B já é Baixo | y (#5) |
| Cores | Mezzo-soprano `#A13A4A` claro / `#E8919D` escuro; Barítono `#2B6670` claro / `#85C1C9` escuro | Contraste com o texto do selo: 6,52 e 7,90 (Mz); 6,49 e 9,22 (Br). AA pede 4,5 | y (usuário, 2026-12-22) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Seis naipes padrão ⭐ MVP

**User Story**: Como regente de um coro com Mezzo-soprano ou Barítono, quero esses naipes com cor e selo próprios, para não precisar criar naipe extra.

**Why P1**: É o pedido da #5.

**Acceptance Criteria**:

1. The domínio SHALL ter `Naipe.mezzoSoprano` e `Naipe.baritone`, e uma constante `standardNaipes` com os 6 padrões na ordem Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo. <!-- NAI-01 -->
2. WHEN a UI lista naipes padrão (Detalhe, editor, Alinhamento, Studio, Perfil, sala) THEN ela SHALL usar `standardNaipes` nessa ordem, com os naipes extras depois. <!-- NAI-02 -->
3. The selo SHALL mostrar "Mz" e "Br" com as cores da tabela acima nos dois temas, e o nome SHALL ser "Mezzo-soprano" e "Barítono", vindo do ARB. <!-- NAI-03 -->
4. The `NaipeSelector` da sala SHALL mostrar a letra do selo (S, Mz, C, T, Br, B) quando os nomes não cabem, sem duas opções com a mesma letra. <!-- NAI-04 -->
5. WHEN o Studio grava um corte para Mezzo-soprano ou Barítono THEN o arquivo SHALL se chamar `Mezzo-soprano.m4a` / `Barítono.m4a` e a faixa SHALL entrar nesse naipe. <!-- NAI-05 -->

**Independent Test**: Criar uma música com faixa de Mezzo-soprano e Barítono, abrir o Detalhe e ver os dois selos na ordem certa.

---

### P1: Completa com uma faixa ⭐ MVP

**User Story**: Como quem prepara uma música, quero que ela fique completa assim que tiver uma faixa de naipe, porque nem todo arranjo usa todos os naipes.

**Why P1**: Pedido na #5 (RF15).

**Acceptance Criteria**:

1. The `Song.isComplete` SHALL ser verdadeiro WHEN a música tem ≥ 1 faixa de naipe (padrão ou extra) e falso quando só tem playback ou nada. <!-- NAI-06 -->
2. The PRD (RF15 nos dois PRDs) e o `STATE.md` (nova AD) SHALL registrar a regra nova. <!-- NAI-07 -->

**Independent Test**: Música só com Tenor aparece sem "Incompleta" na Biblioteca e no Detalhe; só com playback aparece "Incompleta".

---

### P1: Só os naipes com faixa ⭐ MVP

**User Story**: Como quem cadastra faixas, quero ver só os naipes que a música usa e adicionar outro quando precisar.

**Why P1**: Com 6 padrões, mostrar todos os vazios alonga as telas (decisão do usuário).

**Acceptance Criteria**:

1. The Detalhe da música SHALL listar só os naipes com faixa, padrões na ordem de `standardNaipes` e extras depois, e, em música criada no aparelho, SHALL mostrar abaixo deles uma linha "Enviar faixa" que abre "Faixas" (com ou sem naipes; é o caminho para adicionar outro naipe). <!-- NAI-08 -->
2. The editor ("Nova música" / "Faixas") SHALL listar os naipes com faixa (salva ou escolhida) e o Playback; "Adicionar naipe" SHALL abrir a folha com os naipes padrão ainda sem linha, seguidos de "Naipes já criados" e "Novo naipe". <!-- NAI-09 -->
3. WHEN a pessoa escolhe um naipe padrão na folha THEN o editor SHALL criar a linha dele na posição da ordem padrão e abrir o seletor de arquivo. <!-- NAI-10 -->
4. WHEN a pessoa remove a faixa de um naipe padrão (ou cancela o arquivo de uma linha nova) THEN a linha SHALL sair e o naipe SHALL voltar para a folha. <!-- NAI-11 -->
5. The limite "Até 4 naipes extras por música." SHALL valer só para os extras; os padrões livres continuam na folha. <!-- NAI-12 -->
6. WHEN o Detalhe chama "Enviar faixa" de um naipe (rota com `naipe`) THEN o editor SHALL abrir com a linha desse naipe criada e o seletor aberto, como hoje. <!-- NAI-13 -->

**Independent Test**: Nova música → "Adicionar naipe" → Barítono → arquivo → Salvar; o Detalhe mostra só Barítono e a música está completa.

---

### P1: Naipe na linha de letra ⭐ MVP

**User Story**: Como quem sincroniza a letra, quero marcar uma linha para qualquer dos 6 naipes, inclusive em celular estreito.

**Why P1**: Sem isso a letra não chega a Mezzo-soprano e Barítono.

**Acceptance Criteria**:

1. The linha aberta do editor de letra SHALL mostrar um botão com o selo e o nome do naipe atual (ou "Nenhum"), com toque ≥ 48 dp. <!-- NAI-14 -->
2. WHEN tocado THEN SHALL abrir uma folha com os 6 naipes padrão na ordem e "Nenhum", marcando o atual; escolher fecha a folha e grava; fechar sem escolher não muda nada. (A linha de letra guarda só naipe padrão, como antes; naipe extra fica fora.) <!-- NAI-15 -->
3. The botão e a folha SHALL caber em 320 dp com fonte em 200% sem cortar texto. <!-- NAI-16 -->

**Independent Test**: Abrir uma linha, escolher Barítono, ver o selo Br na linha.

---

### P2: Compatibilidade entre versões

**User Story**: Como cantor com o app desatualizado, quero uma mensagem clara em vez de erro estranho quando o Mestre usa o app novo.

**Why P2**: Evita sala quebrada no meio do ensaio.

**Acceptance Criteria**:

1. The `roomProtocolVersion` SHALL ser 5, e o fio SHALL ida-e-volta Mezzo-soprano e Barítono em faixa, linha de letra e escolha de naipe sem mudar os índices dos naipes antigos. <!-- NAI-17 -->
2. WHEN um pacote `.cantae` é exportado THEN ele SHALL ter `formatVersion` 2; WHEN importado THEN as versões 1 e 2 SHALL ser aceitas e naipes novos SHALL voltar iguais. <!-- NAI-18 -->

**Independent Test**: Teste de ida e volta do fio e do pacote com os 6 naipes.

---

## Edge Cases

- WHEN o perfil guardou um naipe padrão antigo THEN ele SHALL continuar valendo; Mezzo-soprano e Barítono SHALL poder ser escolhidos como naipe padrão do perfil. <!-- NAI-19 -->
- WHEN uma música salva antes desta feature é aberta THEN as faixas SHALL aparecer como antes, sem migração. <!-- NAI-20 -->
- WHEN a Biblioteca mostra uma música THEN a linha SHALL mostrar só os selos dos naipes padrão com faixa, na ordem de `standardNaipes`, e "Incompleta" quando não há faixa de naipe (o antigo "Falta Tenor" / "Faltam N naipes" deixa de existir). <!-- NAI-22 -->
- WHEN alguém cria um naipe extra chamado "Mezzo-soprano" ou "Barítono" (qualquer caixa) THEN o nome SHALL ser recusado como nome de naipe padrão, como já acontece com Soprano e Baixo. <!-- NAI-23 -->
- WHEN a mistura da sala ordena as faixas THEN SHALL usar `standardNaipes` e Mezzo-soprano e Barítono SHALL seguir as mesmas regras de volume dos outros naipes padrão. <!-- NAI-21 -->

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| NAI-01 | P1: Seis naipes | T1 | Implemented |
| NAI-02 | P1: Seis naipes | T3 | Implemented |
| NAI-03 | P1: Seis naipes | T1 | Implemented |
| NAI-04 | P1: Seis naipes | T3 | Implemented |
| NAI-05 | P1: Seis naipes | T1 | Implemented |
| NAI-06 | P1: Completa | T2 | Implemented |
| NAI-07 | P1: Completa | T2 | Implemented |
| NAI-08 | P1: Só com faixa | T7 | Implemented |
| NAI-09 | P1: Só com faixa | T6 | Implemented |
| NAI-10 | P1: Só com faixa | T6 | Implemented |
| NAI-11 | P1: Só com faixa | T6 | Implemented |
| NAI-12 | P1: Só com faixa | T6 | Implemented |
| NAI-13 | P1: Só com faixa | T6 | Implemented |
| NAI-14 | P1: Letra | T8 | Implemented |
| NAI-15 | P1: Letra | T8 | Implemented |
| NAI-16 | P1: Letra | T8 | Implemented |
| NAI-17 | P2: Compatibilidade | T4 | Implemented |
| NAI-18 | P2: Compatibilidade | T5 | Implemented |
| NAI-19 | Edge | T3 | Implemented |
| NAI-20 | Edge | T5 | Implemented |
| NAI-21 | Edge | T3 | Implemented |
| NAI-22 | Edge | T2 | Implemented |
| NAI-23 | Edge | T6 | Implemented |

**Coverage:** 23 total

---

## Success Criteria

- [ ] Uma música com só Barítono é completa e mostra o selo Br com a cor nova nos dois temas.
- [ ] Build gate verde; nenhum teste existente perdeu asserção.
- [ ] `UI_SPEC.md` §6.3, §6.4, §6.5, §6.6 e `DESIGN_SYSTEM.md` §2.3 descrevem o comportamento novo.
