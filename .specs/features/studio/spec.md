# Studio — corte de áudio — Specification

## Problem Statement

Muitos regentes recebem o arranjo num único áudio, com os naipes um depois do outro (Soprano de 0:00 a 5:00, Contralto de 5:00 a 10:00…). Hoje o Cantaê só aceita uma faixa pronta por naipe, e o item "Cortar áudio no Studio" do Detalhe e do Alinhamento abre uma tela "em breve". O adendo `docs/prd-cantae-studio-corte-audio.md` (RF63–RF75) pede um Studio local e offline que transforma esse áudio único em faixas independentes da mesma música.

## Goals

- [ ] Um áudio-fonte de 20 minutos com 4 naipes em sequência vira 4 faixas da música, cada uma com o trecho escolhido, prontas para o Alinhamento.
- [ ] Nenhuma faixa parcial, inválida ou sem hash entra na música, mesmo com erro, cancelamento ou app fechado no meio.
- [ ] Uma faixa existente nunca é trocada sem confirmação explícita.
- [ ] O trabalho de corte sobrevive a fechar o app até o regente extrair ou descartar.

## Out of Scope

| Feature | Reason |
| --- | --- |
| "Manter como alternativa" (faixas variantes do mesmo naipe) | Decisão do usuário (escopo Núcleo). Cria um conceito novo que afeta player, sala e exportação; fica para uma feature própria. |
| "Sugerir silêncios" (RF73, Could) | Decisão do usuário (escopo Núcleo). |
| Fade, normalização, equalização, efeitos | PRD: editor avançado fora do MVP. |
| Corte por stream copy | PRD: só se não comprometer a precisão; o MVP reencoda sempre (ver suposições). |
| Abrir o Studio para criar uma música nova | A música é criada no editor; o Studio trabalha sobre uma música que já existe. |
| Studio numa música recebida (somente leitura) | O Detalhe de uma música recebida não mostra "Preparar". |
| Mais de um arquivo-fonte por rascunho | O PRD descreve um áudio-fonte por vez; trocar a fonte descarta os trechos. |
| Teste em aparelho iOS físico | Não há aparelho disponível; fica no roteiro de dispositivo. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Escopo desta entrega | Núcleo: importar fonte, forma de onda, trechos com alças e campos `mm:ss.s`, prévia, extração com progresso e cancelamento, Substituir/Cancelar quando o naipe já tem faixa, Playback e naipes próprios como destino, rascunho persistente. | Decisão do usuário. | y |
| Onde o Studio abre | Rota `studio` com o id da música (`/studio/:id`), a partir de "Cortar áudio no Studio" do Detalhe e do estado vazio do Alinhamento. | A rota já existe sem id; a música sempre existe antes. | y |
| Formatos de fonte aceitos | MP3, AAC, M4A e WAV, conferidos pelo conteúdo (mesma checagem do envio de faixa), e que o aparelho consiga decodificar. | PRD RF63, RNF-STUDIO-04; reaproveita `AudioFormat`. | y |
| Tamanho máximo da fonte | 400 MB. | 30 min de WAV estéreo 44,1 kHz ≈ 320 MB. O PRD manda definir após benchmark; o spike no emulador confirma ou ajusta. | n |
| Duração máxima da fonte | 60 minutos. | Cobre um arranjo com vários naipes em sequência e limita a forma de onda e o tempo de extração. | n |
| Formato das faixas geradas | M4A (AAC-LC), 44,1 kHz, 192 kbps, canais da fonte. | PRD "Formato interno": preferencialmente AAC/M4A; WAV não é saída. Confirmado no spike. | n |
| Precisão do corte | A duração da faixa gerada fica a até 50 ms da duração do trecho; o MVP sempre reencoda. | PRD: a prioridade é a precisão musical; stream copy pode cair no keyframe. | n |
| Tamanho máximo de faixa gerada | 100 MB (mesmo limite do envio de faixa e da sala). | Uma faixa gerada precisa caber numa sala e num pacote. | y |
| Duração mínima de trecho | 500 ms. | PRD. | y |
| Máximo de trechos | 16 por rascunho. | Quatro naipes padrão, Playback e naipes próprios cabem com folga; limita o tempo de extração. | n |
| Dois trechos para o mesmo destino | Bloqueia a extração com a mensagem do STU-15 até o regente mudar um deles. | Sem variantes no Núcleo, não há como guardar os dois. | y |
| Trechos sobrepostos de destinos diferentes | Permitidos; ficam marcados na forma de onda e pedem confirmação antes de extrair. | PRD: sobreposição visual + confirmação. | y |
| Naipe que já tem faixa | Antes de extrair, um ConfirmSheet lista os naipes que serão substituídos: "Substituir faixas" ou "Cancelar" (não extrai nada). | PRD: nunca sobrescrever em silêncio. Sem variantes, só sobram substituir ou cancelar. | y |
| Faixa substituída | A faixa nova ocupa o lugar da antiga com atraso de entrada 0; o arquivo antigo é liberado depois que a troca é salva (se nenhuma outra música o usa). | O atraso foi ajustado para o áudio antigo e não vale para o novo; o Alinhamento vem logo em seguida. | y |
| Extração em lote | Todos os trechos são extraídos para a pasta temporária; os que passam na validação entram na música numa única transação no fim. Cancelar antes do fim não publica nenhum. | PRD RNF-STUDIO-03 e TS17. Uma transação deixa o cancelamento sem estado misto. | y |
| Falha num trecho | Os outros trechos válidos entram na música; o resultado lista o que falhou, e esses trechos ficam no rascunho para tentar de novo. | TS17: uma falha não corrompe as faixas concluídas. | y |
| Depois de extrair | Tela de resultado com as faixas criadas e as falhas, ação primária "Alinhar entradas" (abre o Alinhamento), e a escolha sobre a fonte. | Decisão do usuário. | y |
| Arquivo-fonte depois de extrair | O resultado pergunta: "Apagar arquivo-fonte" (apaga fonte e rascunho) ou "Guardar para recortar depois" (mantém e o Detalhe mostra "Retomar corte"). | Decisão do usuário; RF72. | y |
| Rascunho | Um por música: a fonte numa pasta privada do Studio e os trechos no banco, salvos a cada mudança. Reabrir o Studio da música retoma o rascunho. | TS4; o trabalho sobrevive a fechar o app. | y |
| Sair do Studio com rascunho | Ao tocar "Voltar" com fonte importada, um sheet pergunta "Guardar rascunho" ou "Descartar rascunho" (destrutivo, confirma). | PRD Fluxo: perguntar se descarta ou guarda. | y |
| Banner no Detalhe | Com rascunho guardado, o Detalhe mostra o banner "Você tem um corte em andamento." com "Retomar corte" e "Descartar" (este pede confirmação). | `UI_SPEC.md` §6.3 já prevê o banner. | y |
| Rascunho fora de sala, pacote, backup | Fonte e rascunho nunca são enviados numa sala, nunca entram no `.cantae` e nunca entram no backup. | PRD, Segurança e privacidade. | y |
| Apagar todos os dados | Também apaga a pasta do Studio e os rascunhos. | RF de exclusão local completa. | y |
| Studio durante uma sala | Não bloqueado; uma faixa nova só chega aos cantores quando a música for enviada de novo, como já acontece com o envio de faixa. | Mesmo comportamento do editor de faixas hoje. | y |
| Motor de corte | Definido no Design, com spike no emulador Android (decisão de arquitetura nova). | Nenhuma dependência atual corta ou reencoda áudio. | n |

