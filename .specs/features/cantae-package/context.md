# cantae-package Context

**Gathered:** 2026-12-07
**Spec:** `.specs/features/cantae-package/spec.md`
**Status:** Ready for design

---

## Feature Boundary

Exportar uma música como pacote `.cantae`, importar um pacote validando manifesto e hashes, resolver conflito com uma música existente (UI_SPEC §6.15, RF41, RF42) e "Exportar meus dados" em Seus dados (RF60).

---

## Implementation Decisions

| # | Área | Decisão |
| --- | --- | --- |
| D1 | Como o pacote sai do aparelho | Menu Compartilhar do sistema (nova dependência `share_plus`). |
| D2 | Música importada | Vira música criada neste aparelho, editável. |
| D3 | Exportar meus dados | JSON com perfil, preferências e histórico de ensaios; sem áudio nem foto. |

### Agent's Discretion

Nenhuma área ficou como "você decide".

### Declined / Undiscussed Gray Areas → Assumptions

Formato, conteúdo do manifesto, música sem faixas, música recebida, nome do arquivo, mesma música, "Manter as duas", "Substituir", escolha sem padrão, destino após importar, limites, versão nova, conteúdo do JSON e temporários estão na tabela de suposições do spec, confirmadas (`Confirmed? = y`).

---

## Specific References

- UI_SPEC §6.15 (folha de conflito com `ChoiceTile`s e botão que muda de texto e cor).
- PRD consolidado, "Pacote `.cantae`": ZIP, manifesto, hashes; nada pessoal; importação inválida não muda a biblioteca.
- `RoomSongManifest`, `ManifestPlanner` e `ReceivedSongStore` já descrevem e guardam uma música recebida da sala.

---

## Deferred Ideas

- Abrir `.cantae` tocando no arquivo fora do app.
- Exportar várias músicas num pacote.
- Importar "Meus dados".
