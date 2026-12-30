# Cantaê — Especificação de telas

> Especificação por tela, alinhada ao canvas "Cantaê — UX/UI" e às seções 5–7 do PRD de UX/UI.
> Componentes citados estão em `COMPONENTS.md`. Regras gerais em `UI_GUIDELINES.md`.
> Studio (corte de áudio): requisitos em `prd-cantae-studio-corte-audio.md`; estados e textos da tela em §6.18.

## Mapa de navegação

```
Onboarding (sem nome salvo; passos 1 → 2 → 3)
  → Barra inferior com 3 abas: Biblioteca · Ensaiar · Perfil
       Biblioteca (aba)
       → Nova música → Detalhe da música
       → Importar pacote (.cantae) → Detalhe da música importada
       → Detalhe da música
            → Faixas (Enviar faixa)
            → Studio · Alinhamento · Editor de letra · Histórico
            → Modo solo
            → Criar sala (a partir da música)
       Ensaiar (aba)
       → Criar sala → Sala do Mestre
       → Entrar em sala → Tela do Cantor | Tela do Visitante
       Perfil (aba)
            → Editar perfil
            → Seus dados (Privacidade e exclusão)
                 → Apagar tudo → Onboarding passo 1, sem voltar
Sala do Mestre ⇄ Tela do Cantor (Passar mestre: quem passa vai para o Cantor, quem recebe para o Mestre)
Encerrar/Sair de sala → Biblioteca
```

Sem nome salvo, qualquer rota abre o Onboarding; com nome, o Onboarding abre a Biblioteca. Backup local entra no Perfil quando a tela 6.14 existir. Importar `.cantae` (§6.15) abre pela Biblioteca; Exportar, pelo Detalhe da música (§6.3).

