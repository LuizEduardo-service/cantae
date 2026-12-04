# profile-privacy Context

**Gathered:** 2026-12-04
**Spec:** `.specs/features/profile-privacy/spec.md`
**Status:** Ready for design

---

## Feature Boundary

Onboarding de primeiro uso (UI_SPEC §6.1), Perfil e Preferências (§6.13) e Privacidade e exclusão (§6.17): perfil local com nome, foto e naipe padrão, tema salvo, "Meu nome" nas salas e exclusão total dos dados (RF55–RF57, RF59, RF61, RF62, RF23).

---

## Implementation Decisions

| # | Área | Decisão |
| --- | --- | --- |
| D1 | Requisitos Should | Entram foto (RF56) e espaço por categoria (RF59). "Exportar meus dados" (RF60) fica para a feature do pacote `.cantae`. |
| D2 | "Meu nome" desligado | O pedido de entrada chega ao Mestre como "Cantor sem nome". |
| D3 | Foto nas salas | Fica para depois: sem switch "Minha foto" e sem envio de foto pela rede. A foto fica só no aparelho. |

### Agent's Discretion

Nenhuma área ficou como "você decide".

### Declined / Undiscussed Gray Areas → Assumptions

Passos 1 e 3 do onboarding, quem vê o onboarding, nome da sala com "Meu nome" desligado, categorias de espaço, nota do NAS, sala ativa, falha na exclusão, id novo, limites da foto e textos do tema estão na tabela de suposições do spec confirmadas (`Confirmed? = y`).

---

## Specific References

- UI_SPEC §6.1, §6.13, §6.17; COMPONENTS `ChoiceTile`, `CantaeSwitch`, `StorageBar`, `ConfirmSheet`.
- PRD consolidado, seção "Perfil e preferências": a foto nunca é enviada automaticamente; a exclusão total remove perfil, preferências, biblioteca, históricos, temporários e logs.

---

## Deferred Ideas

- Exportar meus dados (RF60), junto com o pacote `.cantae`.
- Switch "Minha foto" e foto no pedido de entrada (protocolo v5).
- Preferências de áudio e ensaio (volumes padrão, tela ligada).
- Naipe padrão pré-selecionado na sala ou no solo.
