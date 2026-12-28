# Cantaê — Componentes

> Componentes reutilizáveis da camada de apresentação. Tokens em `DESIGN_SYSTEM.md`.
> Nomes sugeridos em inglês para o código (`lib/presentation/widgets/`); rótulos de UI em português.
> Todo componente funciona nos temas claro e escuro sem parâmetros extras.

---

## Navegação e estrutura

### `CantaeScaffold`
Estrutura base de tela: topo, título opcional, conteúdo rolável, rodapé fixo opcional.
- Props: `topLeft` e `topRight` (widgets da linha do topo), `title` (texto), `body`, `footer`.
- `title` fica numa linha própria, abaixo do topo, com a largura toda, em `titlePage` e com semântica de cabeçalho. Teto de 44 px em fonte grande (32 × 1,375); abaixo de 100%, segue a escala do sistema.
- Com o teclado aberto, o conteúdo e o rodapé ficam acima do teclado; o campo em foco rola até ficar visível.
- A partir de `maxContentWidth` (600), topo, título, conteúdo e rodapé ficam centralizados com essa largura.
- Margem lateral 20; topo com área segura; rodapé `12/28`.

### `CantaeNavBar`
Barra inferior com as 3 abas: Biblioteca (`library_music`), Ensaiar (`groups`), Perfil (`person`), nessa ordem.
- Props: `currentIndex`, `onTap(int)`.
- Ícone + rótulo sempre visível; a aba ativa tem o ícone cheio e o indicador `accentSoft`, além da cor. O leitor de tela lê a aba ativa como selecionada.
- Fundo `surface`; rótulo `label` em `text` (ativa) ou `text2`; ícone `onAccentSoft` (ativa) ou `text2`. Cada item tem ao menos 48 de altura.
- Rótulos seguem a fonte do sistema até caberem inteiros (teto em `DESIGN_SYSTEM.md` §3).
- Montada pelo `AppShell` (rotas), só na raiz das abas. O `AppShell` também leva o voltar do sistema na raiz de Ensaiar ou Perfil à Biblioteca, e para a busca de salas quando outra tela cobre as abas.

### `NavPill`
Pílula de navegação no topo.
- Variantes: `back` ("‹ Biblioteca", "‹ Voltar"), `exit` ("Sair"), `cancel` ("Cancelar"), `action` ("Exportar", "Importar").
- Altura mínima 48 (`minTouchTarget`), fundo `fillMuted`, texto `label` 15/500; cresce com a fonte. Largura do próprio rótulo mais o respiro (mínimo 48), nunca a largura toda que recebe; rótulo maior que o espaço quebra dentro dele.
- `exit` em sala abre `ConfirmSheet` antes de sair.
- Sem `onTap`, fica desabilitada: texto `textDisabled` e semântica "não habilitado". Usar junto de uma frase que explique o motivo (ex.: banner "Sem faixas para ouvir" no Editor de letra).
- Leitor de tela: lê o rótulo uma vez (o `Text` visível não se soma ao rótulo) e mantém a ação de tocar. Vale também para os botões e o `SegmentedControl`.

### `StatusPill`
Status à direita do topo.
- Variantes: `synced` (accentSoft, ponto accent, "Sincronizado"), `weak` (warningBg, "Conexão fraca"), `offline` (dangerBg, "× Sem rede"), `neutral` ("Visitante", "Sala 4827").
- Altura mínima 48, igual às pílulas do topo; cresce com a fonte e o texto quebra em vez de ser cortado. Não é tocável. Região viva para leitor de tela.
- `neutral`: fundo `fillMuted`, texto `text2` (Modo solo, "Funciona offline").
- `synced`: fundo `accentSoft`, ponto 8 px `accent`, texto `onAccentSoft` (Criar sala, "Visível neste Wi‑Fi"; Tela do Cantor, "Sincronizado").
- `weak`: fundo `warningBg`, texto `onWarning`, sem ponto ("Conexão fraca", Tela do Cantor).
- `offline`: fundo `dangerBg`, texto `onDanger`, sem ponto ("× Sem rede", Tela do Cantor). O "×" faz parte do texto: o estado nunca fica só na cor.

### `SectionLabel`
Rótulo de seção ("Naipes", "Seus dados"). `caption` 13/600 `text2`. Pode ter texto auxiliar à direita ("3 de 4 com faixa").

---

## Ações

### `PrimaryButton`
- Fundo `accent`, texto `onAccent`, altura mínima 54 (56–60 no rodapé de sala), pílula. Um rótulo que quebra com a fonte grande aumenta a altura em vez de ser cortado.
- Estados: normal, pressionado (−6% luminosidade), carregando (texto + indicador), desabilitado (`fillField`/`text2`).
- `icon` opcional: ícone de 20 (`buttonIcon`) antes do rótulo, na cor do texto, fora da semântica (o leitor de tela lê só o rótulo). Na sala: ▶ "Iniciar/Continuar para todos", ⏸ "Pausar para todos".
- `minHeight` opcional (padrão 54): no rodapé de sala, `roomActionHeight` (56).