**Barra inferior** (`UI_GUIDELINES.md` §2.2, issue #9): aparece só nas 3 telas de aba. Some nas telas abertas a partir delas (Detalhe, Faixas, Studio etc.), nas salas e no Onboarding; voltar até a raiz da aba faz a barra voltar. Tocar na aba já ativa volta ao começo dela. Cada aba guarda onde estava.

Legenda: **[P]** ação primária · **[S]** secundária · **[D]** destrutiva · **Tema** = tem versão escura projetada.

## Regras de layout comuns a todas as telas

Decididas na reformulação do frontend (issues #8, #14 e #16) e verificadas no protótipo clicável (https://claude.ai/artifact/4uJJJ9QAahUjQyBhCkyBaQ).

- **Três zonas:** topo (navegação e estado) · área que rola (conteúdo) · rodapé fixo (ações). O rodapé nunca rola junto: a ação principal fica sempre visível, a 1 toque (`FUNDAMENTOS_UX.md`, métrica M1).
- **Sem altura fixa.** O layout usa o espaço que o aparelho dá. A área útil real de um celular fica entre 640 e 700 de altura com as barras do sistema.
- **Cartões dentro da área que rola não encolhem.** Eles têm a altura do próprio conteúdo; quem rola é a área, não o cartão.
- **Linhas quebram com a fonte.** Com fonte grande, botões, selos e números de uma linha de lista descem para a linha de baixo. O texto nunca é cortado nem quebrado no meio da palavra.
- **Rodapé com dois botões:** lado a lado enquanto os rótulos cabem; senão, empilhados com a ação principal embaixo (`COMPONENTS.md`, `FooterButtonPair`).
- **Limites de crescimento da fonte:** títulos até 1,6×; rótulos da barra inferior até a maior escala em que os três cabem inteiros (`DESIGN_SYSTEM.md` §3); selos de naipe e números grandes (código da sala, tempos do seletor) até 1,3×; o resto acompanha a fonte do sistema até 2×.
- **Toast:** no alto da tela nas telas de ensaio (salas e Modo solo), para não cobrir os controles na zona do polegar; nas demais, acima do rodapé, sem cobri-lo (`COMPONENTS.md`, `Toast`).
- **Naipe sempre com cor, letra e nome.** No seletor de naipe, o nome completo (Soprano, Contralto…) aparece abaixo da letra.
- **Verificação de cada tela:** 320×640, 360×640, 390×844 e 600×960, com fonte em 100%, 130% e 200%, nos dois temas.

---

## 6.1 Onboarding (passos 1 a 3)
- **Quando:** ao abrir o app sem nome salvo (primeira vez ou depois de apagar tudo). Com nome salvo, abre a Biblioteca.
- **Topo, em todos os passos:** progresso em 3 barras (as feitas em `accent`) + "Passo N de 3" (mono).
- **Passo 1:** título "Tudo fica neste aparelho"; texto "Você não precisa de conta nem de nuvem. Suas músicas e seu perfil ficam só neste celular, e a sua foto não sai dele." Rodapé: [P] Continuar.
- **Passo 2:** título "Como o grupo vai te chamar?"; card com avatar (inicial ou foto), [T] "Escolher foto (opcional)" (e "Remover foto" quando há foto), campo "Nome de exibição"; "Naipe padrão (opcional)" com grade 2×2 de `ChoiceTile` (Soprano, Contralto, Tenor, Baixo; nenhum escolhido; tocar o escolhido desmarca). Rodapé: [S] Voltar · [P] Continuar.
- **Passo 3:** título "Nas salas"; `CantaeSwitch` "Mostrar meu nome nas salas" (ligado); nota "Desligado, o Mestre vê "Cantor sem nome" quando você pede para entrar. Dá para mudar depois no Perfil." Rodapé: [S] Voltar · [P] Começar.
- **Validação:** nome de 1 a 40 caracteres, sem contar espaços nas pontas; com o nome vazio, Continuar fica desabilitado com a dica "Digite seu nome para continuar.".
- **Voltar:** Voltar e o voltar do sistema recuam um passo mantendo o que foi digitado; só o passo 1 sai do app.
- **Rolagem:** cada passo abre no topo, mesmo que o anterior tenha sido rolado.
- **Foto:** JPG, PNG ou HEIC até 10 MB; outra escolha mostra o toast "Escolha uma foto JPG, PNG ou HEIC de até 10 MB."; cancelar não muda nada.
- **Estados:** salvando (Começar com carregamento, Voltar desabilitado); falha ao salvar: fica no passo 3 com o toast "Não deu para salvar. Tente de novo.". Sem estados de rede.

## 6.2 Biblioteca — Tema (aba)
- **Topo:** "Nova música" e "Importar" (NavPills) na linha de cima, à direita; em tela estreita ou fonte grande, quebram de linha. Com a biblioteca vazia, só "Importar" (a ação de criar é "Cadastrar primeira música", §6.2b). O título "Biblioteca" vem embaixo, com a largura toda. Sem avatar: o Perfil é uma aba.
- **Conteúdo (uma só área que rola, abaixo do título):** `SearchField`; `SegmentedControl` Todas / Criadas / Recebidas (os segmentos quebram de linha se não couberem); contagem ("1 música", "5 músicas", plural localizado, número em mono) + ordenação (desce para baixo da contagem quando não cabe ao lado); lista de `SongRow` (título em até 2 linhas; com fonte grande, os selos de naipe descem para baixo do título). O último ensaio aparece destacado.
- **Rodapé:** sem rodapé de ações; "Entrar em sala" e "Criar sala" ficam na aba Ensaiar (§6.2c). Abaixo, a barra inferior.
- **Estados:**
  - *Populada* (padrão).
  - *Vazia* (ver 6.2b).
  - *Carregando* — esqueleto de 5 linhas.
  - *Filtro sem resultado* — "Nada encontrado para “…”" + "Limpar busca".
- **Feedback:** filtro aplica na hora; tocar em música abre o Detalhe.

## 6.2b Biblioteca vazia
- `EmptyState`: "Nenhuma música ainda" + frase.
- [P] Cadastrar primeira música (abre "Nova música", §6.4) · [S] Abrir pacote .cantae.
- Card inferior: "Tem ensaio rolando por perto?" + "Entrar em sala" (abre a aba Ensaiar).

## 6.2c Ensaiar (aba)
- **Topo:** título "Ensaiar" + "Ensaie com o grupo no mesmo Wi‑Fi. Cada um ouve o próprio naipe no fone."
- **Conteúdo:** "Salas neste Wi‑Fi" com `StatusPill` "Procurando…" (região viva) e um `RoomTile` por sala (Mestre e música, **sem código**). Tocar numa sala abre "Entrar em sala" (§6.8) com ela escolhida. Abaixo: "Toque numa sala e digite o código que aparece na tela do Mestre."
- **Rodapé (zona do polegar):** [S] Entrar com código · [P] Criar sala. Abaixo, a barra inferior.
- **Estados:** procurando; sem salas ("Nenhuma sala neste Wi‑Fi" + "Procurar de novo"); sem permissão de rede local (banner "Sem acesso à rede local" + "Abrir ajustes"). Os mesmos textos de §6.8.

## 6.3 Detalhe da música
- **Topo:** ‹ Biblioteca · Exportar.
- **Exportar:** cria o pacote `<nome>.cantae` e abre o menu Compartilhar do sistema. Enquanto prepara, a pílula mostra "Preparando pacote…", desativada, como região viva, e ignora toques. Música sem faixa: toast "Adicione uma faixa antes de exportar.". Falha: toast "Não deu para criar o pacote. Tente de novo." e o menu não abre. Fechar o menu sem escolher não mostra toast.
- **Cabeçalho:** título, "Autor · duração · origem".
- **Banner warning (condicional):** rascunho do Studio pendente → "Retomar corte" / "Descartar" (Descartar pede confirmação).
- **Naipes:** uma linha por naipe padrão que tem faixa, na ordem Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo; um naipe dividido aparece como "Soprano 1" e "Soprano 2" (selos S1 e S2), no lugar do naipe; depois os naipes extras, com selo neutro e a inicial. Abaixo, uma linha "Enviar faixa" abre "Faixas" (§6.4), onde "Adicionar naipe" escolhe o naipe.
- **Preparar:** Cortar áudio no Studio › · Alinhar entradas › · Sincronizar letra (3 de 5) › · Ensaios anteriores (7) ›.
- **Rodapé:** [S] Ensaiar só · [P] Ensaiar em grupo.
- **Papéis:** Cantor que recebeu a música vê versão somente leitura: sem "Preparar" nem "Enviar faixa"; mantém "Ensaiar só" e uma seção "Ensaios" só com "Ensaios anteriores (N)" (o histórico vale para todos os papéis, PRD UX §6.16).
- **Estados:** completa (ao menos uma faixa de naipe), incompleta (só playback ou nenhuma faixa: "Incompleta"), rascunho pendente.

## 6.4 Nova música / Faixas
- **Entradas:** "Cadastrar primeira música" (Biblioteca vazia) abre "Nova música". "Enviar faixa" no Detalhe, no Modo solo e no Alinhamento abre "Faixas" da música.
- **Topo:** ‹ Biblioteca (nova) ou ‹ nome da música. Título "Nova música" ou "Faixas".
- **Campos:** Nome (obrigatório, até 80) e Autor (opcional, até 80). O limite aparece no campo.
- **Naipes:** uma linha por naipe padrão que tem faixa (Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo, nessa ordem), depois os naipes extras, depois [S] "Adicionar naipe". Música nova começa sem linhas de naipe. Cada linha tem selo, nome e uma linha de estado:
  - "Sem faixa";
  - "Conferindo arquivo…";
  - nome do arquivo · tamanho em mono ("12,4 MB");
  - "Faixa salva", para faixas antigas sem nome de arquivo.
- **Ações por linha:** "Escolher arquivo", ou "Trocar" e "Remover". Trocar ou remover uma faixa já salva pede `ConfirmSheet`. A faixa trocada entra com atraso zero.
- **Divisões:** um naipe padrão inteiro tem "Dividir em 1 e 2": a linha vira "Soprano 1" (com o arquivo que tinha) e "Soprano 2" (sem faixa). Um naipe é inteiro ou dividido, nunca os dois. "Soprano 1" tem "Juntar divisões" enquanto "Soprano 2" não tem arquivo; juntar volta à linha inteira com o arquivo de "Soprano 1". Remover a faixa de uma divisão mantém a linha. Naipes extras e Playback não se dividem. Uma divisão não aceita arrastar arquivo.
- **Playback:** linha "Playback (opcional)", sem selo, com as mesmas ações.
- **Adicionar naipe:**
  - A folha mostra primeiro "Naipes padrão" (os que ainda não estão na lista); escolher um acrescenta a linha e abre o seletor de arquivos. Cancelar o seletor tira a linha de novo.
  - Depois vêm "Naipes já criados" e o campo "Novo naipe" + "Criar naipe". O nome tem até 24 caracteres e não repete um naipe padrão (incluindo Mezzo-soprano e Barítono), "Playback" ou um naipe extra já existente.
  - Com 4 extras, a folha troca a parte de extras por "Até 4 naipes extras por música."; o botão só fica desabilitado quando também não sobra naipe padrão.
  - Naipe extra e naipe padrão sem arquivo têm "Tirar naipe". Remover a faixa de um naipe padrão tira a linha.
- **Rodapé:** [P] Salvar música. Fica desabilitado com nome inválido ou arquivo em conferência, e mostra andamento enquanto salva. Ao salvar, abre o Detalhe.
- **Estados:**
  - *Carregando*.
  - *Música não encontrada*: EmptyState + "Voltar à Biblioteca".
  - *Erro de leitura*: banner + "Tentar de novo".
  - *Música recebida*: só leitura, com banner explicando o motivo e sem ações nem "Salvar música".
  - *Arquivo recusado*: mensagem na linha ("Este arquivo não é um áudio aceito (MP3, M4A ou WAV).", "Arquivo maior que 100 MB.", "Não foi possível ler este arquivo.").
  - *Seletor indisponível*: banner "Não foi possível abrir os arquivos.".
  - *Falha ao salvar*: banner "Não foi possível salvar a música. Tente de novo.". As escolhas continuam na tela.
  - *Alterações não salvas*: sair pede confirmação.

## 6.5 Alinhamento de faixas
- **Topo:** ‹ nome da música. Título "Alinhar entradas" + instrução "Ajuste o atraso de entrada de cada naipe. Desligue o som das faixas que você não quer ouvir no teste.".
- **Conteúdo:** uma `TrackAlignRow` por faixa: os naipes padrão na ordem Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo (divisões em seguida, "Soprano 1" antes de "Soprano 2"), e depois os naipes extras (selo neutro e nome).
- **Som de cada faixa:** um botão `ListenToggle` por faixa, "Ouvir" ou "Mudo", liga e desliga o som da faixa no teste em um toque (leitor de tela: switch "Som de Tenor"). Não há solo no alinhamento. Mudo é estado de teste, nunca salvo; faixa muda tem o nome em `text2`. Com todas mudas, o loop continua em silêncio.
- **Tempo de cada faixa:** embaixo da onda, `posição / duração` da própria faixa em mono (`0:03.9 / 3:13.8`), já descontado o atraso; antes de a faixa entrar, "entra em 0:00.8" ao lado. Sem teste tocando, a posição é a do Início do trecho; ao parar, volta para ele. Faixa muda esmaece a onda; o tempo continua legível. Leitor de tela: "Tempo de Tenor: 0:03.9 de 3:13.8" (ou "…: entra em 0:00.8"), sem região viva.
- **Onda:** representa o trecho Início–Fim de "Testar trecho" (legenda "As ondas acima mostram este trecho." abaixo dos campos). As barras começam onde a faixa entra no trecho; uma agulha corre durante o teste, com a parte já tocada em `accent` e o resto em `text3`. A cada atualização de posição só o tempo e a agulha se redesenham.
- **Campos de tempo:** atraso de cada faixa e "Testar trecho" (Início/Fim) são `TimeCodeField.compact`: teclado numérico, máscara `mm:ss.s` preenchida da direita, enviam ao confirmar ou ao sair do campo (tocar fora também sai). Tempo inválido ou recusado volta ao anterior e mostra "Tempo inválido." abaixo do campo. Em "Testar trecho", um Início no Fim ou depois dele empurra o Fim junto (mesmo tamanho de trecho, até o fim da música), e um Fim depois da música vira o fim da música. O voltar do sistema com um campo em edição envia o valor antes e pede confirmação se houver alteração. Atraso e botão de som descem juntos para baixo do nome quando o nome não caberia inteiro ao lado deles (o botão vai para baixo do atraso se os dois não couberem lado a lado); com fonte grande, Início/Fim ficam um sobre o outro.
- **Rodapé:** [S] Ouvir em loop · [P] Salvar atrasos (toast "Atrasos salvos").
- **Estados:**
  - *Sem faixas*: EmptyState que leva ao Studio ou ao upload.
  - *Testando*: player ativo, botão vira "Parar".
  - *Alterações não salvas*: sair pede confirmação.

## 6.6 Editor de letra
- **Pré‑condição:** ao menos uma faixa cadastrada; caso contrário, banner warning "Sem faixas para ouvir" com ação "Alinhar faixas" e "Ouvir com a letra" desabilitado. Digitar, editar e salvar a letra continuam liberados.
- **Topo:** Voltar · "Ouvir com a letra" (vira "Parar de ouvir" no modo de marcação). Título "Letra" + "3 de 5 marcadas" (números em mono, região viva).
- **Conteúdo:** grupo de `LyricLineRow`: tempo (mono, "—" se não marcado), texto, selo do naipe + "Naipe · dinâmica", "Editar" (expande na própria linha). Expandida, o naipe é um botão "Naipe: Contralto" que abre uma folha com os 6 naipes padrão e "Nenhum". A linha atual aparece destacada. "+ Acrescentar linha".
- **Rodapé (editando):** [P] Salvar letra.
- **Rodapé (marcando):** card "Próxima: … 0:21.8" (ou "Todas as linhas marcadas") · [P] Marcar agora · [S] Pausar/Continuar · [S] Salvar letra. Marcação fora de ordem mostra banner "Marcação recusada".
- **Estados:** carregando, não encontrada, erro ao abrir (banner + "Tentar de novo"), vazio (sem linhas, sem rodapé; ação "Acrescentar linha"), editando, marcando (tocando), marcando (pausado: "Continuar" retoma de onde parou, "Marcar agora" desabilitado), erro ao tocar as faixas (banner, edição continua), erro ao salvar (banner, alterações mantidas). Sair com alterações não salvas abre `ConfirmSheet`; sair para o áudio.

## 6.7 Criar sala
- **Antes de tudo:** sem nome salvo, folha "Como você quer aparecer na sala?" (campo "Seu nome", 1–40 caracteres, [P] Salvar nome). Fechar a folha volta à tela que abriu Criar sala (aba Ensaiar ou Detalhe).
- **Topo:** Cancelar · StatusPill `synced` "Visível neste Wi‑Fi" (sem o nome da rede: ler o nome do Wi‑Fi exige permissão de localização no Android).
- **Conteúdo:** `RoomCodeDisplay` (4827, Copiar); seção "Música": nome da música e "Trocar", ou "Nenhuma música escolhida" e "Escolher música" (folha "Música da sala" com a biblioteca e "Sem música"); seção "Pedindo para entrar · N" com `JoinRequestRow` por pessoa ("quer entrar como Cantor" / "quer entrar como Visitante"; um pedido de Cantor também tem "Aprovar como visitante"); seção "Na sala · N de 8" com "Você · Mestre" e quem já entrou (`RoomPersonRow`).
- **Rodapé:** [P] Começar a conduzir → Sala do Mestre (§6.9). Desativado até a sala estar pronta.
- **Limite:** 8 pessoas além do Mestre (RF26; o canvas mostrava 30). Com 8, "Aprovar" fica desativado e cada pedido mostra "Sala cheia: 8 de 8."
- **Música:** opcional. Vinda do Detalhe ("Ensaiar em grupo"), já escolhida; vinda da aba Ensaiar, nenhuma.
- **Sair:** Cancelar ou voltar pelo sistema, de volta a quem abriu (aba Ensaiar ou Detalhe). Sem ninguém na sala nem pedindo, encerra direto; com alguém, `ConfirmSheet` "Encerrar sala?" ("Continuar na sala" / "Encerrar sala").
- **Estados:**
  - *Gerando código* (indicador + "Gerando código").
  - *Aguardando participantes* (sem pedidos nem pessoas: "Ninguém pediu para entrar ainda").
  - *Sem permissão de rede local* (banner error "Sem acesso à rede local" + "Abrir ajustes").
  - *Falha ao criar* (banner error "Não foi possível criar a sala." + "Tentar de novo").

## 6.8 Entrar em sala
- **Entrada:** "Entrar com código" ou um `RoomTile` na aba Ensaiar (§6.2c).
- **Antes de tudo:** sem nome salvo, a mesma folha de nome de §6.7.
- **Topo:** ‹ Ensaiar. Título "Entrar em sala".
- **Conteúdo:** card com frase "Digite o código que aparece na tela do Mestre." (ou "…na tela de <Mestre>." com uma sala escolhida), `CodeInput` e [P] Entrar (ativo com 4 dígitos); banner de estado; "Salas neste Wi‑Fi" com `RoomTile`s (Mestre e música, **sem código**).
- **Código:** nunca anunciado no Wi‑Fi (NET-01); o cantor sempre digita o que vê na tela do Mestre. Tocar um `RoomTile` escolhe a sala e põe o foco no campo; "Entrar" pede só a ela. Sem sala escolhida, o app pede às salas encontradas, uma por vez, até uma aceitar o código.
- **Rodapé:** "Entrar como" com o `SegmentedControl` "Cantor" / "Visitante" ("Cantor" ao abrir). Com "Visitante", a frase "Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar.". Enquanto o pedido espera, o controle fica desativado. Com fonte grande em tela estreita, o rodapé ocupa no máximo metade da tela e rola (o controle vem primeiro). Com o teclado aberto, o rodapé some e o card do código sobe: campo e "Entrar" ficam inteiros acima do teclado.
- **Estados (banner):**

| Estado | Título | Ação |
|---|---|---|
| buscando | — ("Procurando salas…" enquanto a lista está vazia) | — |
| nenhuma (10 s sem salas) | Nenhuma sala neste Wi‑Fi | Procurar de novo (no iOS, também a frase "Se você negou o acesso à rede local, libere nos ajustes." e "Abrir ajustes") |
| aguardando | Aguardando a Marina aprovar | Cancelar pedido |
| rejeitado | Entrada recusada | Escolher outra sala |
| cheia | Sala cheia (8 de 8) | Escolher outra sala |
| protocolo | Versão do app incompatível ("Atualize o Cantaê nos dois aparelhos.") | Escolher outra sala |
| sem resposta (60 s) | O Mestre não respondeu | Tentar de novo |
| conexão | Não foi possível falar com a sala | Tentar de novo |
| permissão (Android) | Sem acesso à rede local | Abrir ajustes |
| código inválido | Código não encontrado (borda de erro no campo) | Digitar de novo |
| mestre mudou (o Mestre passou o mestre com o pedido esperando, CTL-41) | A sala mudou de Mestre ("Peça para entrar de novo.") | Pedir para entrar de novo (pede de novo à mesma sala, agora do novo Mestre) |

- Durante "aguardando", o campo e os outros `RoomTile`s ficam desativados e o da sala do pedido tem borda `accent`. Aprovado, abre a Tela do Cantor (§6.10); aprovado como Visitante, abre a Tela do Visitante (§6.11).

## 6.9 Sala do Mestre — Tema
- **Layout:** sem barra inferior. Rodapé fixo com os controles; só a área entre o topo e o rodapé rola (cabeçalho, banners, "Pessoas / Letra", a lista ou a letra e, no fim, o painel do Mestre). Com 8 pessoas, a linha de loop e metrônomo (com as frases de desativado), "Silenciar" e "Iniciar para todos" continuam inteiros sem rolar, em 100 % e 130 %, nos quatro tamanhos. O rodapé ocupa o que sobra depois do topo, do botão de pedidos e de duas linhas da lista (a lista cede primeiro); só além disso rola dentro de si, com a ação primária à vista primeiro. Quando falta altura, a ordem de prioridade é: 1) a ação primária e "Silenciar", numa parte fixa do rodapé que nunca rola, em todo tamanho e escala; 2) o aviso de 25 min e "Manter aberta"; 3) "Trecho recusado", que vem para a vista quando aparece; 4) o botão de pedidos, que fica por último no bloco abaixo do topo e é o primeiro a rolar. O resto rola, nunca cortado: a parte do rodapé que rola guarda ao menos um alvo de toque (48) antes da lista. Com fonte em 200% e o aviso de 25 min, nas telas de 320 de largura até uns 760 de altura e em 360×640, a lista de pessoas cede ao rodapé: fica com menos de duas linhas (57 em 360×640) ou sem espaço (320×640), e ela e "Seu naipe" ficam fora de alcance até o Mestre tocar "Manter aberta", que volta a lista ao normal. Em 320×640 sobram só uns 45 para a lista e o rodapé juntos, e o rodapé fica com todos (33 de área útil). Em celular com menos de 700 de altura (modo compacto), "Silenciar" fica ao lado da ação primária, na mesma linha; a ação primária ocupa dois terços da linha.
- **Topo:** à esquerda, [D tonal] Encerrar, longe da ação primária (Fitts: evitar toque por engano no destrutivo); à direita, "Sala 4827" (código em Geist Mono). Logo abaixo, na largura toda e fora da área que rola, o botão "1 pedido para entrar" / "N pedidos para entrar" só com pedidos (região viva: o leitor de tela anuncia quando o número muda; abre a folha "Pedidos para entrar" com `JoinRequestRow`, cada um com "quer entrar como Cantor" / "quer entrar como Visitante"; um pedido de Cantor tem também "Aprovar como visitante"; sala cheia: "Sala cheia: 8 de 8.").
- **Cabeçalho:** nome da música (ou "Escolha a música do ensaio" + "Escolher música") + resumo: parado, "N de M prontos" (M = conectados + o Mestre), com "· Pedro ainda carregando" ou, com mais de um, "· Pedro e mais N ainda carregando"; "Tocando · 0:52 de 2:58"; "Pausado · 0:52 de 2:58". Números em Geist Mono. "Trocar música" (`SongChoiceSheet`) só parado ou pausado.
- **Corpo:** `SegmentedControl` "Pessoas / Letra" (a letra não tinha espaço fixo; PRD §6.9 pede a letra). "Pessoas": "Você · Mestre" e uma `ParticipantRow` por pessoa (naipe, com a divisão no nome e no selo, "Soprano 2" e S2, "Cantor · carregando / pronto / falha ao carregar / sem rede", latência em ms; o estado tem ícone além da cor: ✓ pronto, relógio carregando). Um Visitante aparece com o selo "V" e "Visitante · sem áudio / pediu áudio / carregando / pronto / falha ao carregar / sem rede". "Letra": `LyricView` com "Próxima é sua" para o naipe do Mestre, ou "Esta música não tem letra sincronizada.". Sem música, a lista mínima "Na sala · N de 8".
- **Pedido de áudio:** um Visitante que pede áudio fica "Visitante · pediu áudio" com "Recusar" e "Liberar áudio" logo abaixo, e o toast "Ana pediu áudio.". Liberar vale até ele sair, também nas próximas músicas.
- **Contagem:** "N de M prontos" conta só o Mestre e os Cantores; "Na sala · N de 8" e o limite de 8 contam os Visitantes.
- **Pessoas:** no topo, "Passar mestre" (`TonalButton`, também sem música) → `PassMasterSheet` com os Cantores conectados e com a música pronta (sem música, todos os Cantores conectados; Visitantes nunca), selo do naipe + nome; ninguém: "Ninguém pode receber agora. Só quem já carregou a música." → `ConfirmSheet` (ver Confirmações).
- **Loop na barra:** com o loop ligado, um `PlaybackProgress` só leitura sob o resumo mostra a região do trecho e "Repetindo trecho 0:41–1:12" (tempos em Geist Mono). Sem loop não há barra; o resumo já diz "Tocando · 0:52 de 2:58".
- **Painel do Mestre (ele também canta), no fim da área que rola:** "Seu naipe" (`NaipeSelector`, só os naipes da música, cada divisão como opção própria; com opções demais para uma linha, depois da escolha só o naipe escolhido + "Trocar"; "Escolha seu naipe" até escolher), `MixSlider`, com o metrônomo da sala ligado a linha "Metrônomo" (`MixTrackRow` com volume e o botão "Ouvir"/"Mudo"; só neste aparelho, começa em 100 %). "Silenciar" / "Voltar o áudio" fica no rodapé fixo, a um toque (DEC-1 da feature `telas-sala`).
- **Banner error "Metrônomo desligado":** "Não foi possível preparar o metrônomo." quando o clique não prepara neste aparelho; as vozes continuam.
- **Banner warning:** "<nome> está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador."
- **Aviso de 25 min:** aos 25 min sem atividade, banner warning "A sala fecha em 5 min sem atividade" (região viva) e o `TonalButton` "Manter aberta" logo abaixo (44 dp), fixos abaixo do topo, antes do botão de pedidos, fora da rolagem do rodapé: ficam inteiros em todo tamanho e escala. Qualquer ação do Mestre também tira o aviso.
- **Rodapé (de cima para baixo):**
  - "Trecho recusado" (banner error, "O fim do trecho precisa vir depois do início.") quando o fim marcado não fica depois do início; quando aparece, o rodapé rola até mostrá-lo inteiro;
  - com música, a linha de controles (`MasterRoomControls`): loop "Marcar início do loop" → "Marcar fim do loop" → "Desligar loop" (positivo) e "Metrônomo ♩ 72" (positivo quando ligado; toast "Metrônomo ligado para todos" / "Metrônomo desligado para todos"). Desativados, com a frase acima: "Inicie a música para marcar o loop." e "Esta música não tem andamento.";
  - "Silenciar" / "Voltar o áudio" (`TonalButton`, toggle, 56 de altura, ícone de alto-falante / alto-falante riscado), com a música carregada neste aparelho;
  - [P] Iniciar para todos / Pausar para todos / Continuar para todos, 56 de altura, com ícone (tocar; pausar em "Pausar para todos"), na largura toda. ("Encerrar" fica no topo, ver acima.) Desativado, com a frase acima: "Carregando a música neste aparelho", "Uma faixa desta música não abre neste aparelho." ou "Passando o mestre para Pedro…".