**Open questions:** none - all resolved or logged above. As linhas `n` são limites técnicos que o spike do Design confirma ou ajusta antes das tarefas.

---

## User Stories

### P1: Importar o áudio-fonte ⭐ MVP

**User Story**: Como regente, quero abrir o Studio de uma música e importar o áudio com todos os naipes, para ver a duração e a forma de onda antes de cortar.

**Why P1**: RF63, RF64; sem fonte não há corte.

**Acceptance Criteria**:

1. WHEN o regente toca "Cortar áudio no Studio" no Detalhe de uma música criada por ele THEN o sistema SHALL abrir o Studio dessa música. (STU-01)
2. WHILE a música não tiver rascunho, o Studio SHALL mostrar o estado vazio "Importe o áudio com os naipes em sequência." com a ação primária "Importar áudio". (STU-02)
3. WHEN o regente escolhe um arquivo válido no seletor do sistema THEN o sistema SHALL copiá-lo para a pasta privada do Studio, validar formato pelo conteúdo, tamanho, duração e decodificação, e mostrar o nome do arquivo e a duração em `mm:ss.s`. (STU-03)
4. WHILE a fonte estiver sendo copiada e validada, o Studio SHALL mostrar "Lendo o áudio…" como região viva e nenhuma outra ação. (STU-04)
5. IF o arquivo não for MP3, AAC, M4A ou WAV pelo conteúdo, ou não puder ser decodificado THEN o sistema SHALL mostrar "Não deu para ler este áudio. Use MP3, M4A ou WAV." e não guardar nada. (STU-05)
6. IF o arquivo passar de 400 MB ou de 60 minutos THEN o sistema SHALL mostrar "Este áudio é grande demais para o Studio." e não guardar nada. (STU-06)
7. WHEN a fonte é aceita THEN o sistema SHALL calcular a forma de onda fora da thread de interface e mostrá-la com régua de tempo e playhead. (STU-07)
8. The forma de onda SHALL ficar guardada junto da fonte, e reabrir o rascunho SHALL mostrá-la sem calcular de novo. (STU-08)
9. WHEN o regente cancela o seletor do sistema THEN o Studio SHALL voltar ao estado anterior sem toast. (STU-09)