### `SecondaryButton`
Fundo `fillSecondary`, texto `text`. Mesmas medidas do primário.

### `FooterButtonPair`
Dois botões de rodapé (ex.: Voltar · Continuar).
- Lado a lado, com 8 entre eles, enquanto os dois rótulos cabem inteiros: 1:2 (secundário · principal) por padrão, 1:1 para dois botões de mesmo peso (Modo solo: loop · Metrônomo).
- Se um rótulo não cabe (palavra única com fonte grande, ex.: 320 dp a 200%), empilha na largura toda: o primeiro em cima, o segundo embaixo, na zona do polegar. A ação principal vai em segundo.
- A decisão é medida pela largura mínima de cada botão, não pela escala da fonte.
- Lado a lado, os dois têm a mesma altura: se um rótulo quebra em duas linhas, o outro botão cresce junto.

### `TonalButton`
Dentro de cards ou ao lado do botão primário (ações de loop do Modo solo). Fundo `fillOnSurface` (neutro, texto `text`) ou `accentSoft` (positivo, texto `onAccentSoft`). Altura mínima 48 (`minTouchTarget`), pílula, ocupa a largura disponível; um rótulo que quebra em duas linhas com a fonte grande aumenta a altura em vez de vazar do botão.
- Desabilitado (sem `onPressed`): fundo `fillField`, texto `textDisabled`, semântica "não habilitado".
- `semanticLabel` opcional: o leitor de tela lê esse texto no lugar do visível quando o botão precisa de contexto ("Aprovar Marina" num botão "Aprovar").
- `monoNumbers` opcional: os números do rótulo em Geist Mono ("Metrônomo ♩ 72").
- `icon` e `minHeight` opcionais, como no `PrimaryButton` (padrão 48). "Silenciar" (alto-falante) / "Voltar o áudio" (alto-falante riscado) usam `roomActionHeight` no rodapé das salas.
- Props: `label`, `onPressed`, `positive`, `semanticLabel`, `monoNumbers`, `icon`, `minHeight`.

### `MasterRoomControls`
Linha de controles da Sala do Mestre (CTL-01/04/14/17): loop e metrônomo, dois `TonalButton` lado a lado; cabe em 360 dp com a fonte a 130 %.
- Loop: "Marcar início do loop" → "Marcar fim do loop" → "Desligar loop" (positivo).
- Metrônomo: "Metrônomo ♩ 72" (BPM em Geist Mono), positivo quando ligado; o leitor de tela anuncia ligado/desligado, nunca só pela cor. Sem andamento: "Metrônomo" desativado.
- Botão desativado: a frase do porquê fica acima da linha, como região viva ("Inicie a música para marcar o loop.", "Esta música não tem andamento.").
- Props: `loopLabel`, `loopPositive`, `onLoop`, `loopBlockedReason`, `metronomeLabel`, `metronomeOn`, `onMetronome`, `metronomeBlockedReason` (sem `on…` = desativado).

### `DestructiveButton`
- `tonal`: `dangerBg` + `onDanger` — inicia o fluxo ("Apagar desta música", "Encerrar").
- `solid`: `dangerSolid` + branco — confirma o fluxo ("Sair da sala", "Apagar definitivamente").
- Altura mínima de 54, como o `PrimaryButton`: com fonte grande o rótulo quebra em mais linhas e o botão cresce, sem cortar o texto.

---

## Seleção e entrada

### `SegmentedControl`
- Trilho `fillField`, raio 12, padding 3. Segmento ativo `segmentSelected` + sombra leve; inativo transparente `text2`.
- Segmento com altura mínima 48 (`minTouchTarget`; `minSegmentHeight` muda o mínimo, o `NaipeSelector` usa 56), que cresce com a fonte. Quando algum rótulo não cabe inteiro na sua parte da largura (fonte grande, tela estreita), ou quando essa parte fica abaixo de 48 dp, as opções saem da linha única em vez de quebrar a palavra: primeiro numa grade com o maior número de colunas que divide as opções igualmente e em que tudo cabe (quatro naipes em 2 × 2), senão uma embaixo da outra, com a largura toda. Expõe semântica de tab ou radio.
- Usos: filtros da Biblioteca, tema, naipe do Cantor (com ponto de cor + nome), "Entrar como" (Cantor / Visitante) em Entrar em sala.
- Opção com rótulo curto visível (ex.: letra do naipe "S") pode ter um `semanticLabel` com o nome completo ("Soprano"): o leitor de tela anuncia o nome completo, não a letra.
- Opção pode ter um `sublabel`: segunda linha, em `caption`, abaixo do rótulo, que quebra entre palavras. Com `sublabel`, o recuo lateral do segmento cai para `space1`, e só a palavra mais longa do `sublabel` precisa caber na parte da largura.
- Desativado (sem `onChanged`): tocar não faz nada, os rótulos ficam em `textDisabled` (o segmento escolhido continua marcado) e o leitor de tela diz que está desativado. Uso: "Entrar como" em Entrar em sala enquanto o pedido espera o Mestre.