- **Passando o mestre:** até Pedro assumir (no máximo 10 s), iniciar/pausar, loop, metrônomo, "Trocar música"/"Escolher música" e "Passar mestre" ficam desativados com a frase "Passando o mestre para Pedro…". Se não der: o toast "Não deu para passar o mestre." e tudo volta.
- **Estados implementados:** sem música; preparando (este aparelho carregando, cantores carregando); pronto; tocando; pausado; em loop (início marcado, loop ligado, trecho recusado); metrônomo ligado, sem andamento e falha do clique; aviso de 25 min; passando o mestre; faixa que não abre neste aparelho (banner error com "Trocar música"); pedidos pendentes; participante degradado; participante sem rede (até 2 min).
- **Fim por inatividade:** aos 30 min sem atividade a sala fecha como em "Encerrar"; todos voltam à Biblioteca com "A sala fechou depois de 30 min sem atividade.".
- **Confirmações:** Encerrar (ConfirmSheet "Encerrar a sala?" / "Todos saem e o áudio para.", "Continuar na sala" / "Encerrar sala"); voltar pelo sistema pede o mesmo. Passar mestre (ConfirmSheet "Passar mestre para Pedro?" / "Pedro passa a controlar a sala. Você continua cantando.", "Continuar como mestre" / "Passar mestre").
- **Depois de passar o mestre:** quem passou vai para a Tela do Cantor (mesmo naipe e mix) com o toast "Pedro agora é o Mestre."; quem recebeu abre a Sala do Mestre (mesmo naipe e mix) com "Você agora é o Mestre.". O áudio não para.
- **Tela bloqueada:** notificação com a música e "Sala de Marina"; Pausar/Tocar = para todos. Depois de passar o mestre, "Sala de Pedro" em todos, e Tocar/Pausar para todos só no novo Mestre.

