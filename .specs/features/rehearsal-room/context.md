# Sala de ensaio (núcleo) Context

**Gathered:** 2026-11-28
**Spec:** `.specs/features/rehearsal-room/spec.md`
**Status:** Ready for design

---

## Feature Boundary

Substitui as salas provisórias da room-entry pela Sala do Mestre (UI_SPEC §6.9) e pela Tela do Cantor (§6.10/§6.10b), no núcleo do ensaio: preparar a música (enviar dados e faixas), mostrar quem está pronto, iniciar/pausar para todos com disparo agendado, escolher naipe, mix "minha voz × coro", letra sincronizada, estados de conexão (sincronizado / conexão fraca / sem rede com áudio continuando), reconexão e encerrar/sair.

Fica para a feature 2 (`rehearsal-room-controls`): loop (RF08–RF10), metrônomo da sala, Passar mestre (RF28), aviso de 30 min de inatividade. Visitante (§6.11) continua fora.

---

## Implementation Decisions

### Quando o Mestre pode iniciar

- **D1** "Iniciar para todos" fica ativo assim que o próprio aparelho do Mestre está pronto. Quem ainda carrega não bloqueia; o resumo do cabeçalho diz quem falta ("4 de 5 prontos · Pedro ainda carregando").
- **D2** Quem fica pronto (ou entra) com a música tocando começa a tocar sincronizado no ponto atual da sala, sem esperar o próximo início.

### Queda de rede do Cantor

- **D3** O áudio já carregado continua (RF22). O app tenta voltar sozinho; a tela mostra "Reconectando… tentativa N" e "Reconectar agora" força uma tentativa. O Mestre aceita de volta o mesmo aparelho, sem nova aprovação, por até 2 min depois da queda; a volta exige provar a chave da sessão anterior e refaz a troca de chaves. Depois de 2 min, só entrando de novo com aprovação.

### O Mestre também canta

- **D4** Sim. A Sala do Mestre tem o mesmo seletor de naipe e um mix próprio; o aparelho do Mestre toca a música e dispara o próprio áudio direto (PRD §7.1), sem esperar a própria mensagem.

### Música na sala

- **D5** O Mestre pode trocar a música da sala, só com a reprodução parada ou pausada, pela `SongChoiceSheet` existente. Todos voltam a preparar. A sala criada sem música usa o mesmo caminho.
- **D6** A música recebida fica na biblioteca do Cantor como `SongOrigin.received` (só leitura, RF12). Na próxima sala com a mesma música e os mesmos arquivos, nada é baixado de novo.

### Agent's Discretion

Nenhuma área foi deixada explicitamente a critério do agente.

### Declined / Undiscussed Gray Areas → Assumptions

Escritas na seção "Assumptions & Open Questions" da spec: pausar/continuar, fim da música, limites de conexão fraca, naipe inicial, valor inicial do mix, "Silenciar", letra na tela do Mestre, música de mesmo id já existente, notificação da tela bloqueada na sala, encerramento distinto de queda.

---

## Specific References

- UI_SPEC §6.9, §6.10, §6.10b; COMPONENTS.md `ParticipantRow`, `MixSlider`, `StatusPill`, `LyricView`, `SegmentedControl`.
- Banner degradado de UI_GUIDELINES §"Degradado (rede)": "Pedro está com conexão fraca. O áudio dele já carregou e continua tocando. Peça para chegar perto do roteador."
- PRD §6.5 (mensagens `estado_sala`, `escolher_naipe`, `preparar_reproducao`, `pronto_para_tocar`, `tocar_agora`, `encerrar_sessao`) e §7.1–7.2 (preparação + disparo com margem ≥ 2 s).

---

## Deferred Ideas

- Loop, metrônomo da sala, Passar mestre, aviso de 30 min → feature 2 (`rehearsal-room-controls`).
- Visitante (§6.11) → feature própria.