**Independent Test**: Importar um MP3 de 20 min; ver "20:00.0" e a forma de onda; importar um `.mp3` que é um PNG renomeado e ver o erro sem nada guardado.

---

### P1: Criar e ajustar trechos ⭐ MVP

**User Story**: Como regente, quero marcar o início e o fim de cada naipe no áudio e escolher o destino de cada trecho.

**Why P1**: RF65, RF66, RF69, RF70.

**Acceptance Criteria**:

1. WHEN o regente toca "Adicionar trecho" THEN o sistema SHALL criar um trecho sem destino que começa no playhead e termina 10 s depois (ou no fim da fonte, se vier antes). (STU-10)
2. WHEN o regente arrasta a alça de início ou de fim de um trecho THEN o sistema SHALL atualizar o limite em milissegundos, e o campo `mm:ss.s` correspondente SHALL mostrar o novo valor. (STU-11)
3. WHEN o regente digita um tempo `mm:ss.s` válido no campo de início ou de fim THEN o sistema SHALL mover a alça correspondente para esse tempo. (STU-12)
4. The trecho SHALL guardar início e fim em milissegundos inteiros, com início incluso e fim excluso. (STU-13)
5. WHEN o regente toca o destino de um trecho THEN o sistema SHALL oferecer os naipes padrão, os naipes próprios da música e "Playback", como opções de rádio. (STU-14)
6. IF dois trechos tiverem o mesmo destino THEN o sistema SHALL marcar os dois com "Dois trechos para <destino>. Mude o destino de um deles." e desabilitar "Extrair faixas". (STU-15)
7. IF um trecho não tiver destino THEN o sistema SHALL marcá-lo com "Escolha o naipe deste trecho." e desabilitar "Extrair faixas". (STU-16)
8. IF um campo receber um tempo fora de `mm:ss.s`, um início negativo, um fim depois da duração da fonte, ou um fim que não seja maior que o início THEN o sistema SHALL manter o valor anterior e mostrar "Tempo inválido." abaixo do campo. (STU-17)
9. IF um trecho tiver menos de 500 ms THEN o sistema SHALL marcá-lo com "Trecho curto demais (mínimo 0,5 s)." e desabilitar "Extrair faixas". (STU-18)
10. WHEN dois trechos de destinos diferentes se sobrepõem THEN o sistema SHALL marcar a área sobreposta na forma de onda e mostrar "Trechos sobrepostos" nos dois. (STU-19)
11. WHEN o regente remove um trecho THEN o sistema SHALL tirá-lo da lista e da forma de onda. (STU-20)
12. The lista SHALL mostrar, para cada trecho, destino (cor + nome), início, fim e duração em `mm:ss.s`. (STU-21)
13. IF já houver 16 trechos THEN o sistema SHALL desabilitar "Adicionar trecho" e mostrar "Máximo de 16 trechos.". (STU-22)

**Independent Test**: Criar 4 trechos, ajustar um por arrasto e outro por digitação, colocar dois no mesmo naipe e ver "Extrair faixas" desabilitado com a mensagem.

---

### P1: Ouvir a prévia de um trecho ⭐ MVP

**User Story**: Como regente, quero ouvir só o trecho selecionado, para conferir se o corte está no lugar certo.

**Why P1**: RF67.

**Acceptance Criteria**:

1. WHEN o regente toca "Ouvir" num trecho THEN o sistema SHALL tocar a fonte a partir do início do trecho, com o playhead dentro do trecho. (STU-23)
2. WHEN a prévia chega ao fim do trecho THEN o sistema SHALL parar e voltar o playhead ao início do trecho. (STU-24)
3. WHEN o regente muda um limite do trecho durante a prévia THEN a prévia SHALL respeitar o novo limite. (STU-25)
4. WHEN o regente toca "Parar" ou "Ouvir" em outro trecho THEN o sistema SHALL parar a prévia atual. (STU-26)
5. WHEN o regente sai do Studio THEN o sistema SHALL parar a prévia. (STU-27)

**Independent Test**: Tocar a prévia de um trecho de 5,0 s e ver o playhead parar em 5,0 s e voltar ao início.

---

### P1: Extrair as faixas ⭐ MVP

**User Story**: Como regente, quero transformar os trechos em faixas da música, com progresso e opção de cancelar, sem correr o risco de estragar a música.

**Why P1**: RF68, RF71, RF74, RF75.

**Acceptance Criteria**:

1. WHEN o regente toca "Extrair faixas" e há trechos sobrepostos THEN o sistema SHALL pedir confirmação num ConfirmSheet "Há trechos sobrepostos" com "Extrair assim mesmo" e "Voltar". (STU-28)
2. WHEN um ou mais destinos já têm faixa na música THEN o sistema SHALL abrir um ConfirmSheet "Substituir faixas?" listando os naipes, com "Substituir faixas" e "Cancelar". (STU-29)
3. WHEN o regente toca "Cancelar" no sheet de substituição THEN o sistema SHALL não extrair nada e voltar ao Studio. (STU-30)
4. WHILE a extração estiver em andamento, o sistema SHALL mostrar o progresso por trecho ("Soprano: 40 %") como região viva e a ação "Cancelar extração". (STU-31)
5. The sistema SHALL extrair cada trecho para a pasta temporária privada, reencodando em M4A (AAC) fora da thread de interface. (STU-32)
6. The sistema SHALL, antes de publicar uma faixa gerada, calcular o SHA-256, conferir que ela decodifica e que a duração fica a até 50 ms da duração do trecho. (STU-33)
7. The sistema SHALL dar a cada arquivo gerado um nome criado pelo app (hash do conteúdo), nunca o nome do arquivo-fonte. (STU-34)
8. WHEN todos os trechos foram processados THEN o sistema SHALL, numa única transação, adicionar à música as faixas válidas (substituindo as dos destinos confirmados, com atraso 0) e marcar esses trechos como extraídos. (STU-35)
9. WHEN o regente toca "Cancelar extração" antes da transação final THEN o sistema SHALL parar, apagar os arquivos temporários, não mudar a música e voltar ao Studio com os trechos intactos. (STU-36)
10. IF um trecho falhar na extração ou na validação THEN o sistema SHALL publicar os outros trechos válidos e manter o que falhou no rascunho. (STU-37)
11. IF não houver espaço livre para a extração THEN o sistema SHALL não começar e mostrar "Falta espaço no celular para extrair as faixas.". (STU-38)
12. The sistema SHALL nunca deixar na pasta de faixas um arquivo parcial ou um arquivo que não entrou na música. (STU-39)
13. WHEN uma faixa substituída foi trocada com sucesso THEN o sistema SHALL liberar o arquivo antigo se nenhuma outra música o usar. (STU-40)

**Independent Test**: Extrair 4 trechos de uma fonte de 20 min numa música com Soprano já cadastrado, confirmar a substituição, e conferir 4 faixas M4A com hash e duração certos; repetir cancelando no meio e conferir a música e a pasta de faixas intactas.

---

### P1: Resultado e o que fazer com a fonte ⭐ MVP

**User Story**: Como regente, quero ver o que foi criado, ir direto alinhar as entradas e decidir se guardo o áudio original.

**Why P1**: TS18, RF72; decisão do usuário.

**Acceptance Criteria**:

1. WHEN a extração termina THEN o sistema SHALL mostrar o resultado com a lista de faixas criadas (destino e duração) e a lista de trechos que falharam. (STU-41)
2. The resultado SHALL ter "Alinhar entradas" como única ação primária, que abre o Alinhamento da música. (STU-42)
3. WHEN pelo menos uma faixa foi criada THEN o resultado SHALL perguntar o que fazer com o arquivo-fonte, com "Apagar arquivo-fonte" e "Guardar para recortar depois". (STU-43)
4. WHEN o regente toca "Apagar arquivo-fonte" THEN o sistema SHALL apagar a fonte, a forma de onda e o rascunho, sem tocar nas faixas publicadas. (STU-44)
5. WHEN o regente toca "Guardar para recortar depois" THEN o sistema SHALL manter a fonte e os trechos como rascunho da música. (STU-45)
6. IF nenhum trecho foi extraído com sucesso THEN o resultado SHALL mostrar "Nenhuma faixa foi criada." com a ação "Tentar de novo", que volta ao Studio com os trechos. (STU-46)

**Independent Test**: Extrair com um trecho que falha; ver 3 faixas criadas e 1 falha; tocar "Guardar para recortar depois" e reabrir o Studio com o trecho que falhou.

---

### P1: Rascunho que sobrevive ⭐ MVP

**User Story**: Como regente, quero sair do Studio ou fechar o app e voltar depois sem perder os cortes.

**Why P1**: TS4, RNF-STUDIO-06.

**Acceptance Criteria**:

1. The sistema SHALL salvar a fonte e os trechos do rascunho a cada mudança, sem ação de salvar. (STU-47)
2. WHEN o regente reabre o Studio de uma música com rascunho THEN o sistema SHALL mostrar a fonte, a forma de onda e os trechos como estavam. (STU-48)
3. WHEN o regente toca "Voltar" no Studio (botão da tela ou voltar do sistema) com fonte importada THEN o sistema SHALL perguntar com "Guardar rascunho" e "Descartar rascunho". (STU-49)
4. WHEN o regente confirma "Descartar rascunho" THEN o sistema SHALL apagar a fonte, a forma de onda e os trechos, sem mudar a música. (STU-50)
5. WHILE a música tiver rascunho guardado, o Detalhe SHALL mostrar o banner "Você tem um corte em andamento." com "Retomar corte" e "Descartar". (STU-51)
6. WHEN o regente toca "Descartar" no banner THEN o sistema SHALL pedir confirmação num ConfirmSheet antes de apagar o rascunho. (STU-52)
7. IF a fonte do rascunho sumiu ou não abre mais THEN o Studio SHALL mostrar "O áudio deste corte não está mais disponível." com "Descartar rascunho" e "Importar outro áudio". (STU-53)
8. WHEN a música é apagada THEN o sistema SHALL apagar também o rascunho do Studio dela. (STU-54)

**Independent Test**: Criar 3 trechos, fechar o app (descartar o container), reabrir e ver o banner no Detalhe; retomar e ver os 3 trechos.

---

### P1: Privacidade da fonte e do rascunho ⭐ MVP

**User Story**: Como regente, quero que o áudio original e os cortes em andamento fiquem só no meu celular.

**Why P1**: RNF-STUDIO-05; PRD Segurança e privacidade.

**Acceptance Criteria**:

1. The sistema SHALL guardar fonte, forma de onda, temporários e faixas geradas só no armazenamento privado do app. (STU-55)
2. The sistema SHALL nunca incluir fonte, forma de onda ou rascunho numa sala, num pacote `.cantae` ou num backup. (STU-56)
3. WHEN o regente apaga todos os dados do app THEN o sistema SHALL apagar também a pasta do Studio e todos os rascunhos. (STU-57)
4. The sistema SHALL passar caminhos e tempos ao motor de corte como parâmetros separados e validados, nunca montando um comando por concatenação de texto. (STU-58)
5. The registros técnicos do Studio SHALL conter no máximo código de erro, tamanho e formato, nunca caminho absoluto nem nome do arquivo. (STU-59)

**Independent Test**: Com um rascunho guardado, exportar a música como `.cantae` e conferir que só as faixas publicadas estão no pacote; apagar todos os dados e conferir a pasta do Studio vazia.

---

## Edge Cases