## 6.10 Tela do Cantor — Tema
- **Layout:** sem barra inferior. Topo e cabeçalho fixos; no meio, os banners e a letra (única área que rola); embaixo, painel fixo com naipe, mix e Silenciar, na zona do polegar. O nome da música usa `titleRoom`, menor que a linha atual da letra. A área da letra guarda sempre o cartão da linha atual inteiro: a altura medida da linha mais alta da música, na largura da área e na escala da fonte (a área não muda de tamanho a cada linha); o painel fica com o resto da tela depois do topo, do cabeçalho e desse mínimo, e só além disso rola dentro de si, com a barra de rolagem visível (Silenciar, a ação primária e o naipe à vista primeiro; sem naipe escolhido, as opções de naipe à vista primeiro, também sem rede; "Trocar" traz as opções para a vista). O cabeçalho que passaria de metade da tela rola dentro de si.
- **Acima de 130 %:** o nome da música e "Mestre: Marina" rolam junto com a letra; só o `PlaybackProgress` fica fixo acima dela. Quando falta espaço (640 de altura e 200 %, ou qualquer caso em que não caiba), os controles ganham: o naipe (escolhido + "Trocar", ou as opções) e "Silenciar" (e "Reconectar agora") ficam inteiros e a um toque, com a altura deles reservada primeiro; depois o mix ganha a altura de um mix inteiro acima deles, antes da letra (se nem isso couber, ele entra junto dos controles fixos), porque uma área de rolagem de 0 não dá para arrastar; o `PlaybackProgress` mostra só a barra (o leitor de tela continua dizendo "0:52 de 2:58"); a letra fica com o resto, rola por dentro e mantém à vista o topo das palavras da linha atual (não só o selo do naipe). Se essa sobra for menor que uma linha de letra (320 × 640 a 200 % sem rede), só o começo das palavras é garantido. Antes de escolher o naipe, as opções ganham o espaço e a letra pode ficar sem nenhuma linha: escolher o naipe é o próximo passo, e a letra volta depois da escolha. O mesmo layout compacto liga em qualquer tamanho e escala em que o painel normal precisaria rolar para mostrar um controle.
- **Telas baixas (menos de 700 de altura) ou fonte acima de 130 % — modo compacto:** a letra mostra só 1 linha anterior e rola sozinha para manter a linha atual inteira à vista, num cartão mais justo; o nome da música usa `listTitle`; os tempos do `PlaybackProgress` ficam nas pontas da barra, na mesma linha (até 130 %); o painel reduz os espaços, não mostra o rótulo "Seu naipe" e põe o mix em cima e o naipe logo acima de "Silenciar" e da ação primária, para que, se o painel rolar, o mix saia de vista antes do naipe; depois da escolha, as opções que cabem numa linha continuam todas à vista (trocar é um toque) e só viram o naipe escolhido + "Trocar" quando não cabem numa linha ou quando, medido, abertas fariam rolar até os controles fixos; nesse caso a letra cede (o topo da linha atual fica à vista), porque trocar de naipe a um toque vem antes da linha inteira; "Silenciar" fica no fim da linha do volume do "Metrônomo" quando ela aparece (até 130 %) e ao lado de "Reconectar agora" sem rede (que ocupa dois terços da linha). Os rótulos "Minha voz" e "Coro" continuam visíveis.
- **Topo:** Sair (ConfirmSheet "Sair da sala?" / "Seu áudio para.") · StatusPill Sincronizado / Conexão fraca / × Sem rede, na mesma linha.
- **Cabeçalho:** nome da música (antes dela, "Sala de Marina"); "Mestre: Marina"; `PlaybackProgress` só leitura (segue a sala, sem arrastar).
- **Naipe:** no painel fixo, "Seu naipe" com `NaipeSelector` (opções com pelo menos 56 dp de altura; só os naipes da música, cada divisão como opção própria, "Soprano 1" e "Soprano 2"; cada opção com a letra em cima e o nome completo embaixo; se as opções não couberem numa linha, sem escolha ficam em grade 2 × 2 ou uma embaixo da outra, e depois da escolha só o naipe escolhido + "Trocar", para a letra não perder espaço; toast "Naipe: Tenor" / "Naipe: Soprano 2"); "Escolha seu naipe" até escolher. A divisão escolhida é "minha voz" no mix; a outra divisão entra no coro.
- **Letra:** `LyricView` com "Próxima é sua" quando aplicável (a letra só marca os 6 naipes: quem está em "Soprano 2" vê como suas as linhas de "Soprano"; o selo, na cor do naipe, aparece **acima** da linha, antes de a pessoa cantar); sem letra com tempo, "Esta música não tem letra sincronizada.".
- **Loop:** com o loop da sala ligado, o `PlaybackProgress` mostra a região do trecho e "Repetindo trecho 0:41–1:12 · Mestre: Marina" (tempos em Geist Mono). Cada aparelho repete o trecho pelo próprio relógio.
- **Painel inferior:** "Seu naipe"; `MixSlider`; com o metrônomo da sala ligado, a linha "Metrônomo" (`MixTrackRow` com volume e o botão "Ouvir"/"Mudo"; só neste aparelho, começa em 100 %; "Silenciar" também cala o clique); Silenciar / Voltar o áudio (toggle, 56 de altura, ícone de alto-falante / alto-falante riscado, com toast "Áudio silenciado" / "Áudio de volta").
- **Banner error "Metrônomo desligado":** "Não foi possível preparar o metrônomo."; as vozes continuam.
- **Estados implementados:** aguardando o Mestre ("Aguardando o Mestre escolher a música"), carregando ("Carregando a música…"), falha ao carregar ("Não deu para carregar a música." + "Tentar de novo"), pronto, tocando, pausado, em loop, metrônomo ligado, falha do clique, conexão fraca, **sem rede com áudio continuando** (6.10b), volta falhou ("Não deu para voltar à sala." + [S] Sair · [P] Pedir para entrar de novo, que fecha a sala e abre Entrar em sala).
- **Novo Mestre:** quando outra pessoa recebe o mestre, o toast "Pedro agora é o Mestre." e "Mestre: Pedro"; a volta ao novo Mestre é sozinha, sem pedido. Quando este aparelho recebe, abre a Sala do Mestre com "Você agora é o Mestre.".
- **Saída:** "O Mestre encerrou a sala.", "A sala fechou depois de 30 min sem atividade." e "Não deu para voltar à sala." aparecem como toast na Biblioteca, onde a pessoa chega.
- **Tela bloqueada:** notificação com a música e "Sala de Marina"; Pausar/Tocar = silenciar ou voltar só neste aparelho.

