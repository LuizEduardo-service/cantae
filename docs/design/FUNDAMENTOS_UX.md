# Cantaê — Fundamentos de UX para celular

Base teórica e métricas que o agente `ui-reviewer` (`.claude/agents/ui-reviewer.md`) usa para revisar telas. Cada regra diz **de onde vem**, **o que exige no Cantaê** e **como medir**.

Ordem de precedência continua a do `AGENTS.md`: PRD > `UI_SPEC.md` > `UI_GUIDELINES.md` > `DESIGN_SYSTEM.md`. Este arquivo explica o porquê das regras e acrescenta métricas; quando um número aqui for mais exigente que outro documento, vale o mais exigente, e o conflito é registrado como sugestão.

## 1. Contexto de uso que guia tudo

- **Cantor:** fone de ouvido, celular na mão ou na estante, olha a tela "de relance" entre frases (PRD UX §3.2).
- **Mestre:** em pé diante do grupo, celular numa mão, a outra livre (PRD UX §3.1).
- **Consequência:** uma mão, polegar, pouco tempo de atenção, sala às vezes com pouca luz. As regras abaixo priorizam esse cenário.

## 2. Fundamentos

### F1 — Lei de Fitts (alvo grande e perto é mais rápido)
- **Fonte:** P. M. Fitts, "The information capacity of the human motor system in controlling the amplitude of movement", *Journal of Experimental Psychology* 47(6), 1954.
- **Diz:** o tempo para atingir um alvo cresce com a distância e diminui com o tamanho do alvo.
- **No Cantaê:**
  - Ações frequentes do ensaio (tocar, pausar, mutar, trocar naipe, mix) são as **maiores** da tela e ficam **perto do polegar** (metade de baixo).
  - Botões relacionados ficam próximos; a ação primária do rodapé é a mais larga (`UI_GUIDELINES` §2).
  - Ação destrutiva **não** fica colada na primária nem do mesmo tamanho.
- **Mede:** tamanho do alvo (dp) e posição vertical (terço da tela).

### F2 — Tamanho de alvo para o polegar
- **Fontes:**
  - P. Parhi, A. Karlson, B. Bederson, "Target size study for one-handed thumb use on small touchscreen devices", *MobileHCI 2006*: **9,2 mm** para toques isolados e **9,6 mm** para toques em sequência não pioram desempenho nem preferência.
  - Android, *Make apps more accessible*: alvo de pelo menos **48×48 dp**.
  - Apple HIG, *Accessibility*: controle padrão **44×44 pt**, mínimo 28×28 pt.
- **No Cantaê:** área de toque ≥ **48×48 dp** (≈ 9 mm) em tudo; controles do ensaio, de preferência ≥ 56 dp. Entre alvos vizinhos, espaço suficiente para não errar (ver F3).
- **Mede:** `meetsGuideline(androidTapTargetGuideline)` + leitura do código (`minimumSize`, `SizedBox`, `constraints`).

### F3 — Zona do polegar e precisão por região
- **Fontes:**
  - S. Hoober, "How Do Users Really Hold Mobile Devices?", *UXmatters*, fev. 2013 (≈ 1.300 observações): entre quem tocava a tela, **49%** uma mão, **36%** aninhado (segura com uma, toca com a outra), **15%** duas mãos.
  - S. Hoober, "Design for Fingers, Touch, and People, Part 3", *UXmatters*, jul. 2017: o toque é mais preciso no **centro (≈ 7 mm)**, pior nas **bordas (≈ 9 mm)** e nos **cantos (≈ 12 mm)**; mantenha ações catastróficas longe de vizinhos arriscados.
- **No Cantaê:**
  - Controles de ensaio no **terço inferior ou centro** da tela; nada crítico nos **cantos superiores**.
  - Alvos encostados na borda ou no canto ganham área maior.
  - Ações destrutivas ("Encerrar sala", "Apagar") nunca ao lado de uma ação frequente.
- **Mede:** posição de cada ação frequente (topo / meio / baixo; canto ou não).

