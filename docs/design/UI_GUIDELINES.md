# Cantaê — UI Guidelines

> Regras de construção de telas e de comportamento dos componentes.
> Tokens em `DESIGN_SYSTEM.md`. Componentes em `COMPONENTS.md`. Telas em `UI_SPEC.md`.

---

## 1. Princípios

### UI
- **Hierarquia visual.** Em cada tela, a ordem de leitura é: título → conteúdo principal → ação principal. Use tamanho e peso antes de cor.
- **Consistência.** O mesmo componente tem a mesma aparência e o mesmo comportamento em todas as telas. Não crie variações locais.
- **Contraste e legibilidade.** AA no mínimo. Corpo ≥ 15 px. Letra cantada ativa ≥ 30 px.
- **Feedback visual.** Toda interação responde em até 100 ms (estado visual) e, quando muda algo fora da tela, com um toast.
- **Espaço em branco.** Agrupe pelo espaço; separe grupos com 18–24 px. Evite bordas para separar o que o espaço já separa.

### UX
- **Centralidade no usuário.** Mestre conduz sob pressão; Cantor olha de relance; Visitante só acompanha. Projete para esses três momentos.
- **Menos esforço.** Ações críticas do ensaio (iniciar, pausar, mutar, trocar naipe) em **um toque**, sem navegação.
- **Padrões da plataforma.** Voltar no topo esquerdo, folhas inferiores para confirmação, controles nativos para slider e switch.
- **Controle e prevenção de erro.** Sempre há saída. Ações irreversíveis pedem confirmação explicando a consequência.
- **Acessibilidade.** Leitor de tela, contraste, fonte do sistema até 200% e área de toque ≥ 48×48 dp (44 é o mínimo absoluto do iOS).

---

## 2. Estrutura de uma tela

```
┌──────────────────────────────┐
│ Topo: [Voltar/Sair]   [Status│ ← pílulas 48 px, margem 20
│ Título                        │ ← titlePage / titleHub
│ Subtítulo ou metadado         │
│                               │
│ Conteúdo (grupos em surface)  │ ← rolável
│                               │
│ Rodapé: [Secundária][Primária]│ ← fixo, 54–60 px
└──────────────────────────────┘
```

- **Topo:** à esquerda, navegação ("‹ Biblioteca", "Voltar", "Sair", "Cancelar"). À direita, status ou ação de contexto.
- **Rodapé fixo:** no máximo **uma** ação primária (verde). Secundária à esquerda, primária à direita e mais larga.
- **Conteúdo:** grupos `surface` com raio 16–18, linhas separadas por `divider`.

## 2.1 Responsividade e fonte do sistema

Base: Flutter *Adaptive and responsive design*, Material 3 *window size classes*, Apple HIG *Typography*, Android 14 *nonlinear font scaling*.

- O layout depende da **largura disponível** (`MediaQuery.sizeOf`, `LayoutBuilder`), nunca do tipo de aparelho nem da orientação. Alvo: celular compacto (< 600 dp), de **320 a 599 dp**. A partir de 600 dp, o conteúdo ganha largura máxima e fica centralizado.
- **Título grande nunca divide a linha com ações.** As pílulas do topo (voltar, "Importar") ficam na linha de cima; o título vem embaixo, com a largura toda.
- Texto em linha com outros elementos fica em `Expanded`/`Flexible`. Com fonte grande, a linha **reorganiza** (empilha ou quebra) em vez de cortar. Truncar só onde o texto completo está a um toque.
- O app nunca substitui a escala de fonte do sistema. Teto só onde a UI_SPEC permite ("Regras de layout comuns": títulos até 1,6×, selos e números grandes até 1,3×), aplicado só naquele widget e registrado na lista "Tetos de escala" do `DESIGN_SYSTEM.md` §3. Os rótulos da barra inferior (§2.2) também estão nessa lista.
- Contêiner com texto não tem altura fixa; altura fixa só para ícone e área de toque.
- Com o teclado aberto, o campo em foco continua visível.

## 2.2 Barra de navegação inferior

Base: Material 3 *Navigation bar*, Apple HIG *Tab bars*.

- Só para **3 a 5 destinos de primeiro nível**, de mesma importância. Cada item: ícone + **rótulo sempre visível** (uma palavra). O item ativo se distingue por mais que cor.
- Só navega: ações ("Criar sala", "Importar") ficam no rodapé ou no topo da tela, nunca como aba.
- Aparece em todas as telas de primeiro nível e some em fluxos fechados (sala, Studio, onboarding). Aba nunca é escondida nem desabilitada; seção vazia explica por quê.
- Cada aba guarda sua própria pilha e rolagem; tocar na aba ativa volta ao início dela.
- Nunca corta rótulo: o rótulo segue a fonte do sistema até a maior escala em que os três cabem inteiros na largura de cada item; acima disso, para ali (`DESIGN_SYSTEM.md` §3). Fica acima da área segura; o rodapé de ação da tela, quando existe, fica acima da barra.
- Voltar do sistema: na raiz de uma aba que não é a inicial, vai à aba inicial; na raiz da aba inicial, fecha o app. Fora da raiz, volta à tela que abriu a atual, como o "‹".

## 3. Botões

| Tipo | Quando | Visual |
|---|---|---|
| Primário | A ação principal da tela | `accent`, texto `onAccent`, pílula, 54–60 px |
| Secundário | Alternativa à principal | `fillSecondary`, texto `text` |
| Tonal | Ação dentro de card | `fillOnSurface` ou `accentSoft` |
| Destrutivo tonal | Iniciar algo destrutivo | `dangerBg`, texto `onDanger` |
| Destrutivo sólido | Confirmação final | `dangerSolid`, texto branco |
| Desabilitado | Pré‑condição não atendida | `fillField`, texto `text2` + **explicação visível** |