## 6.10b Cantor — sem rede (escuro)
- StatusPill "× Sem rede".
- Card: "Seu áudio continua tocando" (pausado: "Seu áudio está pausado.") + "A faixa já está no aparelho. Pausas e loops do Mestre chegam quando a rede voltar." + "Reconectando… tentativa 3" (número em Geist Mono).
- Painel inferior com o naipe, o mix, "Silenciar" e [P] Reconectar agora (56 de altura; uma tentativa na hora).

## 6.11 Tela do Visitante — Tema
- **Topo:** Sair · `StatusPill` neutro "Visitante"; com conexão fraca ou sem rede, "Conexão fraca" / "× Sem rede", como no Cantor.
- **Cabeçalho:** nome da música e "Sala de Marina · tocando 0:52", "Sala de Marina · pausado 0:52" ou "Sala de Marina · parado" (tempo em Geist Mono, segue a posição da sala). Sem música: "Sala de Marina" e "Aguardando o Mestre escolher a música". Com o loop da sala: "Repetindo trecho 0:41–1:12".
- **Card de áudio (região viva):**
  - *Sem áudio*: "Você está sem áudio" + [P] Pedir áudio (a única ação primária da tela).
  - *Pedido enviado*: "Pedido enviado" + Cancelar pedido (tonal).
  - *Liberado*: banner success "Áudio liberado", com "Carregando a música…" até carregar, e o botão "Silenciar" / "Voltar o áudio" (toasts "Áudio silenciado" / "Áudio de volta"). Ouve todas as faixas no mesmo volume, sem naipe nem mix, e o clique quando o metrônomo da sala está ligado.
  - *Já tem a música* (todas as faixas no aparelho, mesmos hashes): "Áudio liberado" e "Você já tem esta música.", com "Silenciar".
  - *Falha*: banner error "Não deu para carregar a música." + "Tentar de novo".