### F4 — Lei de Hick-Hyman (menos opções, decisão mais rápida)
- **Fontes:** W. E. Hick, "On the rate of gain of information", *Quarterly Journal of Experimental Psychology* 4(1), 1952; R. Hyman, "Stimulus information as a determinant of reaction time", *Journal of Experimental Psychology* 45(3), 1953.
- **Diz:** o tempo de decisão cresce com o número de alternativas (de forma logarítmica).
- **No Cantaê:**
  - **Uma** ação primária por tela (`AGENTS.md`).
  - No máximo **5** escolhas visíveis num mesmo grupo sem hierarquia (barra inferior 3–5; rodapé ≤ 2 botões).
  - Listas longas (biblioteca, naipes extras) têm busca, filtro ou agrupamento.
- **Mede:** número de ações tocáveis por grupo e por tela; número de primárias.

### F5 — Memória de trabalho (reconhecer em vez de lembrar)
- **Fonte:** N. Cowan, "The magical number 4 in short-term memory", *Behavioral and Brain Sciences* 24(1), 2001: o limite fica perto de **4 blocos** de informação.
- **No Cantaê:**
  - A pessoa não precisa lembrar dados de uma tela para usar em outra (código, naipe, atraso): mostre de novo onde é usado.
  - Informação em blocos de até ~4 itens relacionados (ex.: status da sala: conexão, pessoas, música, estado).
- **Mede:** dado exigido numa tela que só apareceu em outra; grupos com muitos itens sem divisão.

### F6 — Heurísticas de Nielsen
- **Fonte:** J. Nielsen, "10 Usability Heuristics for User Interface Design", 1994 (Nielsen Norman Group).
- **No Cantaê (as que mais pesam):**
  - **Estado visível do sistema:** conexão, sincronização, quem está pronto, gravando/salvando — sempre visível e anunciado (região viva).
  - **Prevenção de erros:** desabilitar com explicação, validar antes de enviar, `ConfirmSheet` no destrutivo.
  - **Controle e liberdade:** voltar sempre possível; desfazer quando der.
  - **Reconhecer em vez de lembrar:** ver F5.
  - **Consistência:** mesmos componentes e palavras em todas as telas (`COMPONENTS.md`).
  - **Mensagens de erro que ajudam:** diz o que houve e o que fazer, sem jargão.
- **Mede:** checklist por tela, com severidade (seção 4).

### F7 — Tempo de resposta
- **Fonte:** J. Nielsen, *Usability Engineering*, 1993, sobre R. B. Miller, "Response time in man-computer conversational transactions", 1968: **0,1 s** parece instantâneo; **1 s** mantém o fluxo; **10 s** é o limite da atenção.
- **No Cantaê:**
  - Todo toque tem retorno visual em ≤ 0,1 s (estado pressionado, seleção).
  - Operação de 1–10 s mostra carregamento no próprio controle; > 10 s mostra progresso e permite cancelar.
  - Trabalho pesado fora da thread de UI (`CLAUDE.md`).
- **Mede:** ação assíncrona sem estado de carregamento; trabalho pesado no `build`/handler.

### F8 — Gestalt (agrupamento visual)
- **Fonte:** princípios da Gestalt (Wertheimer, 1923; ver também Palmer, 1992, "região comum").
- **No Cantaê:** proximidade, semelhança e região comum: o que é relacionado fica junto no mesmo `surface`; espaçamento maior entre grupos do que dentro deles (escala de `DESIGN_SYSTEM.md` §4).
- **Mede:** espaçamento dentro do grupo < espaçamento entre grupos; um assunto por card.

### F9 — Texto legível e escalável
- **Fontes:** Apple HIG, *Typography* (texto padrão 17 pt, mínimo 11 pt; adaptar o layout a todos os tamanhos; empilhar em vez de truncar); Apple HIG, *Accessibility* (ampliar texto até **200%**); Android 14, *Non-linear font scaling to 200%*; contraste **4,5:1** (texto < 18 pt) e **3:1** (≥ 18 pt ou negrito), níveis WCAG AA citados por Apple e Android.
- **No Cantaê:** regras de `UI_GUIDELINES.md` §2.1. Para leitura de relance (Cantor), letra ativa e estados de áudio nunca abaixo de `body` (16) e sempre com contraste AA nos dois temas.
- **Mede:** testes em 1.0 / 1.3 / 2.0 × 320 / 390 dp; `meetsGuideline(textContrastGuideline)`.

### F10 — Navegação
- **Fontes:** Material 3 / Android, *Navigation bar* (3–5 destinos de mesma importância, janelas compactas); Apple HIG, *Tab bars* (navegação, não ações; rótulos; manter visível; não esconder nem desabilitar aba).
- **No Cantaê:** `UI_GUIDELINES.md` §2.2.
- **Mede:** número de abas, rótulos, ação dentro da barra, barra em fluxo fechado.