### `SearchField`
Fundo `fillField`, raio 12, altura mínima 48 (`minTouchTarget`, o campo inteiro é a área de toque), ícone de lupa `text2`, placeholder "Buscar música ou autor", que quebra em até 3 linhas com a fonte grande em vez de ser cortado.

### `TextInput`
Fundo `surface` (ou `bg` dentro de card), borda 2 px `accent` quando focado, `dangerSolid` em erro, raio 14, altura 52.

### `CodeInput`
Campo de 4 dígitos. Geist Mono 28/+8 (`monoInput`), teclado numérico, só dígitos, no máximo 4. Fundo `fillField`, raio `radiusMd`; foco com borda 2 px `accent`; borda de erro 2 px `dangerSolid` quando o código não foi encontrado. Leitor de tela: "Código da sala".

### `ChoiceTile` (rádio em card)
Card `surface`, altura ≥ 56, borda 2 px `accent` e anel preenchido quando selecionado. Usado no naipe padrão do Onboarding e de Editar perfil, e nas opções de conflito de importação (opção destrutiva em `dangerSolid`).
- Com `voicePart`, mostra o ponto de cor do naipe antes do nome; nunca só a cor.
- Tocar o card escolhido desmarca: `onChanged` recebe o novo estado (`false`). A grade de naipe padrão começa sem nenhum escolhido.
- A borda muda em 150 ms; com "reduzir movimento", na hora.
- Leitor de tela: rádio num grupo exclusivo, com o nome e o estado marcado.
- `destructive`: rótulo em `onDanger` (contraste AA nos dois temas), borda e anel em `dangerSolid` quando escolhido ("Substituir a minha").
- Props: `label`, `selected`, `onChanged(bool)`, `voicePart` (opcional), `destructive` (padrão falso).

### `CantaeSwitch`
Linha com rótulo à esquerda e o switch à direita, altura ≥ 44; a linha inteira alterna.
- Trilho 52×32, `accent` (ligado) / `switchOff` (desligado), polegar branco de 26 com a única sombra permitida. Move em 150 ms; com "reduzir movimento", na hora.
- Mudança dispara toast quando afeta outras pessoas ("Meu nome visível nas salas." / "Meu nome oculto nas salas.").
- Leitor de tela: um só item com o rótulo e o estado ligado/desligado (toggled).
- Props: `label`, `value`, `onChanged(bool)`. Usos: "Mostrar meu nome nas salas" (Onboarding passo 3) e "Meu nome" (Perfil).

### `MixSlider`
Slider nativo, cor `accent`, trilho `fillMuted`. Rótulos "Minha voz" (esquerda) ↔ "Coro" (direita) em `bodySmall` `text2` e valor textual ao centro em `label` ("mais você" acima de 0,6, "meio a meio" de 0,4 a 0,6, "mais coro" abaixo de 0,4). Altura de toque 44.
- `mix` é a parte da própria voz (0–1); arrastar para "Minha voz" aumenta.
- Leitor de tela: um item "Minha voz e coro" com o valor em palavras ("meio a meio").
- Props: `mix`, `onChanged`. Usos: Sala do Mestre e Tela do Cantor.

### `NaipeSelector`
`SegmentedControl` do naipe na sala, com só os naipes que têm faixa na música (Soprano, Mezzo-soprano, Contralto, Tenor, Barítono, Baixo, depois os próprios) e nenhum escolhido até a pessoa tocar.
- Cada opção mostra duas linhas: em cima a letra do selo (S, Mz, C, T, Br, B ou a inicial do naipe próprio; S1, S2 numa divisão) e embaixo o nome completo em `caption`, que quebra entre palavras (`sublabel`). O leitor de tela diz só o nome ("Soprano 2"), uma vez.
- Cada divisão de um naipe é uma opção própria, na ordem do naipe ("Soprano 1", "Soprano 2"). As opções são `NaipeKey`; `naipeKeyName` (`naipe_labels.dart`) dá o nome.
- Quando as opções cabem numa linha, trocar é um toque. Quando elas não cabem numa linha (segmento abaixo de 48 dp, ou letra ou palavra do nome que não cabe, regra de `SegmentedControl.stacks`) e já há escolha, mostra só o naipe escolhido (selo + nome) e o `TonalButton` "Trocar" (leitor de tela: "Trocar naipe, agora Soprano 2"); "Trocar" mostra as opções e as traz para a vista numa área que rola, e escolher uma volta ao naipe escolhido. Sem escolha, as opções aparecem todas, em grade ou uma embaixo da outra.
- Cada opção tem pelo menos 56 dp de altura, na linha e empilhada: é a escolha mais frequente do Cantor na sala.
- `collapsed` (padrão desligado): depois da escolha, mostra só o naipe escolhido e "Trocar" mesmo quando as opções cabem numa linha. A Tela do Cantor só liga quando mede que as opções abertas fazem o painel fixo rolar; a altura da tela sozinha não decide (FUNDAMENTOS M1: trocar é um toque enquanto as opções cabem).
- Props: `options`, `selected` (nulo = nenhum), `onChanged`. Usos: "Seu naipe" na Sala do Mestre e na Tela do Cantor, com a frase "Escolha seu naipe" enquanto não há escolha.

