# Pacote .cantae — Specification

## Problem Statement

Hoje uma música só sai de um celular por uma sala ao vivo. O botão "Exportar" do Detalhe da música e o "Importar" da Biblioteca abrem uma tela "em breve". O MVP pede que uma música possa ser exportada como pacote `.cantae` e importada em outro aparelho com validação de manifesto e hashes (RF41, RF42), e que a pessoa possa exportar os próprios dados pessoais (RF60), que ficou pendente na feature Perfil e privacidade.

## Goals

- [ ] Uma música com faixas vira um arquivo `.cantae` e chega ao menu Compartilhar do sistema em um toque.
- [ ] Um `.cantae` válido entra na Biblioteca como música editável; um pacote alterado ou corrompido não muda nada na Biblioteca.
- [ ] Quem já tem a música escolhe explicitamente entre manter as duas, ignorar o pacote ou substituir a sua.
- [ ] "Exportar meus dados" gera um arquivo com perfil, preferências e histórico, sem áudio, foto, id do aparelho ou segredos.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Exportar várias músicas num pacote | O PRD define um pacote por música. |
| Abrir `.cantae` tocando no arquivo fora do app (associação de arquivo, intent) | Exige configuração por plataforma; a importação começa dentro do app. |
| Importar "Meus dados" de volta | RF60 só pede exportar. |
| Backup local (6.14) | Feature própria. |
| Assinar o pacote ou cifrar o conteúdo | O PRD pede integridade por hash, não autoria. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Formato | ZIP com extensão `.cantae`: `manifest.json` (versão de formato 1) + `tracks/<sha256>.<ext>` para cada faixa. | PRD: ZIP com manifesto e hashes; o nome pelo hash torna a checagem direta. | y |
| O que vai no manifesto | Id da música, nome, autor, versão, tempo do metrônomo, letra (com tempos), e por faixa: naipe (ou nome do naipe próprio), atraso, se é playback, sha256, tamanho e formato. | É o que a sala já manda (RoomSongManifest), sem nada pessoal. | y |
| O que nunca vai | Perfil, foto, id do aparelho, histórico, origem da música, data do último ensaio, chaves e tokens. | PRD, seção Pacote. | y |
| Música sem faixas | Não exporta: "Adicione uma faixa antes de exportar." | Um pacote sem áudio não serve para ensaiar. | y |
| Música recebida numa sala | Pode ser exportada como qualquer outra. | O conteúdo é o mesmo que a sala já entregou. | y |
| Nome do arquivo exportado | `<nome da música>.cantae`, com caracteres inválidos trocados por "-". | Fácil de reconhecer no WhatsApp ou no Drive. | y |
| Mesma música | Mesmo id de música. Se o conteúdo for idêntico (mesmos metadados, letra e hashes), só o toast "Você já tem esta música." e nada muda. | Evita uma escolha sem efeito. | y |
| "Manter as duas" | A do pacote entra com id novo e nome "<nome> (cópia)". | As duas precisam ser distinguíveis na lista. | y |
| "Substituir a minha" | Troca metadados, faixas e letra pelos do pacote; o histórico de ensaios da música fica. | O histórico é da pessoa, não do conteúdo. | y |
| Escolha no conflito | Nenhuma opção vem marcada; o botão de confirmar fica desabilitado até escolher. | "Conflito exige escolha explícita". | y |
| Depois de importar | Abre o Detalhe da música importada com o toast "Música importada.". | Mostra na hora o resultado. | y |
| Limites do pacote | Até 32 faixas, cada uma até 100 MB e num dos formatos aceitos (MP3, AAC, M4A, WAV, conferido pelo conteúdo); nenhum arquivo além dos listados; nenhum caminho fora de `tracks/`. | Os mesmos limites da sala e do envio de faixa; protege contra pacote malicioso. | y |
| Versão de formato mais nova | "Este pacote é de uma versão mais nova do Cantaê." e nada muda. | Erro honesto, diferente de corrompido. | y |
| "Exportar meus dados" | JSON `cantae-meus-dados-AAAA-MM-DD.json` com nome, naipe padrão, "Meu nome nas salas", tema e o histórico (música, início, duração, modo, papel, participantes, loops), via menu Compartilhar. | Decisão do usuário; sem áudio nem foto. | y |
| Arquivos temporários | O pacote ou o JSON gerado para compartilhar fica na pasta temporária e é apagado na próxima exportação ou ao apagar tudo. | O menu Compartilhar pode ler o arquivo depois que a chamada volta. | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Exportar uma música ⭐ MVP

