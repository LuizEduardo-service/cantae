# Perfil e privacidade — Specification

## Problem Statement

Hoje o Cantaê pede o nome só na hora de entrar ou criar uma sala, o tema segue sempre o do sistema e não há como ver nem apagar os dados do aparelho. O ícone de perfil na Biblioteca abre uma tela "em breve". O MVP exige perfil local, preferências e exclusão total dos dados (RF55, RF58, RF61, RF62, RNF-SEC-09), e isto fecha as telas 6.1, 6.13 e 6.17 do UI_SPEC.

## Goals

- [ ] Na primeira abertura, a pessoa passa por um onboarding de 3 passos e chega à Biblioteca com nome salvo, sem rede e sem conta.
- [ ] Nome, foto, naipe padrão, tema e "Meu nome nas salas" podem ser editados no Perfil e continuam iguais depois de fechar e abrir o app.
- [ ] "Apagar perfil e tudo deste aparelho" remove banco, faixas, foto e temporários e devolve o app ao onboarding, só depois de duas confirmações com "APAGAR" digitado.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Exportar meus dados (RF60) | Decisão D1: entra com a feature do pacote `.cantae`, que define o formato de exportação. |
| Switch "Minha foto" nas salas e envio de foto pela rede | Decisão D3: exige mudar o protocolo; a foto fica só no aparelho. |
| Linhas "Backup local" e "Importar e exportar" em Seus dados | As telas 6.14 e 6.15 ainda não existem; as linhas entram com elas. |
| Preferências de áudio e de ensaio (volumes padrão, manter tela ligada) | O UI_SPEC 6.13 não as desenha; ficam para quando a tela tiver seção própria. |
| Usar o naipe padrão para pré-selecionar o naipe na sala ou no solo | O UI_SPEC da sala manda começar sem naipe escolhido; aqui o naipe padrão só é guardado e mostrado. |
| Backup, NAS, Studio | Features próprias. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Conteúdo dos passos 1 e 3 do onboarding (o UI_SPEC só desenha o 2) | Passo 1: "Tudo fica neste aparelho" (sem conta, sem nuvem, a foto não sai do aparelho) + Continuar. Passo 3: switch "Mostrar meu nome nas salas" (ligado por padrão) + Começar. | É o que o PRD manda o primeiro uso explicar e perguntar. | y |
| Quem vê o onboarding | Quem ainda não tem nome salvo. Quem já salvou nome numa sala antes desta versão vai direto à Biblioteca. | Não fazer quem já usa o app repetir o cadastro. | y |
| Nome com "Meu nome" desligado | O pedido de entrada mostra "Cantor sem nome"; a sala criada por essa pessoa aparece como "Sala de Mestre sem nome". | D2; o Mestre precisa de um rótulo para aprovar. | y |
| Folha "Como você quer aparecer na sala?" | Continua só como reserva: aparece se não houver nome salvo (não deveria acontecer depois do onboarding). | Não quebrar ROOM-01..04. | y |
| Categorias da barra de espaço | Faixas de áudio · Letras e histórico (arquivo do banco) · Foto · Temporários. | São os quatro lugares onde o app guarda dados hoje. | y |
| Nota "Backups no NAS ficam intactos" da 2ª confirmação | Não aparece enquanto não existir backup. | Falaria de algo que o app não faz. | y |
| Apagar com sala ativa | O app sai da sala (ou encerra, se for Mestre) antes de apagar. | Nada de sessão viva sem perfil. | y |
| Falha no meio da exclusão | Toast "Não deu para apagar tudo. Tente de novo."; o botão continua disponível e repetir apaga o que sobrou. | Exclusão repetível; nada de perfil pela metade sem aviso. | y |
| Id do aparelho depois de apagar | Um id novo é criado no próximo uso. | "Apagar perfil" inclui a identidade do aparelho. | y |
| Foto: formato e tamanho | Imagens JPG, PNG ou HEIC até 10 MB, copiadas para a pasta do app; outra escolha mostra "Escolha uma foto JPG, PNG ou HEIC de até 10 MB." | Limite simples para não encher o aparelho. | y |
| Textos de ajuda do tema | Claro: "Fundo claro sempre." Escuro: "Fundo escuro, bom para ensaiar com pouca luz." Sistema: "Segue o tema do celular." | Frase por opção pedida no UI_SPEC. | y |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Primeiro uso ⭐ MVP

**User Story**: Como pessoa que acabou de instalar o Cantaê, quero dizer como o grupo vai me chamar e entender que tudo fica no aparelho, para começar a ensaiar sem criar conta.