---

## Listas e dados

### `GroupedList` + `ListRow`
- Grupo `surface` raio 18, padding horizontal 14; linhas min 50–64 com `divider` entre elas (não após a última).
- `ListRow`: leading (selo/ícone), título, subtítulo, trailing (valor mono, chevron `›`, botão tonal).

### `SongRow`
Linha da Biblioteca.
- Título `listTitle` em até 2 linhas (reticências depois), subtítulo "Autor · status". Status de atenção em `warningInline` 600.
- Trailing: um `VoicePartBadge` cheio por naipe padrão com faixa, na ordem S Mz C T Br B (divisões com número, S1 S2); quando os selos tomariam mais da metade da linha (tela estreita, fonte grande), descem para baixo do título. O subtítulo acompanha a escala da fonte. Sem faixa de naipe, o status diz "Incompleta".
- Item em destaque (último ensaio) com fundo `surface`.

### `VoicePartBadge`
- Tamanhos: 18, 22, 26 em fonte 100%; o lado acompanha a escala da fonte do sistema (44 em 200% no tamanho 22), para a letra caber inteira. Raio 6–8. Letra Geist Mono.
- Letras: S, Mz, C, T, Br, B (`VoicePartBadge.letterOf`). Numa divisão, a letra leva o número ("S1", "Mz2"; prop `division`): o selo alarga para caber o texto e mantém a altura. `VoicePartBadge.widthOf(context, part, division:, size:)` mede a largura para quem precisa arrumar selos numa linha.
- Variantes: `filled` (cor do naipe), `missing` (tracejado), `visitor` (contorno sólido, "V"), `all` (tinta, "Todos").
- `custom`: naipe extra ("Solista"), cores neutras de `all` com a inicial do nome. O nome sempre aparece ao lado do selo.
- `NaipeBadge` (`naipe_labels.dart`) escolhe a variante a partir do naipe da faixa. `naipe_labels.dart` é o único lugar que converte naipe em nome ("Baixo", "Soprano 2", "Playback", o nome do naipe extra).

### `JoinRequestRow`
Pedido de entrada na tela do Mestre (Criar sala e a folha "Pedidos para entrar" da Sala do Mestre): nome em `listTitle` e, abaixo, o papel pedido em `bodySmall` `text2` ("quer entrar como Cantor" / "quer entrar como Visitante"); depois "Recusar" (neutro) e "Aprovar" (positivo), dois `TonalButton` lado a lado. Um pedido de Cantor tem, numa linha própria, o `TonalButton` "Aprovar como visitante"; um pedido de Visitante não tem, e "Aprovar" já o admite como Visitante. Todos os botões com 48 dp ou mais. Leitor de tela: "Recusar Marina" / "Aprovar Marina" / "Aprovar Marina como visitante". Com a sala cheia, "Aprovar" e "Aprovar como visitante" ficam desativados e a linha mostra "Sala cheia: 8 de 8." como região viva.
- Props: `name`, `memberRole`, `onReject`, `onApprove`, `onApproveAsVisitor` (só usado num pedido de Cantor), `roomFull`.

### `ParticipantRow`
Sala do Mestre, aba "Pessoas". Altura ≥ 44.
- Selo do naipe escolhido (neutro sem naipe; com o número numa divisão, S2), nome em `listTitle` (cortado com reticências), "papel · estado" em `bodySmall`: "pronto" em `accent`, "falha ao carregar" em `warningInline`, "carregando" e "sem rede" em `text2`.
- Latência à direita em Geist Mono ("38 ms"), `text2`; `warningInline` 600 quando a conexão está fraca.
- Leitor de tela: um só item "Ana, Tenor, Cantor, pronto, 38 ms" (mais ", conexão fraca" quando fraca).
- Props: `name`, `role`, `state` (`loading`, `ready`, `failed`, `offline`), `naipe`, `latencyMs`, `weak`.
- Variante Visitante (`ParticipantRow.visitor`): selo "V" (`VoicePartBadge` visitor) e "Visitante · <estado>", onde o estado é "sem áudio", "pediu áudio", "carregando", "pronto", "falha ao carregar" ou "sem rede" ("pronto" e "sem rede" valem mesmo sem liberação, como para quem já tinha a música). Com "pediu áudio", "Recusar" (neutro) e "Liberar áudio" (positivo) logo abaixo, dois `TonalButton` de 48 dp. Leitor de tela: "Ana, Visitante, pediu áudio" e os botões "Recusar áudio para Ana" / "Liberar áudio para Ana". Props: `name`, `state`, `audio` (`none`, `requested`, `granted`), `latencyMs`, `weak`, `onGrantAudio`, `onRefuseAudio`.

