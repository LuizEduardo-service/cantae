# room-visitor Context

**Gathered:** 2026-12-04
**Spec:** `.specs/features/room-visitor/spec.md`
**Status:** Ready for design

---

## Feature Boundary

O papel Visitante na sala de ensaio: entrar como Visitante, a Tela do Visitante (UI_SPEC §6.11), pedir e liberar áudio, e a garantia de que um Visitante não controla a sala nem recebe faixa sem liberação (RF33–RF36).

---

## Implementation Decisions

| # | Área | Decisão |
| --- | --- | --- |
| D1 | Como se vira Visitante | Os dois caminhos: quem entra escolhe "Cantor" ou "Visitante" em Entrar em sala, e o Mestre pode aprovar um pedido de Cantor como Visitante. |
| D2 | O que o Visitante ouve | Coro completo: todas as faixas no mesmo volume, sem naipe nem mix, com "Silenciar". A liberação vale até ele sair, também nas próximas músicas. |
| D3 | Tirar o áudio | Não existe. O Mestre só libera. |
| D4 | Música que o Visitante já tem | Toca sem pedir (RF36): nada é transferido. |

### Agent's Discretion

Nenhuma área ficou como "você decide".

### Declined / Undiscussed Gray Areas → Assumptions

Os demais pontos (limite de 8, contagem de prontos, onde o Mestre vê o pedido, pedido sem resposta ou recusado, selo de status, frase fixa, troca de Mestre, Biblioteca, atividade da sala, versão do protocolo, códigos de falha) estão na tabela de suposições do spec com `Confirmed? = n`.

---

## Specific References

- UI_SPEC §6.11 (card de áudio em três estados, letra sem "sua vez", frase fixa).
- PRD de UX §3.3 e princípio 4: o Visitante nunca vê um botão que não pode usar sem entender por quê.

---

## Deferred Ideas

- Tirar o áudio de um Visitante (D3).
- Trocar o papel de alguém já na sala.