**Why P1**: RF55 e o primeiro uso do PRD; sem nome não se entra em sala.

**Acceptance Criteria**:

1. WHEN o app abre sem nome salvo THEN o sistema SHALL mostrar o passo 1 do onboarding, com progresso em 3 barras e "Passo 1 de 3", em vez da Biblioteca. (PRF-01)
2. WHEN o app abre com nome salvo THEN o sistema SHALL abrir a Biblioteca sem mostrar o onboarding. (PRF-02)
3. The passo 1 SHALL mostrar o título "Tudo fica neste aparelho", o texto "Você não precisa de conta nem de nuvem. Suas músicas e seu perfil ficam só neste celular, e a sua foto não sai dele." e a ação primária "Continuar". (PRF-03)
4. The passo 2 SHALL mostrar "Passo 2 de 3", o título "Como o grupo vai te chamar?", o avatar com a inicial do nome, "Escolher foto (opcional)", o campo "Nome de exibição", a grade 2×2 de naipe padrão (Soprano, Contralto, Tenor, Baixo, nenhum escolhido) e as ações "Voltar" e "Continuar". (PRF-04)
5. WHILE o nome, sem espaços nas pontas, estiver vazio, o sistema SHALL manter "Continuar" desabilitado e mostrar a dica "Digite seu nome para continuar.". (PRF-05)
6. The campo "Nome de exibição" SHALL aceitar no máximo 40 caracteres. (PRF-06)
7. WHEN a pessoa toca "Voltar" no passo 2 THEN o sistema SHALL voltar ao passo 1 mantendo o que já foi digitado. (PRF-07)
8. The passo 3 SHALL mostrar "Passo 3 de 3", o título "Nas salas", o switch "Mostrar meu nome nas salas" ligado e as ações "Voltar" e "Começar". (PRF-08)
9. WHEN a pessoa toca "Começar" THEN o sistema SHALL salvar nome, naipe padrão (ou nenhum) e a escolha do switch, e abrir a Biblioteca. (PRF-09)
10. IF salvar falhar THEN o sistema SHALL ficar no passo 3 e mostrar o toast "Não deu para salvar. Tente de novo.". (PRF-10)
11. WHEN o app é aberto de novo depois de "Começar" THEN o sistema SHALL abrir a Biblioteca, com o nome salvo. (PRF-11)

**Independent Test**: Com banco vazio, abrir o app, passar pelos 3 passos com "Ana Souza" e Contralto, e ver a Biblioteca; reabrir o app e cair direto na Biblioteca.

---

### P1: Perfil e Preferências ⭐ MVP

**User Story**: Como cantor, quero editar meu nome, escolher o tema e decidir se meu nome aparece nas salas, para usar o app do meu jeito.

**Why P1**: RF55, RF23/RF58 (tema) e RF62 são Must.

**Acceptance Criteria**:

1. WHEN a pessoa toca o avatar na Biblioteca THEN o sistema SHALL abrir a tela Perfil, com "‹ Biblioteca" no topo. (PRF-12)
2. The card de perfil SHALL mostrar avatar, nome, naipe padrão ("Sem naipe padrão" quando nenhum) e a ação "Editar". (PRF-13)
3. WHEN a pessoa toca "Editar" THEN o sistema SHALL abrir a edição com nome, foto e naipe padrão preenchidos, com as mesmas regras do passo 2, e a ação primária "Salvar perfil". (PRF-14)
4. WHEN a pessoa salva a edição THEN o sistema SHALL mostrar os novos valores no card e o toast "Perfil salvo.". (PRF-15)
5. The seção "Aparência" SHALL mostrar um `SegmentedControl` Claro / Escuro / Sistema com a opção salva selecionada (Sistema quando nunca escolhida) e a frase de ajuda da opção selecionada. (PRF-16)
6. WHEN a pessoa escolhe uma opção de tema THEN o sistema SHALL aplicá-la ao app inteiro na hora e mostrar o toast "Tema claro aplicado.", "Tema escuro aplicado." ou "Tema do sistema aplicado.". (PRF-17)
7. WHEN o app é aberto de novo THEN o sistema SHALL usar o último tema escolhido. (PRF-18)
8. The seção "Nas salas, mostrar" SHALL ter o switch "Meu nome" com o valor salvo. (PRF-19)
9. WHEN a pessoa muda o switch "Meu nome" THEN o sistema SHALL salvar a escolha e mostrar o toast "Meu nome visível nas salas." (ligado) ou "Meu nome oculto nas salas." (desligado). (PRF-20)
10. The seção "Seus dados" SHALL ter a linha "Privacidade e exclusão" com o espaço usado em MB (Geist Mono), que abre a tela Seus dados. (PRF-21)
11. IF ler o perfil falhar THEN o sistema SHALL mostrar o erro "Não deu para abrir seu perfil." com a ação "Tentar de novo". (PRF-22)