### `RoomPersonRow`
Versão mínima do `ParticipantRow`, para quando ainda não há música (Criar sala e Sala do Mestre sem música): nome em `body` (`text`, cortado com reticências) e " · papel" (`text2`), altura ≥ 44. "Você · Mestre" para o próprio Mestre. Leitor de tela: um só item "Marina, Cantor".

### `RoomTile`
Sala encontrada na rede: "Sala de <Mestre>", música (ou "Sem música escolhida"), chevron; altura ≥ 64. Sem o código (NET-01: o código nunca é anunciado no Wi‑Fi) e sem "N pessoas" (fora do MVP). Borda 2 px `accent` quando é a sala escolhida ou a do pedido em andamento; desativado durante um pedido. Leitor de tela: um só botão "Sala de Marina, Ave Verum Corpus".

### `StatTile`
Número grande em mono (`monoStat`, 26) + legenda (`caption`, `text2`), em cartão `surface` de raio `radiusMd`. Usado no Histórico, três lado a lado. Leitor de tela: um só item "legenda: valor". O número encolhe para caber numa linha.

### `StorageBar`
Barra de 12 de altura, em pílula, sobre `fillField`, dividida pelos bytes de cada categoria em tons de `accent` (do `accent` ao tom mais claro). Abaixo, a legenda: amostra da cor, nome e valor em MB com uma casa decimal e vírgula ("12,4 MB", Geist Mono).
- Categoria com 0 byte não ocupa a barra, mas fica na legenda ("0,0 MB"). Tudo zerado: barra vazia.
- A legenda nomeia cada tom, então a barra não depende só da cor.
- Leitor de tela: um só item com todas as categorias ("Faixas de áudio 12,4 MB, Letras e histórico 0,3 MB, …").
- Props: `segments` (lista de `StorageSegment(label, bytes)`). Uso: Seus dados (Faixas de áudio, Letras e histórico, Foto, Temporários).

### `ProfileAvatar`
Círculo `accentSoft` com a foto de perfil ou a inicial do nome (`listTitle`, `onAccentSoft`); sem nome, ícone de pessoa.
- Tamanhos: 44 (botão da Biblioteca) e 72 (`ProfileAvatar.large`, formulário de perfil e card do Perfil).
- A foto é decodificada no tamanho do círculo. Enquanto carrega, ou se o arquivo sumiu ou não abre, mostra a inicial, sem erro.
- Leitor de tela: uma imagem "Foto de perfil de Ana" ("Foto de perfil" sem nome). Na Biblioteca, o botão que o envolve se chama "Perfil".
- Props: `name`, `photoPath` (caminho já resolvido; nulo sem foto), `size`. As telas usam `ProfilePhotoAvatar`, que resolve o arquivo guardado no perfil.

### `TrackAlignRow`
Alinhamento de faixas: selo, nome, campo de atraso (`TimeCodeField.compact`, rótulo "Atraso", leitor "Atraso de Soprano") e botão de som `ListenToggle` ("Ouvir"/"Mudo"); quando o nome não cabe inteiro ao lado deles, atraso e botão descem juntos para baixo do nome, alinhados à direita, e o botão vai para baixo do atraso se os dois não couberem lado a lado. Embaixo, forma de onda estilizada do trecho testado e `posição / duração` da faixa (mono) com "entra em …" antes de a faixa entrar. Mudo deixa o nome em `text2` e esmaece a onda e a agulha (25%), nunca o tempo. Borda do card sempre `divider`, 1 dp.
- Onda: `CustomPainter` com 32 barras sobre Início–Fim; barras a partir de `(atraso − Início)/(Fim − Início)`; agulha (`text`) em `(posição − Início)/(Fim − Início)`; barras tocadas em `accent`, o resto em `text3`. Repinta pela posição, numa camada própria (`RepaintBoundary`), sem reconstruir o card.
- Props: `naipe`, `customNaipe`, `division`, `startDelayMs`, `position` (`ValueListenable<int>`, posição da timeline), `loopStartMs`, `loopEndMs`, `trackDurationMs` (`null` mostra só a posição), `muted`, `onOffsetChanged`, `onMuteChanged`.

### `SegmentRow`
Studio: um trecho do áudio-fonte por card (`surface`, raio `radiusLg`).
- Linha do destino (toque abre "Destino do trecho", ≥ 44 dp): `SegmentTargetBadge` + nome + seta; à direita, a duração em mono. Sem destino: selo "?" e "Escolher naipe"; Playback: selo neutro "P"; naipe extra: selo neutro com a inicial.
- Campos "Início" e "Fim": `TimeCodeField.pill`. Enviam ao confirmar ou ao sair do campo; seguem o arraste da alça quando não estão em edição. Valor inválido: "Tempo inválido." abaixo do campo e o valor anterior fica.
- Mensagens do trecho, uma por linha: as de bloqueio em `onDanger`, "Trechos sobrepostos" em `warningInline`.
- `TonalButton`s "Ouvir" (vira "Parar", positivo, durante a prévia) e "Remover". Leitor de tela: "Destino: Soprano", "Ouvir trecho de Soprano", "Remover trecho de Soprano", "Duração 05:00.0".
- Props: `segment`, `customNaipes`, `issues`, `startInvalid`, `endInvalid`, `playing`, `onTarget`, `onType(edge, text)`, `onPreview`, `onStop`, `onRemove`. `describeSegmentTarget` (mesmo arquivo) é o único lugar que converte um destino em cor, letra e nome.

