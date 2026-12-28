# Layout Matrix Coverage Specification

## Problem Statement

O épico #16 só fecha quando toda tela foi conferida em 320×640, 360×640, 390×844 e 600×960, com fonte em 100 %, 130 % e 200 %, nos temas claro e escuro. Nove telas ainda não passam por `expectLayoutMatrix` (`test/helpers/layout_matrix.dart`), então um corte de texto, um overflow ou um alvo menor que 48 dp nelas passa sem aviso. Sem aparelho físico, a matriz é a única verificação disponível hoje. `ComingSoonScreen` não tem rota e só existe no próprio teste.

## Goals

- [ ] As 9 telas e folhas abaixo passam pela matriz completa (4 tamanhos × 3 escalas × 2 temas = 24 combinações) em cada estado listado em LMX-01..LMX-19.
- [ ] Todo problema que a matriz encontrar é corrigido, ou fica registrado como limite aceito pelo usuário na UI_SPEC.
- [ ] `ComingSoonScreen` e o teste dela deixam de existir.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Telas que já usam `expectLayoutMatrix` | Já cobertas. |
| `RoomMemberScreen` | Só escolhe entre Cantor e Visitante; as duas telas são cobertas. |
| Testes em aparelho, leitor de tela real | Sem aparelho; segue nos roteiros `docs/device-test-*.md`. |
| Revisão do `ui-reviewer` em todas as telas | Próxima etapa do épico #16, depois desta. |
| Golden tests | A matriz já checa overflow, alvo de toque, rótulo e contraste; não há golden no projeto. |
| Studio, Backup local | Studio já coberto; Backup local não tem tela implementada. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Rodapé com dois botões quando um rótulo não cabe (achado no T2) | Empilhar na largura toda, secundário em cima, principal embaixo (`FooterButtonPair`) | Palavra única não quebra; nenhuma divisão lado a lado cabe a 320 dp e 200 %; principal na zona do polegar | y (2026-12-28) |
| Título do `EmptyState` corta uma palavra longa a 320 dp e 200 % (achado no T6) | Teto de 1,6× no título, registrado no DESIGN_SYSTEM §3 | Regra "títulos até 1,6×" da UI_SPEC; o COMPONENTS.md já trata o título como 28/700 | y (2026-12-28) |
| Banners de erro do Modo solo empurram "Pausar" para fora da tela a 320/360×640 e 200 % (ui-reviewer, sev. 3) | Banners "Trecho recusado" e "Metrônomo desligado" saem do rodapé fixo e vão para a área que rola, abaixo do título, como na Tela do Cantor | O rodapé fica só com progresso e ações; mesmo padrão da Tela do Cantor | y (2026-12-28) |
| Teto de 1,6× no título da `ConfirmSheet` | Mantido e registrado no DESIGN_SYSTEM §3 | Mesma regra "títulos até 1,6×" da UI_SPEC | y (2026-12-28) |
| Quais estados entram na matriz | O estado com mais conteúdo de cada tela, mais os estados que trocam o rodapé ou acrescentam banner/`EmptyState` (lista por requisito abaixo). Estados que só trocam um texto curto ficam de fora. | 24 combinações por estado; cobrir todos os estados do Editor de letra e do Visitante custaria minutos de suíte sem achar nada que o estado maior não ache. | n |
| O que fazer quando uma combinação falha | Corrigir o layout na mesma tarefa, com o teste da matriz vermelho antes da correção. Se a única correção mudar o comportamento descrito na UI_SPEC (esconder conteúdo, tirar ação do rodapé), parar e perguntar; o usuário decide se vira limite aceito. | Mesmo critério da room-low-screens (RLS-02); limites aceitos são decisão do usuário. | n |
| O que cada combinação verifica | O que `expectLayoutMatrix` já verifica (sem exceção de layout, `androidTapTarget`, `iOSTapTarget`, `labeledTapTarget`, `textContrast`) mais `expectTextNotCut` no título e no rótulo de cada botão do rodapé. | Mesmo padrão dos testes de matriz existentes (ex.: `profile_screen_test.dart`). | n |
| Onde ficam os testes | No arquivo de teste já existente de cada tela, reaproveitando seus fakes. | Sem helper novo; segue o padrão do projeto. | n |
| Limites de crescimento da fonte | Os da UI_SPEC ("Regras de layout comuns"): títulos até 1,6×, selos e números grandes até 1,3×, resto até 2×. Um texto que cresce além do limite conta como falha. | Já é regra do projeto. | n |

**Open questions:** none - all resolved or logged above (required before the spec is confirmed).

---

## User Stories

### P1: Telas cobertas pela matriz ⭐ MVP

**User Story**: Como cantor com fonte grande ou celular pequeno, quero que toda tela caiba sem cortar texto nem esconder ação, para usar o app sem depender de quem testou no meu aparelho.

**Why P1**: É critério de pronto do épico #16 e a única verificação possível sem aparelho.

**Acceptance Criteria** (each line is one EARS pattern):