- **Toasts:** "Marina aprovou você como Visitante." (pedido de Cantor aprovado como Visitante), "Marina não liberou o áudio." (pedido recusado; volta a "Você está sem áudio"), "Pedro agora é o Mestre.".
- **Letra:** `LyricView` seguindo a posição da sala, sem o destaque "Próxima é sua"; sem letra marcada, "Esta música não tem letra sincronizada.".
- **Sem controles:** nada de naipe, mix, metrônomo, loop ou reprodução.
- **Rodapé:** "Visitantes acompanham a letra. Só o Mestre controla a sala."
- **Sair:** `ConfirmSheet` "Sair da sala?" / "Você deixa de acompanhar o ensaio." com "Continuar na sala" / "Sair da sala"; confirmado, volta à Biblioteca.
- **Fim da sala:** o Mestre encerrou, 30 min sem atividade ou a volta falhou: Biblioteca com o mesmo aviso do Cantor.
- **Tela de bloqueio:** com o áudio tocando, a música e "Sala de Marina"; Pausar/Tocar silenciam ou devolvem o áudio só neste aparelho. Sem áudio, nada.
- **Estados implementados:** sem música; parado, tocando, pausado; em loop; sem letra; sem áudio; pedido enviado; liberado (carregando, tocando, silenciado); já tem a música; falha ao carregar; conexão fraca; sem rede.

## 6.12 Modo solo — Tema
- **Topo:** ‹ Voltar (→ Detalhe da música) · `StatusPill` neutro "Funciona offline". O texto não diz "Sozinha", para não supor o gênero de quem usa.
- **Conteúdo:**
  - título (nome da música) e autor;
  - banners de erro "Trecho recusado" e "Metrônomo desligado", logo abaixo do autor, na área que rola (no rodapé fixo, a 640 dp e 200 % empurravam "Pausar" para fora da tela). Um erro novo rola a lista até o banner, porque vem de um toque no rodapé;
  - letra compacta (`LyricView`: passada, atual, "Próxima"), ou "Esta música ainda não tem letra sincronizada";
  - "Mix por naipe": um `MixTrackRow` por faixa, incluindo o Playback, com volume e um botão `ListenToggle`, "Ouvir" ou "Mudo", que liga e desliga o som da faixa em um toque (leitor de tela: switch "Som de Tenor"). Faixa muda tem o nome em `text2`. Não há solo: para ouvir uma voz só, silencie as outras. Com o metrônomo ligado, também uma linha "Metrônomo", igual.
  - Em música criada por você e com andamento: "72 BPM · 4 tempos" + `TonalButton` "Ajustar andamento" (abre a `TempoSheet`).
- **Rodapé:** `PlaybackProgress` (arrastar busca ao soltar); linha 1: loop (tonal) · metrônomo (tonal); linha 2: [P] Tocar/Pausar. São duas linhas para as três ações caberem em 360 dp com a fonte a 130 %.
  - **Loop:** "Marcar início do loop" → "Marcar fim do loop" → "Desligar loop" (positivo), com a legenda "Repetindo trecho 0:41–1:12". Marcar só funciona tocando. Um fim antes do início mostra o banner "Trecho recusado".
  - **Metrônomo:**
    - **com andamento:** "Metrônomo ♩ 72" liga e desliga (positivo quando ligado). O clique segue tocar, pausar, arrastar e o loop, e continua soando quando as vozes estão mudas.
    - **sem andamento, música criada:** "Metrônomo" abre a `TempoSheet` "Andamento". Salvar grava na música, liga o metrônomo e mostra o toast "Andamento salvo".
    - **música recebida sem andamento:** botão desabilitado, com a frase "Música recebida: só quem criou pode definir o andamento."
    - **música recebida com andamento:** liga e desliga, mas não ajusta.
    - **falha ao preparar o clique:** banner "Metrônomo desligado", com "Não foi possível preparar o metrônomo."
    - **"ligar ao abrir":** com essa opção salva no andamento, a tela abre com o metrônomo ligado.
- **Estados:**
  - tocando, pausado, em loop e fim da música (o próximo "Tocar" recomeça do zero);
  - carregando;
  - não encontrada ("Voltar à Biblioteca");
  - erro de leitura ("Tentar de novo");
  - sem faixas (EmptyState "Esta música ainda não tem faixas" + "Enviar faixa");
  - falha ao carregar o áudio ("Tentar de novo").
  - Sem estados de rede. Sair da tela para o áudio e tira a notificação.