### `TimeCodeField`
Campo de tempo `mm:ss.s` (Geist Mono), usado no Studio e no Alinhar entradas.
- Teclado numérico; só dígitos. Os dígitos entram pela direita, como num cronômetro: `1`,`5`,`2`,`3`,`5` → `15:23.5`; apagar tira o último dígito; um 6º dígito empurra o mais antigo para fora (máximo `99:59.9`); tudo apagado mostra `00:00.0`.
- Ao focar, seleciona o texto todo. Envia só ao confirmar ou ao sair do campo; tocar fora tira o foco. O mesmo valor de antes não é reenviado, salvo depois de recusado.
- Segue o valor de fora (arraste, Fim empurrado) quando não está em foco, ou está em foco sem nada digitado (o valor novo fica selecionado).
- `TimeCodeField.pill`: campo cheio `fillField`, raio `radiusMd`, rótulo flutuante; envia o texto e mostra "Tempo inválido." quando `invalid`. Usado em Início/Fim do `SegmentRow`.
- `TimeCodeField.compact`: caixa `fillSecondary`, borda 1 dp `text3` (≥ 3:1 com `surface` nos dois temas), raio `radiusMd`, rótulo pequeno (`caption`) acima do número, número à direita. Valida sozinho: tempo válido sai em ms; inválido, ou recusado pela tela (`onSubmit` devolve `false`), volta ao anterior, mostra "Tempo inválido." e o anuncia ao leitor de tela; o aviso some na próxima edição ou quando o valor muda por fora. Um valor que a tela ajusta (Fim limitado ao fim da música) é aceito sem aviso. Usado no atraso do `TrackAlignRow` e em "Testar trecho".
- Altura mínima `minTouchTarget`. Foco: borda 2 px `accent`; erro: 2 px `dangerSolid`. Leitor de tela: campo de texto com `semanticLabel` ou o rótulo ("Atraso de Soprano").
- Props: `label`, `ms`, `onSubmit`, `semanticLabel`; `invalid` só no `pill`.
- `TimeCodeFieldPair`: Início e Fim lado a lado, ou um sobre o outro quando a fonte do sistema não deixa os dois caberem (largura mínima `timeFieldWidth` escalada).

### `MuteSoloToggle`
Botão quadrado 48×48 (`minTouchTarget`) de mudo ("M") ou solo ("S") de uma faixa. Usado em `MixTrackRow`.
- Desligado: fundo `fillField`, texto `text2`. Ligado: fundo `accentSoft`, texto `onAccentSoft`.
- Leitor de tela: nome completo ("Mudo", "Solo") e estado ligado/desligado (toggled), nunca só pela cor.
- Props: `label`, `semanticLabel`, `active`, `onTap`.

### `ListenToggle`
Botão de som de uma faixa no Alinhar entradas: ícone + texto, um toque liga ou desliga o som da faixa no teste.
- Ouvindo: alto-falante + "Ouvir", fundo `accentSoft`, texto e ícone `onAccentSoft`. Mudo: alto-falante cortado + "Mudo", fundo `fillSecondary`, texto e ícone `text2`.
- Altura mínima `minTouchTarget`; largura fixa, a do rótulo mais largo na escala de fonte atual, para a troca de estado não empurrar a linha. Raio `radiusXs`, ícone `buttonIcon`.
- Leitor de tela: switch "Som de {naipe}", marcado quando está ouvindo.
- Props: `naipeName`, `listening`, `onTap`.

---

## Reprodução e letra

### `LyricView`
Componente compartilhado por Cantor, Mestre, Visitante e Modo solo.
- `LyricLine.past` — `lyricPast`, `text3`.
- `LyricLine.active` — card `surface` com selo do naipe + "Naipe · dinâmica" e texto `lyricActive`.
- `LyricLine.next` — rótulo "Próxima" ou "Próxima é sua" (cor do naipe do usuário) + texto `lyricNext`.
- Sem dinâmica, o card mostra selo + nome do naipe; sem naipe, só a dinâmica. A linha atual é região viva com rótulo "Linha atual".
- Antes da primeira linha, só "Próxima" + a primeira linha; na última linha, não há "Próxima".
- Props: `lines` (só linhas com tempo, na ordem da letra), `cursor` (de `LyricCursor.at`, no domínio), `userVoicePart` (opcional; sem ele, não há "Próxima é sua"). "Próxima é sua" usa a cor do naipe (`VoicePartColors`, fundo do selo) e o texto diferente de "Próxima" diz o mesmo sem cor.
- `keepCurrentInView` (padrão desligado): a cada nova linha atual, a área que rola anda, na hora e sem animação, até a linha ficar inteira à vista. Usado na Tela do Cantor, onde a letra é a única área que rola.
- `compact` (padrão desligado): cartão da linha atual com recuo `space2` em vez de `space4`, para celular baixo.
- `LyricView.linesOf(context, text, width:, compact:)` diz quantas linhas um texto ocupa como linha atual num cartão dessa largura.
- `LyricView.currentLineHeight(context, lines:, compact:)` mede a altura do cartão da linha atual com o selo do naipe e `lines` linhas de letra, na escala da fonte: é o mínimo que a Tela do Cantor guarda para a letra.
- Nas salas, só o `LyricView` (e o `PlaybackProgress`) se reconstrói a cada posição.