1. WHEN o Primeiro uso é mostrado em cada um dos passos 1, 2 e 3 THEN o teste SHALL passar a matriz completa sem falha. (LMX-01)
2. WHEN o Detalhe da música é mostrado com uma música completa que tem um naipe personalizado e o banner de corte pendente THEN o teste SHALL passar a matriz completa sem falha. (LMX-02)
3. WHEN o Detalhe da música é mostrado com uma música incompleta THEN o teste SHALL passar a matriz completa sem falha. (LMX-03)
4. WHEN o Editor de letra é mostrado editando uma letra com linhas marcadas THEN o teste SHALL passar a matriz completa sem falha. (LMX-04)
5. WHEN o Editor de letra é mostrado vazio (sem linhas) THEN o teste SHALL passar a matriz completa sem falha. (LMX-05)
6. WHEN o Editor de letra é mostrado com o banner de erro ao salvar THEN o teste SHALL passar a matriz completa sem falha. (LMX-06)
6b. WHEN o Editor de letra é mostrado marcando, com o áudio tocando (rodapé com "Marcar agora", "Pausar" e "Salvar letra") THEN o teste SHALL passar a matriz completa sem falha. (LMX-26)
7. WHEN o Modo solo é mostrado pronto, com faixas e letra THEN o teste SHALL passar a matriz completa sem falha. (LMX-07)
8. WHEN o Modo solo é mostrado no erro de leitura THEN o teste SHALL passar a matriz completa sem falha. (LMX-08)
9. WHEN o Histórico de ensaios é mostrado com ensaios THEN o teste SHALL passar a matriz completa sem falha. (LMX-09)
10. WHEN o Histórico de ensaios é mostrado vazio THEN o teste SHALL passar a matriz completa sem falha. (LMX-10)
11. WHEN o Histórico de ensaios é mostrado no erro de leitura THEN o teste SHALL passar a matriz completa sem falha. (LMX-11)
12. WHEN Importar `.cantae` é mostrado no pacote inválido THEN o teste SHALL passar a matriz completa sem falha. (LMX-12)
13. WHEN a folha de conflito é mostrada com "Substituir a minha" escolhido (aviso visível) THEN o teste SHALL passar a matriz completa sem falha. (LMX-13)
14. WHEN Seus dados é mostrado com o espaço calculado THEN o teste SHALL passar a matriz completa sem falha. (LMX-14)
15. WHEN a etapa 2 do apagar tudo é mostrada com "APAGAR" digitado THEN o teste SHALL passar a matriz completa sem falha. (LMX-15)
16. WHEN a Tela do Visitante é mostrada com áudio liberado, tocando, com letra THEN o teste SHALL passar a matriz completa sem falha. (LMX-16)
17. WHEN a Tela do Visitante é mostrada sem música THEN o teste SHALL passar a matriz completa sem falha. (LMX-17)
18. WHEN a Tela do Visitante é mostrada com o banner de falha ao carregar THEN o teste SHALL passar a matriz completa sem falha. (LMX-18)
19. WHEN a folha do nome na sala é mostrada com o nome vazio (dica visível) THEN o teste SHALL passar a matriz completa sem falha. (LMX-19)
20. The matrix test of each state SHALL assert with `expectTextNotCut` the screen title and the label of every footer button visible in that state. (LMX-20)
21. IF uma combinação falha e a correção mudaria o comportamento descrito na UI_SPEC THEN o autor SHALL parar e registrar a decisão do usuário na UI_SPEC antes de seguir. (LMX-21)

**Independent Test**: `flutter test` nos 9 arquivos de teste citados; a saída nomeia a combinação que falha.

---

27. WHEN o Modo solo mostra ao mesmo tempo os banners "Trecho recusado" e "Metrônomo desligado" THEN o teste SHALL passar a matriz completa com "Pausar" inteiro dentro da tela. (LMX-27)
28. WHEN o Estúdio é mostrado vazio e com a fonte sumida THEN o teste SHALL passar a matriz completa sem falha. (LMX-28)
29. WHEN o `FooterButtonPair` põe os dois botões lado a lado THEN os dois SHALL ter a mesma altura, a do mais alto. (LMX-29)
30. WHEN um erro novo do Modo solo aparece com a lista rolada para baixo THEN a lista SHALL rolar até o banner, que fica visível. (LMX-30)

### P2: Remover a tela morta

**User Story**: Como mantenedor, quero que `ComingSoonScreen` suma, para não manter nem cobrir na matriz uma tela que ninguém abre.

**Why P2**: Reduz código; não muda nada para quem usa o app.

**Acceptance Criteria**:

1. The codebase SHALL contain no `ComingSoonScreen` class, file, test or string used only by it. (LMX-22)
2. WHEN `ComingSoonScreen` é removida THEN `flutter analyze` SHALL report no issues and the full `flutter test` suite SHALL pass. (LMX-23)

**Independent Test**: `grep -r ComingSoon lib test` sem resultado; análise e suíte verdes.

---

## Edge Cases

- IF uma tela só fica correta depois de carregar dados THEN o teste SHALL usar `settle: true` para checar o estado carregado, não o indicador. (LMX-24)
- WHEN a combinação é 320×640 a 200 % THEN o rodapé SHALL manter a ação principal visível sem rolar, como manda a UI_SPEC (três zonas). (LMX-25)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| LMX-01 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-02 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-03 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-04 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-05 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-06 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-07 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-08 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-09 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-10 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-11 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-12 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-13 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-14 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-15 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-16 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-17 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-18 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-19 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-20 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-21 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-22 | P2: Remover a tela morta | Execute | Verified |
| LMX-23 | P2: Remover a tela morta | Execute | Verified |
| LMX-24 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-25 | P1: Telas cobertas pela matriz | Execute | Verified (spec-precision note: screens not listed) |
| LMX-26 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-27 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-28 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-29 | P1: Telas cobertas pela matriz | Execute | Verified |
| LMX-30 | P1: Telas cobertas pela matriz | Execute | Needs Fix (iteration 3: loop-error path and ensureVisible untested) |

**Coverage:** 30 total, 30 mapped to tasks, 0 unmapped. 29 Verified, LMX-30 Needs Fix (iteration 3).

---

## Success Criteria

- [ ] 20 estados × 24 combinações passam em `flutter test`.
- [ ] Nenhuma ocorrência de `ComingSoon` em `lib/` e `test/`.
- [ ] Suíte completa, `flutter analyze` e o CI do PR verdes.