**Independent Test**: Abrir Perfil, trocar para Escuro e ver o app escuro e o toast; desligar "Meu nome"; reabrir o app e ver tema escuro e switch desligado.

---

### P1: Nome nas salas ⭐ MVP

**User Story**: Como cantor, quero que o Mestre não veja meu nome quando eu desligar "Meu nome", para participar sem me identificar.

**Why P1**: RF62 é Must.

**Acceptance Criteria**:

1. WHILE "Meu nome" estiver ligado, WHEN a pessoa pede para entrar numa sala THEN o sistema SHALL enviar o nome salvo, sem abrir a folha de nome. (PRF-23)
2. WHILE "Meu nome" estiver desligado, WHEN a pessoa pede para entrar numa sala THEN o Mestre SHALL ver o pedido como "Cantor sem nome". (PRF-24)
3. WHILE "Meu nome" estiver desligado, WHEN a pessoa cria uma sala THEN quem entra SHALL ver a sala como "Sala de Mestre sem nome". (PRF-25)
4. The app SHALL nunca enviar a foto de perfil a outro aparelho. (PRF-26)

**Independent Test**: Com dois aparelhos (loopback), desligar "Meu nome" e pedir entrada; o Mestre vê "Cantor sem nome".

---

### P1: Apagar tudo deste aparelho ⭐ MVP

**User Story**: Como pessoa que vai deixar o app ou passar o celular adiante, quero apagar meu perfil e tudo que o Cantaê guardou, sem chance de fazer isso sem querer.

**Why P1**: RF61 e RNF-SEC-09 são Must; ação irreversível exige confirmação reforçada.

**Acceptance Criteria**:

1. The tela Seus dados SHALL ter "‹ Perfil" no topo, o título "Seus dados", a ação "Apagar perfil e tudo deste aparelho" (destrutiva tonal) e nenhuma ação primária verde. (PRF-27)
2. WHEN a pessoa toca "Apagar perfil e tudo deste aparelho" THEN o sistema SHALL abrir a 1ª confirmação "Apagar tudo deste aparelho?", com o texto "Seu perfil, suas músicas e tudo que o Cantaê guardou neste aparelho vão sumir. Não dá para desfazer." e as ações "Cancelar" e "Continuar". (PRF-28)
3. WHEN a pessoa toca "Continuar" THEN o sistema SHALL abrir a 2ª confirmação "Última confirmação", com a lista do que some (perfil e foto, preferências, músicas e faixas, letras, histórico de ensaios, temporários), o campo "Digite APAGAR" e a ação "Apagar definitivamente". (PRF-29)
4. WHILE o campo não contiver exatamente "APAGAR", o sistema SHALL manter "Apagar definitivamente" desabilitado. (PRF-30)
5. WHEN a pessoa toca "Cancelar" ou fecha qualquer das confirmações THEN o sistema SHALL não apagar nada. (PRF-31)
6. WHEN a pessoa toca "Apagar definitivamente" THEN o sistema SHALL apagar todas as linhas do banco, a pasta de faixas, a foto e os temporários do app. (PRF-32)
7. WHEN a exclusão termina THEN o sistema SHALL abrir o passo 1 do onboarding, sem voltar para telas anteriores. (PRF-33)
8. WHEN o onboarding é concluído depois de apagar THEN o sistema SHALL ter um id de aparelho diferente do anterior e uma Biblioteca vazia. (PRF-34)
9. IF a exclusão falhar no meio THEN o sistema SHALL mostrar o toast "Não deu para apagar tudo. Tente de novo." e manter a ação disponível. (PRF-35)
10. WHEN a pessoa repete a exclusão depois de uma falha THEN o sistema SHALL apagar o que sobrou e concluir como em PRF-33. (PRF-36)
11. IF houver uma sala ativa THEN o sistema SHALL sair dela (ou encerrá-la, se for o Mestre) antes de apagar. (PRF-37)
12. WHILE a exclusão estiver em andamento, o sistema SHALL mostrar "Apagando…" e ignorar novos toques nas ações. (PRF-38)