**User Story**: Como regente, quero mandar uma música com as faixas para o coral por WhatsApp ou Drive, para cada um ter no celular sem precisar de sala.

**Why P1**: RF41.

**Acceptance Criteria**:

1. WHEN a pessoa toca "Exportar" no Detalhe de uma música com ao menos uma faixa THEN o sistema SHALL criar o pacote e abrir o menu Compartilhar do sistema com o arquivo `<nome>.cantae`. (PKG-01)
2. WHILE o pacote estiver sendo criado, o sistema SHALL mostrar "Preparando pacote…" e ignorar novos toques em "Exportar". (PKG-02)
3. IF a música não tiver faixas THEN o sistema SHALL não criar pacote e mostrar o toast "Adicione uma faixa antes de exportar.". (PKG-03)
4. IF criar o pacote falhar (arquivo de faixa sumido ou sem espaço) THEN o sistema SHALL mostrar o toast "Não deu para criar o pacote. Tente de novo." e não abrir o menu. (PKG-04)
5. The pacote SHALL conter só `manifest.json` e um arquivo `tracks/<sha256>.<ext>` por faixa, com os campos do manifesto da tabela de suposições. (PKG-05)
6. The pacote SHALL não conter perfil, foto, id do aparelho, histórico, origem da música, data do último ensaio, chaves nem tokens. (PKG-06)
7. The sistema SHALL ler as faixas e montar o ZIP fora da thread de interface. (PKG-07)
8. WHEN a pessoa fecha o menu Compartilhar sem escolher nada THEN o sistema SHALL voltar ao Detalhe sem toast. (PKG-08)

**Independent Test**: Exportar "Ave Verum" com 4 faixas e letra; abrir o ZIP gerado e conferir o manifesto e os 4 arquivos com os hashes certos.

---

### P1: Importar um pacote ⭐ MVP

**User Story**: Como cantor, quero abrir o `.cantae` que o regente mandou e ter a música pronta para ensaiar.

**Why P1**: RF42 e o critério "um arquivo só aparece na biblioteca depois que o hash final valida".

**Acceptance Criteria**:

1. WHEN a pessoa toca "Importar" na Biblioteca ou "Abrir pacote .cantae" na Biblioteca vazia THEN o sistema SHALL abrir o seletor de arquivos do sistema. (PKG-09)
2. WHEN a pessoa cancela o seletor THEN o sistema SHALL voltar à Biblioteca sem mudança e sem toast. (PKG-10)
3. WHILE o pacote estiver sendo verificado, o sistema SHALL mostrar "Verificando pacote…". (PKG-11)
4. IF o arquivo não for um ZIP legível, não tiver `manifest.json` válido, faltar uma faixa listada, sobrar um arquivo não listado, um caminho sair de `tracks/`, um hash ou tamanho não bater, uma faixa não for de um formato aceito pelo conteúdo, ou passar dos limites THEN o sistema SHALL mostrar o erro "Este pacote está corrompido ou foi alterado." e não mudar a Biblioteca. (PKG-12)
5. IF o manifesto tiver versão de formato maior que 1 THEN o sistema SHALL mostrar "Este pacote é de uma versão mais nova do Cantaê." e não mudar a Biblioteca. (PKG-13)
6. WHEN um pacote válido traz uma música que este aparelho não tem THEN o sistema SHALL guardar as faixas na biblioteca, salvar a música como criada neste aparelho e abrir o Detalhe dela com o toast "Música importada.". (PKG-14)
7. The música importada SHALL poder ser editada (faixas, alinhamento, letra) como qualquer música criada no aparelho. (PKG-15)
8. The sistema SHALL não mostrar a música na Biblioteca antes de todas as faixas serem conferidas pelo hash. (PKG-16)
9. IF a verificação falhar no meio THEN o sistema SHALL apagar os arquivos temporários da importação. (PKG-17)
10. The sistema SHALL descompactar e conferir os hashes fora da thread de interface. (PKG-18)
11. WHEN a faixa do pacote já existe na biblioteca com o mesmo hash THEN o sistema SHALL reaproveitar o arquivo existente em vez de guardar outra cópia. (PKG-19)
12. IF o seletor de arquivos não abrir THEN o sistema SHALL mostrar o toast "Não deu para abrir o seletor de arquivos." e voltar à Biblioteca. (PKG-39)
13. IF guardar a música importada falhar THEN o sistema SHALL apagar os arquivos que a importação criou, não mudar a Biblioteca e mostrar o toast "Não deu para importar a música. Tente de novo.". (PKG-40)