- **Segundo plano e tela bloqueada:**
  - A música continua com a tela bloqueada ou em outro app, com mix, loop e metrônomo valendo.
  - Notificação e tela bloqueada: nome da música, "Modo solo", Tocar/Pausar e a barra de posição (arrastar busca). Mesmo efeito dos controles da tela.
  - Fechar o app pela lista de recentes para o áudio.
  - Ligação ou outro app que toma o áudio: pausa tudo e não volta sozinho. Fone desconectado: pausa. Som curto de outro app: o volume abaixa e volta, sem pausar.
  - Ao voltar para a tela depois de uma pausa assim: botão "Tocar" e o toast "Música pausada: outro áudio começou" ou "Música pausada: fone desconectado" (uma vez).

## 6.13 Perfil e Preferências — Tema (aba)
- **Topo:** título "Perfil" (é uma aba: sem voltar; abaixo de tudo, a barra inferior). Sem ação primária: cada mudança salva sozinha, com toast.
- **Card de perfil:** avatar (foto ou inicial), nome, naipe padrão em cor + nome ("Sem naipe padrão" quando nenhum), [T] Editar. Quando uma palavra do nome ou do naipe não cabe ao lado do avatar (fonte grande), nome e naipe descem para baixo dele.
- **Aparência:** `SegmentedControl` Claro / Escuro / Sistema (Sistema quando nunca escolhido), aplicado ao app inteiro na hora, com o toast "Tema claro aplicado.", "Tema escuro aplicado." ou "Tema do sistema aplicado.". Frase de ajuda da opção: "Fundo claro sempre." / "Fundo escuro, bom para ensaiar com pouca luz." / "Segue o tema do celular.".
- **Nas salas, mostrar:** `CantaeSwitch` "Meu nome"; toast "Meu nome visível nas salas." ou "Meu nome oculto nas salas.". Desligado, o pedido de entrada aparece como "Cantor sem nome" e a sala criada como "Sala de Mestre sem nome". A foto nunca sai do aparelho, por isso não há switch de foto.
- **Seus dados:** linha "Privacidade e exclusão" com o espaço usado em MB (mono) e ›, que abre a 6.17. Backup local e Importar e exportar entram aqui com as telas 6.14 e 6.15.
- **Estados:** carregando ("Carregando seu perfil…"); erro de leitura: banner "Não deu para abrir seu perfil." + "Tentar de novo"; falha ao salvar tema ou switch: volta ao valor salvo com o toast "Não deu para salvar. Tente de novo.".

### 6.13b Editar perfil
- **Topo:** ‹ Perfil. Título "Editar perfil".
- **Conteúdo:** o mesmo formulário do passo 2 do Onboarding, preenchido com nome, foto e naipe padrão.
- **Rodapé:** [P] Salvar perfil (desabilitado com o nome vazio). Sucesso: volta ao Perfil com o toast "Perfil salvo.". Falha: fica na tela com "Não deu para salvar. Tente de novo.".
- **Foto:** trocar ou remover apaga o arquivo antigo depois de salvar. Se o arquivo sumir, o avatar mostra a inicial.

## 6.14 Backup local
- **Topo:** ‹ Perfil. Título + frase "Nada sai para a internet".
- **Card de status:**

| Estado | Variante | Título | Botão do rodapé |
|---|---|---|---|
| sucesso | success | Tudo copiado e conferido | [P] Fazer backup agora |
| em andamento | info + progresso | nome da música em cópia, 3 de 6 | [S] Cancelar backup |
| falha | error | O NAS ficou sem espaço | [P] Tentar de novo |
| rede não confiável | warning | Você está em Café‑Guest | desabilitado: "Disponível no Wi‑Fi do coral" |
| sem destino | EmptyState | Nenhum destino cadastrado | [P] Cadastrar destino |

- **Grupo:** destino (nome + IP em mono + Revogar com confirmação) · switch Backup automático.

## 6.15 Importar `.cantae`
- **Entrada:** "Importar" na Biblioteca ou "Abrir pacote .cantae" na Biblioteca vazia. A tela abre o seletor de arquivos do sistema logo ao entrar.
- **Topo:** ‹ Biblioteca.
- **Estados:**
  - escolhendo: só o topo, enquanto o seletor está aberto;
  - verificando: indicador + "Verificando pacote…", como região viva (também enquanto a música é guardada);
  - pacote inválido: `EmptyState` "Não deu para importar" + "Este pacote está corrompido ou foi alterado." · [P] Escolher outro pacote · [S] Voltar à Biblioteca. Nada muda na Biblioteca;
  - versão mais nova: o mesmo `EmptyState` com "Este pacote é de uma versão mais nova do Cantaê.";
  - conflito: a folha abaixo.
- **Folha de conflito** (inferior, sobre scrim):
  - nome do arquivo (mono) + selo "✓ Pacote íntegro" (`InlineBanner` success);
  - título "Você já tem esta música" + comparação lado a lado "Sua versão" / "Do pacote": "Versão N" (ou "Sem versão"), "N faixas", "N linhas" (números em mono);
  - `ChoiceTile`s em grupo de rádio, nenhum marcado: Manter as duas · Ignorar o pacote · **Substituir a minha** (vermelho);
  - ao escolher Substituir: aviso "Suas faixas, alinhamento e letra desta música serão trocados pelos do pacote.";
  - rodapé: botão de confirmação + [S] Cancelar. Sem escolha, o botão diz "Escolha uma opção", desativado; depois diz "Importar como cópia", "Ignorar pacote" ou "Substituir minha música" (`DestructiveButton` sólido);
  - Cancelar ou tocar no scrim fecha sem mudar nada.
- **Saídas:**
  - seletor cancelado: volta à Biblioteca, sem toast;
  - seletor não abriu: Biblioteca + toast "Não deu para abrir o seletor de arquivos.";
  - música nova ou "Manter as duas": abre o Detalhe da música importada (a cópia se chama "<nome> (cópia)") + toast "Música importada.";
  - "Substituir a minha": abre o Detalhe + toast "Música substituída."; o histórico de ensaios fica;
  - "Ignorar o pacote": Biblioteca + toast "Pacote ignorado.";
  - conteúdo idêntico: sem folha; Biblioteca + toast "Você já tem esta música.";
  - falha ao guardar: Biblioteca + toast "Não deu para importar a música. Tente de novo.".

## 6.16 Histórico de ensaios
- **Entrada:** linha "Ensaios anteriores (N)" do Detalhe da música (sem número quando não há ensaios).
- **Topo:** ‹ nome da música. Título "Ensaios" + "Registrados só neste aparelho."
- **Resumo:** 3 `StatTile` (ensaios, tempo, loops).
- **Lista:** do mais recente para o mais antigo. Cada linha: data "25 nov 2026 · 19:40"; "Modo solo · 12:30 · 8 loops" (duração em mono; "sem loops", "1 loop"). O papel aparece nos ensaios de sala, quando as salas existirem.
- **Rodapé:** [D tonal] Apagar desta música · [S] Apagar tudo, um embaixo do outro (ambos com `ConfirmSheet`; "Apagar tudo" avisa que apaga os ensaios de todas as músicas do aparelho). Sucesso: toast "Ensaios apagados".
- **Registro:** ensaio do Modo solo com pelo menos 1 minuto de música tocando, gravado ao sair do Modo solo. O tempo pausado não conta; cada volta do loop ao início do trecho conta 1.
- **Estados:**
  - vazio: "Nenhum ensaio registrado ainda" + "Ensaiar agora" (abre o Modo solo); sem rodapé;
  - carregando;
  - erro de leitura: "Não foi possível carregar os ensaios" + "Tentar de novo";
  - música não encontrada: "Voltar à Biblioteca";
  - falha ao apagar: banner "Ensaios não apagados" / "Não foi possível apagar os ensaios." e a lista continua.

