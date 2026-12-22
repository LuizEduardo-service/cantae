# L10n Specification

Etapa 2 da épica #16, parte 2 de 2. Cobre a #12 (localização). Depende de `layout-base`, já no `develop`.

## Problem Statement

O `AGENTS.md` §3 exige "Toda string vem do arquivo de localização; nada hardcoded", mas o projeto não tem arquivo de localização. Os textos estão escritos nos widgets e também nos notifiers (`lyrics_editor_notifier.dart:287`, `solo_player_notifier.dart:31`). Contagens montadas à mão erram o plural ("Sincronizar letra · 1 linhas", `song_detail_screen.dart:264`). O `MaterialApp` não declara idioma, então os textos internos do Material (dica "Back", seletores) saem em inglês.

## Goals

- [ ] O app roda em pt-BR com textos vindos de um único ARB, inclusive os do Material.
- [ ] Componentes compartilhados e telas fora do redesenho não têm texto de interface literal.
- [ ] Um teste impede texto literal novo em `lib/presentation/`, exceto nos arquivos que a #14 vai refazer.
- [ ] Toda contagem dessas telas usa plural ICU.

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Telas Biblioteca, Perfil, Sala do Mestre, Sala do Cantor, Criar sala, Entrar em sala (e seus notifiers: `library_providers`, `profile_notifier`, `master_room_notifier`, `master_loop_control`, `singer_room_notifier`, `host_room_notifier`, `join_room_notifier`) | Redesenho #14 refaz essas telas; migram lá (decisão do usuário, 2026-12-21). Inclui o "1 músicas" da Biblioteca |
| Outros idiomas além de pt-BR | PRD é só pt-BR |
| Mudar o texto de alguma frase | Migração move o texto sem reescrever; revisão de texto é outra tarefa |
| Mensagens de log, exceções e textos de `domain/`, `data/`, `infrastructure/` | Não são interface; o domínio não conhece localização (CLAUDE.md) |
| Nome de mês em `formatRehearsalDate` via `intl` | Já sai em pt-BR; troca só se a tarefa de formatação pedir |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Escopo das telas | Infra, componentes compartilhados e telas fora do redesenho | Telas da #14 seriam migradas duas vezes | y (usuário, 2026-12-21) |
| Ferramenta | `flutter_localizations` + `intl` do SDK, `generate: true`, `l10n.yaml`, ARB `lib/l10n/app_pt.arb`, classe gerada em `lib/l10n/` | Padrão do Flutter; o pacote sintético foi removido, o código gerado fica em `lib/` (docs.flutter.dev, Context7) | y (usuário, 2026-12-22) |
| Idioma | `locale: pt_BR`, `supportedLocales: [pt_BR]` | PRD só pt-BR | y (AGENTS.md §3) |
| Acesso nos widgets | Extensão `context.l10n`: usa `AppLocalizations.of(context)` e, sem delegate, o pt-BR direto | 98 `MaterialApp` em 75 testes não registram delegate; com um só idioma o resultado é o mesmo. Um teste do `CantaeApp` real garante o delegate em produção | y (usuário, 2026-12-22) |
| Acesso nos notifiers | Provider `l10nProvider` com o pt-BR | Notifiers não têm `BuildContext`; mudar o estado para códigos seria refazer a camada | y (usuário, 2026-12-22) |
| Arquivos gerados | Versionados no git | Compilam sem passo extra no CI e nos testes | y (usuário, 2026-12-22) |
| Guarda contra texto literal | Teste Dart que varre `lib/presentation/**.dart` (fora de `l10n/` gerado e `theme/`) e falha em literal com cara de frase; lista de arquivos isentos = telas da #14; `// l10n-ignore` na linha para exceção pontual | Roda dentro do `flutter test`, sem mudar o gate | y (usuário, 2026-12-22) |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Infraestrutura de localização ⭐ MVP

**User Story**: Como quem mantém o app, quero um lugar único para os textos, para revisar e corrigir frases sem caçar no código.

**Why P1**: Sem ela nada mais desta feature existe.

**Acceptance Criteria**:

1. The `CantaeApp` SHALL declarar `locale` `Locale('pt')` (no Flutter, `pt` é o português do Brasil; Portugal é `pt_PT`), `supportedLocales` só com ele e os delegates de `AppLocalizations` e `GlobalMaterialLocalizations`. <!-- L10N-01 -->
2. WHEN o `CantaeApp` real é montado THEN `AppLocalizations.of(context)` SHALL retornar uma instância (não nula) e `MaterialLocalizations.of(context).backButtonTooltip` SHALL estar em português ("Voltar"). <!-- L10N-02 -->
3. WHEN um widget usa `context.l10n` sem delegate registrado THEN a extensão SHALL devolver os textos pt-BR do ARB. <!-- L10N-03 -->
4. The `l10nProvider` SHALL devolver os textos pt-BR do ARB para os notifiers. <!-- L10N-04 -->

**Independent Test**: Teste do `CantaeApp` lendo uma chave do ARB e a dica de voltar do Material.