**Independent Test**: Importar o pacote de "Ave Verum" num aparelho vazio e ver a música com 4 faixas; alterar um byte de uma faixa no ZIP, importar e ver o erro com a Biblioteca igual.

---

### P1: Conflito com uma música que já existe ⭐ MVP

**User Story**: Como cantor que já tem a música, quero decidir o que fazer com o pacote, sem perder minha versão sem querer.

**Why P1**: "Conflito exige escolha explícita" (PRD) e UI_SPEC 6.15.

**Acceptance Criteria**:

1. WHEN um pacote válido traz uma música com o mesmo id de uma música do aparelho e conteúdo diferente THEN o sistema SHALL abrir a folha de conflito com o nome do arquivo (Geist Mono), o selo "✓ Pacote íntegro", o título "Você já tem esta música" e a comparação "Sua versão" / "Do pacote" (versão, número de faixas, número de linhas de letra). (PKG-20)
2. The folha SHALL oferecer os `ChoiceTile`s "Manter as duas", "Ignorar o pacote" e "Substituir a minha" (destrutivo, vermelho), sem nenhum marcado. (PKG-21)
3. WHILE nenhuma opção estiver escolhida, o sistema SHALL manter o botão de confirmar desabilitado. (PKG-22)
4. The botão de confirmar SHALL dizer "Importar como cópia", "Ignorar pacote" ou "Substituir minha música" (em estilo destrutivo), conforme a opção. (PKG-23)
5. WHEN a pessoa escolhe "Substituir a minha" THEN o sistema SHALL mostrar o aviso "Suas faixas, alinhamento e letra desta música serão trocados pelos do pacote.". (PKG-24)
6. WHEN a pessoa confirma "Manter as duas" THEN o sistema SHALL salvar a música do pacote com id novo e nome "<nome> (cópia)" e abrir o Detalhe dela com o toast "Música importada.". (PKG-25)
7. WHEN a pessoa confirma "Ignorar o pacote" THEN o sistema SHALL não mudar a Biblioteca, apagar os temporários e mostrar o toast "Pacote ignorado.". (PKG-26)
8. WHEN a pessoa confirma "Substituir a minha" THEN o sistema SHALL trocar metadados, faixas e letra da música pelos do pacote, manter o histórico de ensaios dela e abrir o Detalhe com o toast "Música substituída.". (PKG-27)
9. WHEN a pessoa toca "Cancelar" ou fecha a folha THEN o sistema SHALL não mudar a Biblioteca e apagar os temporários. (PKG-28)
10. WHEN o pacote traz a mesma música com conteúdo idêntico THEN o sistema SHALL não abrir a folha, não mudar nada e mostrar o toast "Você já tem esta música.". (PKG-29)