**Independent Test**: Com uma música importada e foto, apagar tudo digitando APAGAR; o app volta ao passo 1; depois do onboarding a Biblioteca está vazia e a pasta de faixas não existe ou está vazia.

---

### P2: Foto de perfil

**User Story**: Como cantor, quero pôr uma foto no meu perfil, para reconhecer meu aparelho de relance.

**Why P2**: RF56 é Should.

**Acceptance Criteria**:

1. WHEN a pessoa toca "Escolher foto" e escolhe uma imagem válida THEN o sistema SHALL copiar a imagem para a pasta do app e mostrá-la no avatar. (PRF-39)
2. IF a imagem não for JPG, PNG ou HEIC ou tiver mais de 10 MB THEN o sistema SHALL não trocar a foto e mostrar o toast "Escolha uma foto JPG, PNG ou HEIC de até 10 MB.". (PRF-40)
3. WHEN a pessoa cancela a escolha THEN o sistema SHALL manter a foto anterior, sem toast. (PRF-41)
4. WHILE houver foto, a edição SHALL oferecer "Remover foto"; WHEN tocada THEN o sistema SHALL apagar o arquivo e voltar a mostrar a inicial. (PRF-42)
5. WHEN a pessoa troca de foto THEN o sistema SHALL apagar o arquivo da foto anterior. (PRF-43)

**Independent Test**: Escolher uma PNG de 1 MB e vê-la no avatar; tentar um PDF e ver o toast; remover e ver a inicial.

---

### P2: Naipe padrão

**User Story**: Como cantor, quero registrar meu naipe padrão, para ele aparecer no meu perfil.

**Why P2**: RF57 é Should.

**Acceptance Criteria**:

1. WHEN a pessoa escolhe um naipe na grade THEN o sistema SHALL marcá-lo como único selecionado; WHEN toca o naipe já selecionado THEN o sistema SHALL desmarcá-lo. (PRF-44)
2. The naipe padrão SHALL aparecer no card de perfil como cor + nome do naipe. (PRF-45)

**Independent Test**: Escolher Tenor no onboarding, ver "Tenor" no card de perfil; desmarcar na edição e ver "Sem naipe padrão".

---

### P2: Espaço usado

**User Story**: Como cantor com celular cheio, quero ver quanto espaço o Cantaê ocupa e com quê, para decidir o que apagar.

**Why P2**: RF59 é Should.

**Acceptance Criteria**:

1. The tela Seus dados SHALL mostrar o total em MB com uma casa decimal (Geist Mono), um `StorageBar` e a legenda com Faixas de áudio, Letras e histórico, Foto e Temporários, cada uma em MB. (PRF-46)
2. WHILE o espaço estiver sendo calculado, o sistema SHALL mostrar "Calculando…" no lugar dos números, com a ação de apagar disponível. (PRF-47)
3. IF o cálculo falhar THEN o sistema SHALL mostrar "Não deu para calcular o espaço." no card, com a ação de apagar disponível. (PRF-48)
4. The cálculo SHALL rodar fora da thread de interface. (PRF-49)

**Independent Test**: Com 12,4 MB de faixas e banco de 0,3 MB, ver "12,7 MB" e as quatro categorias na legenda.

---

## Edge Cases