Regras:
- O rótulo é **um verbo + objeto**: "Criar sala", "Pedir entrada", "Salvar atrasos", "Iniciar para todos". Nunca "OK", "Enviar" genérico ou só ícone.
- Nunca dois botões primários na mesma tela.
- Botão bloqueado nunca fica escondido sem contexto nem clicável sem efeito: aparece desabilitado com uma frase do porquê.

## 4. Feedback

| Situação | Resposta |
|---|---|
| Seleção (segmento, rádio, naipe) | Muda o estado visual na hora |
| Ação com efeito fora da tela (trocar naipe, silenciar, mudar tema, compartilhar nome) | **Toast** com o resultado em linguagem simples |
| Operação longa (backup, carregar faixa, exportar) | Barra de progresso + texto do que está acontecendo |
| Erro recuperável | Banner na tela com o que houve + ação que resolve |
| Ação destrutiva | Folha de confirmação (seção 6) |

Toast: uma frase, sem jargão. Ex.: "Agora você ouve a faixa de Tenor." / "Seu fone está em silêncio. A música segue para o grupo."

## 5. Estados obrigatórios

Toda tela com dados implementa os estados abaixo (detalhe por tela em `UI_SPEC.md`).

| Estado | Regra |
|---|---|
| **Vazio** | Ícone discreto + título curto + uma frase + **uma** ação que resolve. Nunca tela em branco. |
| **Carregando** | Esqueleto ou texto "Carregando…" com o que está carregando. |
| **Degradado (rede)** | Banner com: o que houve, o efeito para o usuário, o que fazer. Ex.: "Pedro está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador." |
| **Erro** | Banner `dangerBg` com causa e ação ("Tentar de novo", "Abrir ajustes"). |
| **Sem permissão** | Explica a permissão em termos de benefício e leva aos ajustes. |
| **Bloqueado por papel** | Texto fixo dizendo quem pode fazer a ação ("Escolher naipe fica com os cantores"). |

## 6. Confirmações e ações destrutivas

- Use **folha inferior** com scrim.
- Título em pergunta ("Sair do ensaio?", "Apagar tudo deste aparelho?").
- Corpo explica a consequência concreta e como voltar atrás, se der.
- Botão seguro (Cancelar/Continuar) à esquerda; destrutivo à direita em `dangerSolid`.
- **Irreversível e amplo** (apagar todos os dados): duas etapas; a segunda exige digitar `APAGAR`. O botão final fica desabilitado até a palavra estar correta.
- Sobrescrever dados (importar e substituir): o destrutivo aparece como opção em vermelho e mostra um aviso do que será perdido antes de confirmar.

## 7. Naipes e papéis

- Selo de naipe: quadrado arredondado com letra em Geist Mono. Em seletores, ponto de cor + nome.
- Naipe sem faixa: contorno tracejado. Nunca cinza sólido (parece desabilitado).
- Papéis: **Mestre** controla sala; **Cantor** escolhe naipe e mix; **Visitante** só acompanha. A interface do Visitante não mostra controles que ele não pode usar, e diz por quê em uma frase fixa.

## 8. Letra sincronizada

- Três níveis: anterior (`lyricPast`, `text3`), **ativa** (`lyricActive` dentro de `surface`, com selo do naipe e dinâmica), próxima (`lyricNext`, `text2`).
- Quando a próxima linha é do naipe do usuário, o rótulo diz "Próxima é sua" na cor do naipe.
- Dinâmica por extenso: "piano", "mezzo-forte" (não só "p", "mf").
- A letra nunca é coberta por controles; o painel de mix fica abaixo.

## 9. Tema

- Claro é o padrão. Escuro é escolhido no Perfil (Claro / Escuro / Sistema).
- Todas as telas de ensaio (Cantor, Mestre, Visitante, Modo solo) e a Biblioteca já têm versão escura projetada.
- Nunca use cor fixa em widget: sempre token. Uma tela nova deve funcionar nos dois temas sem código extra.

## 10. Texto e tom

- Português do Brasil, frases curtas, segunda pessoa ("você").
- Diga o que aconteceu e o que fazer. Evite códigos técnicos na UI (mDNS, RTT, hash) — use "rede", "latência", "pacote íntegro".
- Proibido: "Potencialize", "Desbloqueie", "inteligente", "mágico", nomes de teste (Jane Doe, Acme). Use dados plausíveis do domínio.
- Números sempre em Geist Mono.
- Todo texto de UI fica em `lib/l10n/app_pt.arb`. Widget lê com `context.l10n.chave`, notifier com `ref.read(l10nProvider)`, código sem `context` nem `ref` com `l10nPtBr`. Plural sempre com `=0{...}`, porque em pt a forma `one` também cobre 0. O teste `ui_literal_guard_test.dart` reprova texto literal em `lib/presentation`.

## 11. Acessibilidade — checklist por tela

- [ ] Todo elemento interativo ≥ 48×48 dp de área de toque (o visual pode ser menor).
- [ ] Botões só com ícone têm rótulo acessível.
- [ ] Seletores expõem papel (radio, tab, switch) e estado (selecionado, ligado).
- [ ] Status dinâmico (sincronizado, aguardando, erro) anunciado como região viva.
- [ ] Contraste AA nos dois temas.
- [ ] Layout aguenta fonte do sistema em 130% e 200%, em 320 e 390 dp de largura, sem cortar texto, sem quebrar palavra no meio e sem empurrar ações para fora da tela.
- [ ] Plurais e contagens vêm da localização ("1 música", "2 músicas").
- [ ] Nenhuma informação só por cor.
- [ ] Animações respeitam "reduzir movimento".