**Independent Test**: Com "Ave Verum" no aparelho, importar um pacote dela com uma faixa a mais; escolher cada opção e conferir a Biblioteca.

---

### P2: Exportar meus dados

**User Story**: Como pessoa preocupada com privacidade, quero levar uma cópia dos meus dados pessoais, para saber o que o app guarda sobre mim.

**Why P2**: RF60 é Should.

**Acceptance Criteria**:

1. The tela Seus dados SHALL ter a ação secundária "Exportar meus dados". (PKG-30)
2. WHEN a pessoa toca "Exportar meus dados" THEN o sistema SHALL abrir o menu Compartilhar com o arquivo `cantae-meus-dados-AAAA-MM-DD.json`, com a data de hoje. (PKG-31)
3. The arquivo SHALL conter nome de exibição, naipe padrão, "Meu nome nas salas", tema e, para cada ensaio, música, início, duração, modo, papel, número de participantes e loops. (PKG-32)
4. The arquivo SHALL não conter id do aparelho, foto, caminho de arquivo, áudio, chaves nem tokens. (PKG-33)
5. IF gerar o arquivo falhar THEN o sistema SHALL mostrar o toast "Não deu para exportar seus dados. Tente de novo.". (PKG-34)
6. WHILE o arquivo estiver sendo gerado, o sistema SHALL mostrar "Exportando…" na ação e ignorar novos toques. (PKG-35)

**Independent Test**: Com perfil "Ana Souza" e 2 ensaios, exportar e ler o JSON: os campos estão lá, o id do aparelho não.

---

## Edge Cases

- IF o nome da música tiver "/", "\\", ":" ou outros caracteres inválidos em nome de arquivo THEN o sistema SHALL trocá-los por "-" no nome do pacote (PKG-01).
- IF o pacote declarar um tamanho de faixa menor que o arquivo real THEN o sistema SHALL parar de ler naquele limite e recusar o pacote (PKG-12).
- IF o manifesto citar um naipe próprio com o mesmo nome de um naipe do aparelho THEN o sistema SHALL usar o naipe do aparelho, sem criar outro. (PKG-36)
- WHEN a pessoa exporta de novo THEN o sistema SHALL apagar o arquivo temporário da exportação anterior. (PKG-37)
- The folha de conflito, os estados de exportação/importação e a ação em Seus dados SHALL funcionar nos temas claro e escuro, com fonte a 130 % em 360 dp, alvos ≥ 44 dp e o leitor de tela anunciando as opções como rádio e os estados de progresso como região viva. (PKG-38)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| PKG-01 | P1: Exportar | T2, T6, T10, T12, T16, T21, T23 | ✅ Verified |
| PKG-02 | P1: Exportar | T16, T21 | ✅ Verified |
| PKG-03 | P1: Exportar | T3, T12, T16, T21 | ✅ Verified |
| PKG-04 | P1: Exportar | T1, T12, T16, T21 | ✅ Verified |
| PKG-05 | P1: Exportar | T2, T3, T7, T9, T12, T23 | ✅ Verified |
| PKG-06 | P1: Exportar | T3, T12, T23 | ✅ Verified |
| PKG-07 | P1: Exportar | T6, T9, T12 | ✅ Verified |
| PKG-08 | P1: Exportar | T10, T16, T21 | ✅ Verified |
| PKG-09 | P1: Importar | T11, T17, T20 | ✅ Verified |
| PKG-10 | P1: Importar | T11, T17, T20 | ✅ Verified |
| PKG-11 | P1: Importar | T17, T20 | ✅ Verified |
| PKG-12 | P1: Importar | T1, T2, T7, T9, T13, T17, T20, T23 | ✅ Verified |
| PKG-13 | P1: Importar | T1, T2, T7, T9, T13, T17, T20 | ✅ Verified |
| PKG-14 | P1: Importar | T14, T17, T20, T23 | ✅ Verified |
| PKG-15 | P1: Importar | T14, T23 | ✅ Verified |
| PKG-16 | P1: Importar | T13, T14, T23 | ✅ Verified |
| PKG-17 | P1: Importar | T9, T13 | ✅ Verified |
| PKG-18 | P1: Importar | T6, T9 | ✅ Verified |
| PKG-19 | P1: Importar | T14, T23 | ✅ Verified |
| PKG-20 | P1: Conflito | T4, T19, T24 | ✅ Verified |
| PKG-21 | P1: Conflito | T19 | ✅ Verified |
| PKG-22 | P1: Conflito | T17, T19 | ✅ Verified |
| PKG-23 | P1: Conflito | T19 | ✅ Verified |
| PKG-24 | P1: Conflito | T19 | ✅ Verified |
| PKG-25 | P1: Conflito | T4, T14, T17, T20, T24 | ✅ Verified |
| PKG-26 | P1: Conflito | T14, T17, T20, T24 | ✅ Verified |
| PKG-27 | P1: Conflito | T14, T17, T20, T24 | ✅ Verified |
| PKG-28 | P1: Conflito | T13, T17, T20, T24 | ✅ Verified |
| PKG-29 | P1: Conflito | T4, T13, T17, T20, T24 | ✅ Verified |
| PKG-30 | P2: Meus dados | T22, T25 | ✅ Verified |
| PKG-31 | P2: Meus dados | T5, T15, T18, T22, T25 | ✅ Verified |
| PKG-32 | P2: Meus dados | T5, T15, T25 | ✅ Verified |
| PKG-33 | P2: Meus dados | T5, T15, T25 | ✅ Verified |
| PKG-34 | P2: Meus dados | T15, T18, T22 | ✅ Verified |
| PKG-35 | P2: Meus dados | T18, T22 | ✅ Verified |
| PKG-36 | Edge cases | T8, T14 | ✅ Verified |
| PKG-37 | Edge cases | T12, T15 | ✅ Verified |
| PKG-38 | Edge cases | T19, T20, T21, T22, T26 | ⚠️ Partial (Detalhe export state: dark / 130 % untested) |
| PKG-39 | P1: Importar | T11, T17, T20 | ✅ Verified |
| PKG-40 | P1: Importar | T14, T17, T20 | ✅ Verified |