## 6.17 Privacidade e exclusão
- **Topo:** ‹ Perfil. Título "Seus dados". Sem ação primária verde.
- **Card:** "Espaço usado" com o total em MB, uma casa decimal (mono) + `StorageBar` + legenda: Faixas de áudio, Letras e histórico, Foto, Temporários, cada uma em MB.
  - calculando: "Calculando…" no lugar dos números;
  - erro: "Não deu para calcular o espaço.";
  - nos dois casos a ação de apagar continua disponível.
- **Ações:** [D tonal] Apagar perfil e tudo deste aparelho; abaixo dela, [S tonal] Exportar meus dados.
- **Exportar meus dados:** gera `cantae-meus-dados-AAAA-MM-DD.json` (nome, naipe padrão, "Meu nome nas salas", tema e o histórico de ensaios; sem id do aparelho, foto, caminhos ou áudio) e abre o menu Compartilhar. Enquanto gera, o botão mostra "Exportando…", desativado, como região viva. Falha: toast "Não deu para exportar seus dados. Tente de novo.".
- **ConfirmSheet em 2 etapas:**
  1. "Apagar tudo deste aparelho?" — "Seu perfil, suas músicas e tudo que o Cantaê guardou neste aparelho vão sumir. Não dá para desfazer." → [S] Cancelar · [D] Continuar.
  2. "Última confirmação" — lista do que some (Perfil e foto, Preferências, Músicas e faixas, Letras, Histórico de ensaios, Temporários), campo "Digite APAGAR" → [S] Cancelar · [D] Apagar definitivamente (habilita só com "APAGAR" exato, maiúsculas). A nota "Backups no NAS ficam intactos" entra quando o backup existir.
- **Cancelar ou fechar** qualquer etapa não apaga nada.
- **Apagando:** o botão mostra "Apagando…" e ignora toques. Se houver sala ativa, o app sai dela (ou a encerra, se for o Mestre) antes de apagar.
- **Depois de apagar:** abre o passo 1 do Onboarding, sem voltar para telas anteriores; o aparelho ganha um id novo.
- **Falha:** toast "Não deu para apagar tudo. Tente de novo."; a ação continua e repetir apaga o que sobrou.

## 6.18 Studio (corte de áudio)
Requisitos em `docs/prd-cantae-studio-corte-audio.md` (RF63–RF75) e `.specs/features/studio/spec.md` (STU-01–STU-64). Rota `/studio/:id`, sempre de uma música que já existe.
- **Entrada:** "Cortar áudio no Studio" no Detalhe de uma música criada no aparelho (§6.3, seção "Preparar") e no estado *Sem faixas* do Alinhamento (§6.5); "Retomar corte" no banner do Detalhe.
- **Topo:** ‹ nome da música (some enquanto lê o áudio).
- **Rodapé:** uma única [P] por estado: "Importar áudio", "Extrair faixas" ou "Alinhar entradas".
- **Estados:**
  - vazio: `EmptyState` "Nenhum áudio ainda" + "Importe o áudio com os naipes em sequência." · [P] Importar áudio (abre o seletor do sistema; cancelar volta sem toast);
  - lendo: indicador + "Lendo o áudio…", como região viva, sem nenhuma outra ação;
  - editando: título "Studio", nome do arquivo, "Duração 20:00.0" (mono); `WaveformView`; rótulo "Trechos" e um `SegmentRow` por trecho; [tonal] Adicionar trecho (começa no playhead e dura 10 s); rodapé [P] Extrair faixas, desativado enquanto algum trecho tem problema que bloqueia;
  - forma de onda indisponível: banner warning "Não deu para desenhar a forma de onda." acima da régua, que continua com as alças; o corte segue possível;
  - limite: com 16 trechos, "Adicionar trecho" desativado e "Máximo de 16 trechos.";
  - extraindo: barra de progresso + "Soprano: 40 %" (mono, região viva; "Extraindo faixas…" antes do primeiro trecho) · rodapé [S] Cancelar extração (volta ao Studio com os trechos intactos);
  - resultado: "Faixas criadas" (selo + destino + duração) e "Trechos que falharam"; com pelo menos uma faixa, "O que fazer com o arquivo-fonte?" · [S] Guardar para recortar depois · [D] Apagar arquivo-fonte (os dois somem depois da escolha); sem nenhuma faixa, "Nenhuma faixa foi criada." (região viva) · [S] Tentar de novo (volta ao Studio); rodapé [P] Alinhar entradas (abre o Alinhamento);
  - fonte sumiu: `EmptyState` "Áudio indisponível" + "O áudio deste corte não está mais disponível." · [P] Importar outro áudio · [S] Descartar rascunho;
  - música não encontrada: o mesmo estado do Detalhe, "Música não encontrada" · [P] Voltar à Biblioteca.
- **Mensagens de cada trecho** (no `SegmentRow`): "Escolha o naipe deste trecho." · "Trecho curto demais (mínimo 0,5 s)." · "Dois trechos para Soprano. Mude o destino de um deles." · "Trechos sobrepostos" (só aviso, não bloqueia) · "Tempo inválido." abaixo do campo (o valor anterior fica).
- **Folhas:**
  - "Destino do trecho": `ChoiceTile`s em rádio com os 6 naipes padrão (um naipe dividido na música aparece como "Soprano 1" e "Soprano 2", no lugar do naipe), os naipes extras da música e "Playback". Um trecho numa divisão cria a faixa daquela divisão, com o arquivo "Soprano 2.m4a";
  - "Há trechos sobrepostos" — "Parte do áudio vai entrar em mais de uma faixa." → [S] Voltar · [D] Extrair assim mesmo;
  - "Substituir faixas?" — "Estes naipes já têm faixa: Soprano, Tenor. As faixas novas entram no lugar delas." → [S] Cancelar (não extrai nada) · [D] Substituir faixas. Usa as faixas da música no momento de extrair;
  - "Sair do Studio?" (Voltar ou voltar do sistema com fonte importada; o voltar do sistema não faz nada enquanto lê o áudio ou extrai) — "Guarde o rascunho para continuar o corte depois." → [S] Guardar rascunho · [D] Descartar rascunho;
  - "Descartar rascunho?" (fonte sumiu) — "Os trechos deste corte serão apagados. A música não muda." → [S] Cancelar · [D] Descartar rascunho.
- **Toasts:** "Não deu para ler este áudio. Use MP3, M4A ou WAV." · "Este áudio é grande demais para o Studio." (mais de 400 MB ou 60 min) · "Falta espaço no celular para extrair as faixas.".
- **Rascunho:** salvo a cada mudança, sem botão de salvar; reabrir mostra fonte, forma de onda e trechos como estavam. O Detalhe mostra o banner "Você tem um corte em andamento." com "Retomar corte" e "Descartar" ("Descartar corte?" — "O áudio e os trechos deste corte serão apagados. As faixas da música não mudam." → [S] Cancelar · [D] Descartar). Fonte e rascunho nunca entram numa sala, num `.cantae` ou num backup; "Apagar tudo" (§6.17) os apaga.
- **Acessibilidade:** alças de 44 dp, lidas como slider ("Início de Soprano", "Fim de Soprano", passo de 0,1 s); campos `mm:ss.s` em mono (`TimeCodeField.pill`: teclado numérico, máscara preenchida da direita, enviam ao confirmar ou ao sair; com fonte grande Início e Fim ficam um sobre o outro); progresso e "Lendo o áudio…" como região viva; destino sempre com cor + letra + nome. Funciona nos dois temas, com fonte a 130 % em 360 dp.