- IF o nome tiver só espaços THEN o sistema SHALL tratá-lo como vazio (PRF-05).
- WHEN a pessoa cola um nome com mais de 40 caracteres THEN o sistema SHALL manter os primeiros 40 (PRF-06).
- IF o arquivo da foto sumir da pasta do app THEN o sistema SHALL mostrar a inicial no avatar, sem erro. (PRF-50)
- The telas Onboarding, Perfil e Seus dados SHALL funcionar nos temas claro e escuro, com fonte a 130 % em 360 dp, alvos ≥ 44 dp e o leitor de tela anunciando switch, segmentos e grade de naipe com seu estado. (PRF-51)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| PRF-01 | P1: Primeiro uso | Execute | Implemented |
| PRF-02 | P1: Primeiro uso | Execute | Implemented |
| PRF-03 | P1: Primeiro uso | Execute | Implemented (exact text: `test/presentation/screens/onboarding/onboarding_screen_test.dart:134-139`) |
| PRF-04 | P1: Primeiro uso | Execute | Implemented |
| PRF-05 | P1: Primeiro uso | Execute | Implemented |
| PRF-06 | P1: Primeiro uso | Execute | Implemented |
| PRF-07 | P1: Primeiro uso | Execute | Implemented |
| PRF-08 | P1: Primeiro uso | Execute | Implemented |
| PRF-09 | P1: Primeiro uso | Execute | Implemented |
| PRF-10 | P1: Primeiro uso | Execute | Implemented |
| PRF-11 | P1: Primeiro uso | Execute | Implemented |
| PRF-12 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-13 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-14 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-15 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-16 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-17 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-18 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-19 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-20 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-21 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-22 | P1: Perfil e Preferências | Execute | Implemented |
| PRF-23 | P1: Nome nas salas | Execute | Implemented |
| PRF-24 | P1: Nome nas salas | Execute | Implemented |
| PRF-25 | P1: Nome nas salas | Execute | Implemented |
| PRF-26 | P1: Nome nas salas | Execute | Implemented |
| PRF-27 | P1: Apagar tudo | Execute | Implemented |
| PRF-28 | P1: Apagar tudo | Execute | Implemented (exact text: `test/presentation/screens/privacy/your_data_screen_test.dart:171-176`) |
| PRF-29 | P1: Apagar tudo | Execute | Implemented |
| PRF-30 | P1: Apagar tudo | Execute | Implemented |
| PRF-31 | P1: Apagar tudo | Execute | Implemented |
| PRF-32 | P1: Apagar tudo | Execute | Implemented |
| PRF-33 | P1: Apagar tudo | Execute | Implemented |
| PRF-34 | P1: Apagar tudo | Execute | Implemented |
| PRF-35 | P1: Apagar tudo | Execute | Implemented |
| PRF-36 | P1: Apagar tudo | Execute | Implemented |
| PRF-37 | P1: Apagar tudo | Execute | Implemented |
| PRF-38 | P1: Apagar tudo | Execute | Implemented |
| PRF-39 | P2: Foto de perfil | Execute | Implemented |
| PRF-40 | P2: Foto de perfil | Execute | Implemented |
| PRF-41 | P2: Foto de perfil | Execute | Implemented |
| PRF-42 | P2: Foto de perfil | Execute | Implemented |
| PRF-43 | P2: Foto de perfil | Execute | Implemented |
| PRF-44 | P2: Naipe padrão | Execute | Implemented |
| PRF-45 | P2: Naipe padrão | Execute | Implemented |
| PRF-46 | P2: Espaço usado | Execute | Implemented |
| PRF-47 | P2: Espaço usado | Execute | Implemented |
| PRF-48 | P2: Espaço usado | Execute | Implemented |
| PRF-49 | P2: Espaço usado | Execute | Implemented |
| PRF-50 | Edge cases | Execute | Implemented |
| PRF-51 | Edge cases | Execute | Implemented |

**Coverage:** 51 total, 51 mapped to tasks, 0 unmapped

---

## Implicit-requirement sweep

| Dimension | Resolution |
| --- | --- |
| Input validation & bounds | Nome 1–40 sem espaços nas pontas (PRF-05/06); foto JPG/PNG/HEIC ≤ 10 MB (PRF-40); "APAGAR" exato (PRF-30). |
| Failure / partial-failure | Salvar perfil (PRF-10), ler perfil (PRF-22), cálculo de espaço (PRF-48), exclusão parcial (PRF-35/36). |
| Idempotency / retry | Repetir a exclusão apaga o que sobrou (PRF-36); toques repetidos ignorados durante a exclusão (PRF-38). |
| Auth boundaries | N/A because o perfil é local e não autentica nada; a foto nunca sai do aparelho (PRF-26). |
| Concurrency / ordering | Sair da sala antes de apagar (PRF-37); cálculo fora da UI (PRF-49). |
| Data lifecycle | Exclusão total (PRF-32), foto antiga apagada ao trocar/remover (PRF-42/43), id novo depois de apagar (PRF-34). |
| Observability | N/A because não há telemetria; falhas ficam nos códigos de `StorageFailure`. |
| External-dependency failure | Seletor de arquivo cancelado (PRF-41) ou imagem inválida (PRF-40). |
| State-transition integrity | Onboarding só sem nome (PRF-01/02); depois de apagar, só o onboarding (PRF-33). |

---

## Success Criteria

- [ ] Do primeiro toque à Biblioteca em até 3 telas, sem rede.
- [ ] Depois de "Apagar definitivamente", nenhum arquivo do Cantaê fica no banco, na pasta de faixas nem nos temporários.
- [ ] Tema e "Meu nome" sobrevivem a fechar e abrir o app.