### `LyricLineRow`
Editor de letra: uma linha da letra, com edição inline.
- **Recolhida:** tempo em mono (`0:05.3`, ou "—" se não marcada), texto (`text3` "Linha sem texto" quando vazio), selo do naipe + "Naipe · dinâmica" (só o selo, sem dinâmica; só a dinâmica, sem naipe), botão "Editar" (≥ 48 dp). Se o botão deixaria pouco espaço para o texto (fonte grande, tela estreita), ele vai para uma linha própria, à direita.
- **Expandida:** campo "Texto da linha" (1–200 caracteres), botão de naipe (selo + nome + seta, ≥ 48 dp; leitor de tela "Naipe: Contralto") que abre uma folha de `ChoiceTile` com os 6 naipes padrão e "Nenhum", o atual marcado; fechar a folha não muda nada, campo "Dinâmica (opcional)" (até 40; vazio = sem dinâmica). Botão vira "Concluir". Valor inválido volta ao último válido ao sair do campo, sem erro modal.
- **Linha atual:** borda 2 px `accent`, texto em `listTitle` (mais forte) e rótulo semântico "Linha atual" — nunca só cor.
- Props: `line` (`LyricDraftLine`), `isCurrent`, `expanded`, `onToggleExpanded`, `onTextChanged`, `onNaipeChanged`, `onDynamicsChanged`.

### `MixTrackRow`
Modo solo, "Mix por naipe": uma faixa por linha.
- Selo do naipe + nome (`listTitle`); a faixa de Playback mostra "Playback", sem selo.
- `MuteSoloToggle` M e S à direita; abaixo, slider de volume `accent` (0–100 %).
- Leitor de tela: "Volume do Tenor", valor "30 %"; M e S anunciam ligado/desligado.
- Props: `naipe` (nulo = Playback ou Metrônomo), `label`, `volume`, `muted`, `solo`, `onVolumeChanged`, `onMuteToggled`, `onSoloToggled`, `showSolo` (padrão verdadeiro; falso esconde o S, como na linha "Metrônomo").

### `PlaybackProgress`
Tempo atual e total em mono, trilho `divider/fillSecondary`, preenchido `accent`, região de loop `accentTrack`. Abaixo, texto opcional "Repetindo trecho 0:41–1:12 · Mestre: Marina", com os tempos em Geist Mono.
- Arrastar a barra mostra o tempo do dedo e só busca (`onSeek`) ao soltar, uma vez.
- Leitor de tela: "Posição da música", valor em `m:ss.s`.
- Sem `onSeek`, fica só leitura: acompanha a posição, não arrasta, mantém o preenchido `accent` e o leitor de tela não oferece mudar o valor (Tela do Cantor).
- `compact` (padrão desligado): os dois tempos ficam nas pontas da barra, na mesma linha, uma linha a menos (Tela do Cantor em celular baixo, até 130 %).
- `showTimes` (padrão ligado): desligado, só a barra, sem os tempos; o leitor de tela diz "0:52 de 2:58" (Tela do Cantor quando falta espaço).
- Props: `positionMs`, `durationMs`, `onSeek` (opcional), `loopStartMs`, `loopEndMs` (região só com os dois), `caption`, `compact`, `showTimes`.

### `WaveformView`
Studio: a forma de onda do áudio-fonte com os trechos.
- Picos (0–255) desenhados num `CustomPainter`; régua de tempo com até 5 marcas em Geist Mono; playhead `accent`. Tocar na onda move o playhead.
- Cada trecho é uma região na cor do naipe (neutra para Playback, naipe extra ou sem destino) com a letra do destino; a parte em que dois trechos se sobrepõem fica hachurada.
- Alças de início e fim com 44 dp de largura. Arrastar move o limite; para o leitor de tela cada alça é um slider ("Início de Soprano", valor "05:00.0") que sobe ou desce 0,1 s.
- Sem picos (`peaks` nulo), só a régua, as regiões e as alças: o corte continua possível.
- Props: `durationMs`, `peaks`, `playheadMs`, `regions` (`WaveformRegion`: `id`, `startMs`, `endMs`, `part`, `glyph`, `name`), `onMove(id, edge, ms)`, `onSeek(ms)`.