- IF o app for fechado durante a extração THEN na próxima abertura o sistema SHALL apagar os temporários do Studio e manter a música e o rascunho como estavam antes de extrair. (STU-60)
- IF a música receber uma faixa nova pelo envio de faixa enquanto há um rascunho THEN o sheet de substituição do STU-29 SHALL considerar as faixas atuais da música no momento de extrair. (STU-61)
- WHEN o trecho termina exatamente no fim da fonte THEN o sistema SHALL aceitá-lo e gerar a faixa até o último milissegundo. (STU-62)
- IF a forma de onda não puder ser calculada mas a fonte decodifica THEN o Studio SHALL mostrar a régua de tempo sem a forma de onda e o aviso "Não deu para desenhar a forma de onda.", e o corte SHALL continuar possível. (STU-63)
- The Studio SHALL funcionar nos temas claro e escuro, com fonte a 130 % em 360 dp, alvos ≥ 44 dp (as alças incluídas), alças ajustáveis pelo leitor de tela (incremento de 0,1 s) e progresso anunciado como região viva. (STU-64)
- WHEN o regente sai do Studio durante a extração THEN o sistema SHALL cancelar a extração, apagar os temporários e não mudar a música. (STU-65)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| STU-01 | P1: Importar o áudio-fonte | Tasks (T22, T25) | Implementing |
| STU-02 | P1: Importar o áudio-fonte | Tasks (T16, T21) | Implementing |
| STU-03 | P1: Importar o áudio-fonte | Tasks (T3, T12, T14) | Implementing |
| STU-04 | P1: Importar o áudio-fonte | Tasks (T16, T21) | Implementing |
| STU-05 | P1: Importar o áudio-fonte | Tasks (T10, T12, T21) | Implementing |
| STU-06 | P1: Importar o áudio-fonte | Tasks (T12, T21, T28) | Implementing |
| STU-07 | P1: Importar o áudio-fonte | Tasks (T10, T12, T17) | Implementing |
| STU-08 | P1: Importar o áudio-fonte | Tasks (T12, T26) | Implementing |
| STU-09 | P1: Importar o áudio-fonte | Tasks (T16) | Implementing |
| STU-10 | P1: Criar e ajustar trechos | Tasks (T4, T16, T25) | Implementing |
| STU-11 | P1: Criar e ajustar trechos | Tasks (T16, T17) | Implementing |
| STU-12 | P1: Criar e ajustar trechos | Tasks (T3, T16) | Implementing |
| STU-13 | P1: Criar e ajustar trechos | Tasks (T1, T4) | Implementing |
| STU-14 | P1: Criar e ajustar trechos | Tasks (T1, T19) | Implementing |
| STU-15 | P1: Criar e ajustar trechos | Tasks (T4, T18, T21, T25) | Implementing |
| STU-16 | P1: Criar e ajustar trechos | Tasks (T4, T18, T21) | Implementing |
| STU-17 | P1: Criar e ajustar trechos | Tasks (T3, T4, T16, T18) | Implementing |
| STU-18 | P1: Criar e ajustar trechos | Tasks (T4, T18, T21) | Implementing |
| STU-19 | P1: Criar e ajustar trechos | Tasks (T4, T17, T18) | Implementing |
| STU-20 | P1: Criar e ajustar trechos | Tasks (T16) | Implementing |
| STU-21 | P1: Criar e ajustar trechos | Tasks (T3, T18) | Implementing |
| STU-22 | P1: Criar e ajustar trechos | Tasks (T4, T16, T21) | Implementing |
| STU-23 | P1: Ouvir a prévia | Tasks (T15) | Implementing |
| STU-24 | P1: Ouvir a prévia | Tasks (T15) | Implementing |
| STU-25 | P1: Ouvir a prévia | Tasks (T15) | Implementing |
| STU-26 | P1: Ouvir a prévia | Tasks (T15, T18) | Implementing |
| STU-27 | P1: Ouvir a prévia | Tasks (T15) | Implementing |
| STU-28 | P1: Extrair as faixas | Tasks (T21) | Implementing |
| STU-29 | P1: Extrair as faixas | Tasks (T5, T21, T25) | Implementing |
| STU-30 | P1: Extrair as faixas | Tasks (T16, T21) | Implementing |
| STU-31 | P1: Extrair as faixas | Tasks (T13, T21, T25) | Implementing |
| STU-32 | P1: Extrair as faixas | Tasks (T2, T6, T10, T13) | Implementing |
| STU-33 | P1: Extrair as faixas | Tasks (T10, T13) | Implementing |
| STU-34 | P1: Extrair as faixas | Tasks (T13) | Implementing |
| STU-35 | P1: Extrair as faixas | Tasks (T13, T14, T25) | Implementing |
| STU-36 | P1: Extrair as faixas | Tasks (T13, T16, T21, T25) | Implementing |
| STU-37 | P1: Extrair as faixas | Tasks (T13, T25) | Implementing |
| STU-38 | P1: Extrair as faixas | Tasks (T2, T9, T13, T21) | Implementing |
| STU-39 | P1: Extrair as faixas | Tasks (T13, T25) | Implementing |
| STU-40 | P1: Extrair as faixas | Tasks (T13) | Implementing |
| STU-41 | P1: Resultado e fonte | Tasks (T20, T25) | Implementing |
| STU-42 | P1: Resultado e fonte | Tasks (T20, T22, T25) | Implementing |
| STU-43 | P1: Resultado e fonte | Tasks (T16, T20) | Implementing |
| STU-44 | P1: Resultado e fonte | Tasks (T16) | Implementing |
| STU-45 | P1: Resultado e fonte | Tasks (T16, T25) | Implementing |
| STU-46 | P1: Resultado e fonte | Tasks (T16, T20) | Implementing |
| STU-47 | P1: Rascunho que sobrevive | Tasks (T2, T7, T8, T16) | Implementing |
| STU-48 | P1: Rascunho que sobrevive | Tasks (T8, T16, T26) | Implementing |
| STU-49 | P1: Rascunho que sobrevive | Tasks (T21, T30) | Implementing |
| STU-50 | P1: Rascunho que sobrevive | Tasks (T8, T16, T21) | Implementing |
| STU-51 | P1: Rascunho que sobrevive | Tasks (T23, T26) | Implementing |
| STU-52 | P1: Rascunho que sobrevive | Tasks (T23) | Implementing |
| STU-53 | P1: Rascunho que sobrevive | Tasks (T16, T21, T26) | Implementing |
| STU-54 | P1: Rascunho que sobrevive | Tasks (T7, T8, T24) | Implementing |
| STU-55 | P1: Privacidade | Tasks (T12) | Implementing |
| STU-56 | P1: Privacidade | Tasks (T26) | Implementing |
| STU-57 | P1: Privacidade | Tasks (T26) | Implementing |
| STU-58 | P1: Privacidade | Tasks (T10) | Implementing |
| STU-59 | P1: Privacidade | Tasks (T10) | Implementing |
| STU-60 | Edge cases | Tasks (T11, T26) | Implementing |
| STU-61 | Edge cases | Tasks (T5, T13) | Implementing |
| STU-62 | Edge cases | Tasks (T4, T10, T13) | Implementing |
| STU-63 | Edge cases | Tasks (T12, T17, T21) | Implementing |
| STU-64 | Edge cases | Tasks (T17, T21, T27) | Implementing |
| STU-65 | Edge cases | Tasks (T29) | Implementing |