**Coverage:** 40 total, 40 mapped to tasks, 0 unmapped

---

## Implicit-requirement sweep

| Dimension | Resolution |
| --- | --- |
| Input validation & bounds | Pacote inteiro validado antes de tocar a Biblioteca: ZIP, manifesto, hashes, tamanhos, formatos, caminhos, limites, versão (PKG-12, PKG-13). |
| Failure / partial-failure | Falha ao exportar (PKG-04), ao importar no meio com limpeza (PKG-17), ao exportar dados (PKG-34). |
| Idempotency / retry / duplicate | Conteúdo idêntico não muda nada (PKG-29); faixa com mesmo hash reaproveitada (PKG-19); toques repetidos ignorados (PKG-02, PKG-35). |
| Auth boundaries | N/A because o pacote não autentica ninguém; integridade por hash é a garantia pedida. Nada pessoal sai no pacote (PKG-06, PKG-33). |
| Concurrency / ordering | Música só aparece depois de todas as faixas validadas (PKG-16); trabalho pesado fora da UI (PKG-07, PKG-18). |
| Data lifecycle | Temporários apagados (PKG-17, PKG-26, PKG-28, PKG-37). |
| Observability | N/A because não há telemetria; falhas ficam em códigos de `Failure`. |
| External-dependency failure | Seletor cancelado (PKG-10), menu Compartilhar fechado (PKG-08). |
| State-transition integrity | Conflito só confirma com escolha explícita (PKG-22). |

---

## Success Criteria

- [ ] Um pacote exportado num aparelho importa no outro e toca igual, com as mesmas faixas e letra.
- [ ] Nenhum pacote alterado, truncado ou malicioso muda a Biblioteca.
- [ ] Em conflito, a música do aparelho nunca é trocada sem a escolha "Substituir a minha".