### `MonoNumbersText`
Frase com os números em Geist Mono e as palavras no estilo dado ("Tocando · 0:52 de 2:58", "2 de 3 prontos", "Reconectando… tentativa 3", "Sala 4827"). Um só item para o leitor de tela.
- Props: `text`, `style`, `textAlign`.

### `RoomCodeDisplay`
Card `surface` raio `radiusXl`: rótulo "Código da sala", código em `monoLarge` (encolhe para caber em fonte grande), botão "Copiar" (`TonalButton`, toast "Código copiado"), frase de instrução. Leitor de tela: um só item "Código da sala 4 8 2 7", dígito por dígito.

---

## Avisos e sobreposições

### `InlineBanner`
Card com raio 16, padding 14–16.
- Variantes: `info` (surface), `success` (accentSoft), `warning` (warningBg), `error` (dangerBg).
- Estrutura: título 17/700 · texto 15 (opcional: um aviso pode ser só o título, como "A sala fecha em 5 min sem atividade") · ação opcional (botão tonal na cor do texto, área de toque ≥ 48×48); uma segunda ação opcional fica ao lado da primeira ("Retomar corte" · "Descartar" no Detalhe).

### `Toast`
Fundo `toastBg`, texto `onToast`, raio 14, check à esquerda. Posição: abaixo do topo nas telas de ensaio (salas e Modo solo), para não cobrir os controles na zona do polegar; acima do rodapé nas demais, sem cobri-lo. Some sozinho em ~2,5 s (5 s com leitor de tela ligado). É região viva: o leitor de tela anuncia a frase ao aparecer.

### `ConfirmSheet`
Folha inferior com scrim. O título cresce até 1,6×. Ações empilhadas: a destrutiva em cima e "Cancelar" embaixo, na zona do polegar, para o toque mais fácil ser o seguro.
- Props: `title`, `message`, `safeLabel`, `destructiveLabel`, `steps` (1 ou 2), `typedConfirmation` (ex.: `"APAGAR"`), `caseSensitive`.
- Na etapa final, botão final desabilitado até a confirmação digitada coincidir (sem diferenciar maiúsculas; com `caseSensitive`, só a palavra exata). O campo se chama "Digite APAGAR". Uma folha de uma etapa também pode pedir a palavra.
- A folha rola quando o conteúdo não cabe e sobe com o teclado.
- Seus dados usa duas folhas seguidas: "Apagar tudo deste aparelho?" (Continuar) e "Última confirmação" (APAGAR exato).

### `PassMasterSheet`
Folha inferior "Passar mestre" da Sala do Mestre (CTL-31/32), com o mesmo scrim e raio da `ConfirmSheet`.
- Uma linha por pessoa que pode receber: selo do naipe (neutro sem naipe, o mesmo do `ParticipantRow`) + nome em `body`, altura ≥ 44. Tocar fecha a folha com a pessoa escolhida; quem chama pede a confirmação.
- Ninguém pode receber: a frase "Ninguém pode receber agora. Só quem já carregou a música." como região viva.
- Leitor de tela: título como cabeçalho; cada linha é um botão "Pedro, Tenor".
- API: `PassMasterSheet.show(context, people:, emptyText:)` com `PassMasterChoice(value, name, naipe)`; devolve o `value` escolhido ou nulo.

### `TempoSheet`
Folha inferior "Andamento" do metrônomo (RF50), com o mesmo scrim e raio da `ConfirmSheet`.
- Campos numéricos em mono: "BPM" (30–300) e "Tempos por compasso" (2–16), com o limite em `dangerSolid` abaixo do campo quando inválido ("Entre 30 e 300", "Entre 2 e 16").
- `SegmentedControl` "Com acento" / "Sem acento".
- [P] "Salvar andamento", desabilitado enquanto algum campo é inválido; com carregamento enquanto salva.
- Erro ao salvar: banner de erro na folha, que continua aberta com os valores digitados.
- API: `TempoSheet.show(context, initial:, onSave:)`; `onSave` devolve nulo (fecha) ou a mensagem de erro.

### `EmptyState`
Ícone 72×72 em `accentSoft`, título 28/700 (cresce até 1,6×), frase, ação primária + secundária opcional (`PrimaryButton` e `SecondaryButton`: um rótulo que quebra aumenta a altura). Numa área que não rola, a tela põe o bloco num `SliverFillRemaining(hasScrollBody: false)` para rolar quando não couber (Biblioteca vazia, Importar). A ação primária vem antes da secundária: o bloco fica no corpo, não no rodapé, e a ordem segue a leitura (o `FooterButtonPair`, no rodapé, põe a principal embaixo).

---

## Convenções de código

- Um widget por arquivo; nome do arquivo em `snake_case`.
- Nenhum `Color(0x...)` fora de `theme/`. Leia de `Theme.of(context).extension<CantaeColors>()`.
- Toda string visível vem do arquivo de localização (pt-BR).
- Cada componente tem um teste de widget cobrindo: estados, tema escuro e semântica de acessibilidade.