**Coverage:** 65 total, 65 mapped to tasks, 0 unmapped.

---

## Implicit-requirement sweep

| Dimension | Resolution |
| --- | --- |
| Input validation & bounds | STU-03, 05, 06, 17, 18, 22; caminhos e tempos validados no STU-58. |
| Failure / partial-failure states | STU-36, 37, 38, 46, 53, 60, 63. |
| Idempotency / retry / duplicate handling | Nome pelo hash (STU-34) reaproveita arquivo idêntico; "Tentar de novo" (STU-46) reextrai só o que falhou (STU-37). |
| Auth boundaries & rate limits | N/A because é tudo local; só o autor de uma música criada vê "Preparar" (STU-01). |
| Concurrency / ordering | Uma extração por vez, com o toque duplo ignorado durante o progresso (STU-31); faixas atuais lidas no momento de extrair (STU-61). |
| Data lifecycle / expiry | STU-44, 45, 50, 54, 57, 60. |
| Observability | STU-59. |
| External-dependency failure | O motor de corte falhar num trecho = STU-37; não decodificar a fonte = STU-05. |
| State-transition integrity | Estados do Studio: vazio → lendo → editando → extraindo → resultado; publicação numa única transação (STU-35). |

---

## Success Criteria

- [ ] No emulador Android, um áudio de 20 min com 4 naipes vira 4 faixas M4A em menos de 2 minutos, cada uma a até 50 ms da duração do trecho.
- [ ] Nenhum teste de cancelamento, falha ou fechamento no meio deixa arquivo na pasta de faixas que não esteja numa música.
- [ ] O fluxo importar → cortar → extrair → alinhar → tocar no modo solo passa ponta a ponta com 4 naipes e Playback.