## 3. Métricas

### M1 — Toques até a tarefa (automático, pelo código e rotas)
Conta toques a partir do ponto de partida indicado, sem contar digitação.

| Tarefa | Partida | Máximo |
|---|---|---|
| Tocar / pausar para todos (Mestre) | Sala do Mestre | **1** |
| Mutar / trocar naipe / ajustar mix (Cantor) | Tela do Cantor | **1** (trocar naipe: **2** quando as opções não cabem numa linha e o seletor mostra só o escolhido + "Trocar", para a letra não perder espaço; ver `NaipeSelector`) |
| Abrir uma música | Biblioteca | **1** |
| Ensaiar sozinho uma música | Biblioteca | **2** |
| Criar sala | Biblioteca (ou aba Ensaiar) | **1** + aprovações |
| Entrar numa sala | Biblioteca (ou aba Ensaiar) | **2** + código |
| Salvar atrasos | Alinhamento | **1** |
| Apagar todos os dados | Perfil | 2 etapas + confirmação digitada (de propósito, `AGENTS.md`) |

Ultrapassar o máximo de uma tarefa crítica do ensaio (as duas primeiras linhas) é severidade **4**; das outras tarefas, **3**.

### M2 — Tempo estimado (KLM, automático)
- **Fonte:** S. Card, T. Moran, A. Newell, *The Psychology of Human-Computer Interaction*, 1983 (Keystroke-Level Model). Extensão para celular: P. Holleis et al., "Keystroke-Level Model for Advanced Mobile Phone Interaction", *CHI 2007*.
- **Uso:** comparar versões de um fluxo, não prever tempo exato. Some operadores por tarefa:
  - **M** (preparação mental, uma decisão): ≈ 1,2 s
  - **T** (toque num alvo, equivalente ao K de tecla): ≈ 0,36 s
  - **R** (espera do sistema): o tempo real
- Valores aproximados vindos de material de ensino baseado em Holleis (2007); antes de publicar números absolutos, conferir no artigo. Uma mudança que **aumenta** o tempo estimado de uma tarefa crítica precisa de justificativa.

### M3 — Posição das ações frequentes (automático)
Para cada ação frequente da tela: terço vertical (topo / meio / baixo) e se está num canto. Meta: ações do ensaio no terço de baixo ou no centro; nenhuma ação frequente nos cantos de cima (F3).

### M4 — Carga de escolha (automático)
Por tela: número de primárias (meta 1), maior grupo de escolhas sem hierarquia (meta ≤ 5), número total de alvos tocáveis visíveis sem rolar (informativo).

### M5 — Acessibilidade (testes de widget)
`androidTapTargetGuideline`, `iOSTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline` passando; sem overflow em 1.0 / 1.3 / 2.0 × 320 / 390 / 600 dp.

### M6 — Com pessoas (beta, T7.5 — não automático)
- **SUS** (J. Brooke, "SUS: A quick and dirty usability scale", 1996): 10 perguntas, nota 0–100; **68** é a média de referência (Bangor, Kortum e Miller, 2008; Sauro, 2011). Meta do beta: ≥ 68, ideal ≥ 80.
- **SEQ** (Single Ease Question, 1–7) depois de cada tarefa de M1.
- Taxa de sucesso por tarefa e erros (toque errado, voltar sem querer).

## 4. Severidade (Nielsen, *Severity Ratings for Usability Problems*, 1994)

| Nota | Significado | Ação |
|---|---|---|
| 0 | Não é problema | — |
| 1 | Cosmético | Corrigir se sobrar tempo |
| 2 | Menor | Corrigir antes do beta |
| 3 | Maior | Corrigir antes de concluir a tarefa |
| 4 | Catástrofe | Bloqueia: não concluir |

Exemplos no Cantaê: ação crítica do ensaio a 2+ toques = 3; ação destrutiva sem confirmação = 4; texto cortado em 200% = 3; título quebrando palavra = 2; sem região viva para status de sala = 3.

## 5. Limites desta revisão

- Revisão por código e teste estima; não substitui pessoas usando o app. Os números de F2/F3 são médias de estudos — servem de piso, não de garantia.
- Curva de fonte não linear do Android 14 e leitor de tela real só aparecem no aparelho (`docs/device-test-*.md`).
