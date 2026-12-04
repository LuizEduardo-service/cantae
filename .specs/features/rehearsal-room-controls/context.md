# Controles da sala de ensaio Context

**Gathered:** 2026-11-29
**Spec:** `.specs/features/rehearsal-room-controls/spec.md`
**Status:** Ready for design

---

## Feature Boundary

Loop na sala (RF08–RF10), metrônomo da sala com volume local (RF51–RF53), Passar mestre (RF28) e o fechamento da sala por 30 min sem atividade com aviso aos 25 min (RNF-CONF-05). A inatividade por pessoa já é renovada por qualquer mensagem da pessoa (verificado no Design); nada a corrigir ali.

---

## Implementation Decisions

### D1 — Passar mestre: o novo Mestre assume a sala

- O aparelho escolhido passa a ser o ponto de conexão da sala: abre a sala com o mesmo código e anuncia "Sala de <novo Mestre>".
- Os demais se reconectam a ele sozinhos, sem nova aprovação, provando que estavam na sala.
- Música, fase, posição, loop e metrônomo continuam; o áudio não para durante a troca.
- O Mestre antigo vira Cantor e pode sair sem encerrar a sala.
- Alternativas recusadas: só a autoridade mudar (o aparelho antigo continuaria segurando a sala); deixar RF28 para depois.

### D2 — O que mantém a sala aberta

- Qualquer ação do Mestre (iniciar, pausar, continuar, loop, metrônomo, trocar música, aprovar ou recusar entrada, passar mestre, "Manter aberta") ou a música tocando.
- Aviso ao Mestre aos 25 min parado ("A sala fecha em 5 min sem atividade" + "Manter aberta"); aos 30 min a sala fecha para todos como em "Encerrar".
- Alternativa recusada: só ações do Mestre (uma música tocando sozinha fecharia a sala).

### Agent's Discretion

- Loop e metrônomo copiam o Modo solo (marcar início/fim só tocando, "Trecho recusado", "Metrônomo ♩ 72", linha "Metrônomo" com volume e M). Registrado como suposições no spec, para o usuário conferir.

### Declined / Undiscussed Gray Areas → Assumptions

Todos no spec, seção Assumptions & Open Questions (Confirmed = n): marcação do loop, fim antes do início, pausa com loop, troca de música, metrônomo sem andamento, volume do clique, "Silenciar", quem pode receber o mestre, prazo de 10 s, código e nome após passar, pedidos pendentes, aviso só para o Mestre, fechamento por inatividade, inatividade por pessoa mantida, protocolo v3.

---

## Specific References

- Modo solo (UI_SPEC §6.12) é a referência dos controles de loop e metrônomo.
- `PlaybackProgress` já tem região de loop e legenda "Repetindo trecho 0:41–1:12 · Mestre: Marina" (COMPONENTS.md).

---

## Deferred Ideas

- Definir andamento dentro da sala.
- Registrar ensaios em sala no histórico (RF38).
- Volume padrão do metrônomo no Perfil.
