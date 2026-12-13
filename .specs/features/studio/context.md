# Studio Context

**Gathered:** 2026-12-13
**Spec:** `.specs/features/studio/spec.md`
**Status:** Ready for design

---

## Feature Boundary

O Studio abre sobre uma música criada pelo regente, importa um áudio-fonte com os naipes em sequência, deixa marcar trechos (alças e `mm:ss.s`), ouvir a prévia e extrair cada trecho como uma faixa M4A da música, com rascunho persistente. Sem faixas alternativas e sem sugestão de silêncios.

---

## Implementation Decisions

### Escopo desta entrega

- Escopo "Núcleo": importar, forma de onda, trechos, prévia, extração com progresso e cancelamento, Substituir/Cancelar quando o naipe já tem faixa, Playback e naipes próprios como destino, rascunho que sobrevive a fechar o app.
- Fora: "Manter como alternativa" (variantes) e "Sugerir silêncios".

### Depois de extrair

- Tela de resultado com as faixas criadas e as falhas; ação primária "Alinhar entradas", que abre o Alinhamento existente.
- O resultado pergunta o que fazer com a fonte: "Apagar arquivo-fonte" ou "Guardar para recortar depois". Guardar mantém o rascunho e o Detalhe mostra "Retomar corte".

### Ambiente de verificação

- Há um emulador Android (`Medium_Phone_API_37`) para o spike do motor de corte e o teste de integração. Aparelho físico Android e iOS ficam no roteiro de dispositivo, não executado.

### Agent's Discretion

- Limites técnicos marcados `n` na spec (400 MB, 60 min, 16 trechos, M4A 192 kbps, tolerância de 50 ms): o spike do Design confirma ou ajusta e registra no STATE.md.
- Escolha do motor de corte (dependência nativa nova), com decisão de arquitetura registrada.

### Declined / Undiscussed Gray Areas → Assumptions

- Comportamento ao substituir faixa (atraso volta a 0, arquivo antigo liberado), extração numa única transação, falha parcial, sair do Studio pedindo guardar/descartar, Studio liberado durante uma sala: registrados na tabela de suposições da spec.

---

## Specific References

- `docs/prd-cantae-studio-corte-audio.md` (Interface proposta, Pipeline seguro).
- `docs/design/UI_SPEC.md` §6.3: banner "rascunho do Studio pendente" com "Retomar corte" / "Descartar".

---

## Deferred Ideas

- Faixas alternativas do mesmo naipe ("Manter como alternativa").
- Sugestão de cortes por silêncio.
- Stream copy quando o codec permitir.