---

### P1: Textos dos componentes e telas fora do redesenho ⭐ MVP

**User Story**: Como cantor, quero ver as mesmas frases de hoje, agora vindas de um só lugar.

**Why P1**: É a regra do projeto (#12).

**Acceptance Criteria**:

1. The arquivos de `lib/presentation/widgets/`, `lib/presentation/formatting/`, `lib/presentation/routing/` e das telas e notifiers fora do redesenho SHALL obter todo texto de interface do ARB. <!-- L10N-05 -->
2. WHEN uma frase é migrada THEN o texto mostrado SHALL ser idêntico ao de antes (os testes de widget existentes que procuram o texto continuam passando sem mudar a frase esperada). <!-- L10N-06 -->
3. WHEN um texto tem parte variável (nome, número, tempo) THEN o ARB SHALL usar placeholder, e números continuam em `MonoNumbersText` / Geist Mono onde já estavam (conferido no diff e pelo ui-reviewer; sem teste próprio). <!-- L10N-07 -->

**Independent Test**: A suíte inteira passa sem mudar nenhuma frase esperada nos testes.

---

### P1: Plural correto nas contagens ⭐ MVP

**User Story**: Como regente, quero ler "1 linha", não "1 linhas".

**Why P1**: Erro visível hoje no Detalhe da música.

**Acceptance Criteria**:

1. WHEN o Detalhe da música mostra a contagem de linhas da letra com 1 linha THEN o botão SHALL dizer "Sincronizar letra · 1 linha". <!-- L10N-08 -->
2. WHEN a contagem é ≥ 2 THEN o texto SHALL usar o plural ("2 linhas"); sem linhas continua "Sincronizar letra · Letra não sincronizada", como hoje. <!-- L10N-09 -->
3. The contagens de faixas e linhas no aviso de conflito do pacote SHALL vir de mensagens plurais do ARB, com o mesmo texto de hoje ("1 faixa", "3 faixas"). <!-- L10N-10 -->

**Independent Test**: Teste de widget do Detalhe da música com 1 e 2 linhas.

---

### P2: Guarda contra texto literal

**User Story**: Como quem implementa as próximas etapas, quero que o teste me avise se eu esquecer um texto fora do ARB.

**Why P2**: Sem guarda a regra volta a quebrar na próxima tela.

**Acceptance Criteria**:

1. The teste de guarda SHALL falhar quando um arquivo não isento de `lib/presentation/` contém um literal de interface, citando arquivo e linha. <!-- L10N-11 -->
2. The teste SHALL considerar "literal de interface" uma string com uma letra maiúscula seguida de minúscula, ou com letra acentuada, ou com duas palavras separadas por espaço; e SHALL ignorar imports, `// l10n-ignore`, comentários e anotações. <!-- L10N-12 -->
3. The lista de isentos SHALL conter só os arquivos das telas e notifiers da #14 (Out of Scope), e cada entrada SHALL existir no disco. <!-- L10N-13 -->
4. WHEN um arquivo isento não tem mais literal THEN o teste SHALL falhar pedindo para tirá-lo da lista. <!-- L10N-14 -->

**Independent Test**: Self-test do verificador com um trecho de código com e sem literal.

---

## Edge Cases

- WHEN um texto tem aspas, apóstrofo ou chaves THEN o ARB SHALL produzir o mesmo texto (escape ICU correto). <!-- L10N-15 -->
- WHEN um texto é chave técnica (rota, asset, id de semântica de teste, nome de fonte) THEN ele SHALL ficar fora do ARB, marcado com `// l10n-ignore` se o teste o confundir com frase. <!-- L10N-16 -->

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| L10N-01 | P1: Infra | T1 | Verified |
| L10N-02 | P1: Infra | T1 | Verified |
| L10N-03 | P1: Infra | T2 | Verified |
| L10N-04 | P1: Infra | T2 | Verified |
| L10N-05 | P1: Textos | T4–T14 | Verified |
| L10N-06 | P1: Textos | T4–T14 | Verified |
| L10N-07 | P1: Textos | T4–T14 | Verified |
| L10N-08 | P1: Plural | T7 | Verified |
| L10N-09 | P1: Plural | T7 | Verified |
| L10N-10 | P1: Plural | T13 | Verified |
| L10N-11 | P2: Guarda | T3 | Verified |
| L10N-12 | P2: Guarda | T3 | Verified |
| L10N-13 | P2: Guarda | T3, T15 | Verified |
| L10N-14 | P2: Guarda | T3 | Verified |
| L10N-15 | Edge | T4 | Verified |
| L10N-16 | Edge | T4 | Verified |

**Coverage:** 16 total, 16 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Suíte completa e `flutter analyze` limpos, sem mudar frase esperada em teste existente.
- [ ] Teste de guarda verde com só os arquivos da #14 isentos.
- [ ] `AGENTS.md` / `UI_GUIDELINES.md` dizem onde fica o ARB e como usar `context.l10n`.
