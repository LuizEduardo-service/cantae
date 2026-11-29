# Sala de ensaio (núcleo) Specification

## Problem Statement

A room-entry deixou Mestre e Cantor numa sala provisória: as pessoas entram, mas ninguém ouve nada. A Fase 4 já tem transferência em blocos, comando de reprodução agendado com sondagem de latência e o motor multi-faixa, mas nada disso está ligado às telas, e faltam no protocolo os dados da música, o "pronto para tocar", a escolha de naipe e a posição para continuar depois de pausar. Sem isso o ensaio coletivo (RF03–RF07, RF22) não acontece.

## Goals

- [ ] O Mestre escolhe a música, vê quem está pronto e inicia ou pausa a reprodução para todos com um toque; cada aparelho começa no instante agendado (margem ≥ 2 s, PRD §7.2).
- [ ] O Cantor recebe a música sem fazer nada, escolhe o naipe, ajusta "minha voz × coro" e acompanha a letra com "Próxima é sua".
- [ ] Uma queda de rede não para o áudio do Cantor; ele volta sozinho em até 2 min sem nova aprovação e se alinha ao estado da sala.
- [ ] Mensagem forjada, repetida ou vinda de quem não é Mestre não muda a reprodução de ninguém.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Loop: marcar, repetir localmente, encerrar (RF08–RF10) | Feature 2 `rehearsal-room-controls` (context.md) |
| Metrônomo da sala e seu volume local | Feature 2 |
| Passar mestre (RF28) | Feature 2 |
| Aviso "A sala fecha em 5 min sem atividade" + "Manter aberta" | Feature 2 (a regra de 30 min já existe na sessão) |
| Tela do Visitante, pedir/liberar áudio (§6.11, RF33–RF36) | Feature própria do Visitante |
| Medição real da diferença de início entre aparelhos (≤ 100 ms) | Só em aparelho: entra no roteiro de teste em aparelho, não em teste automatizado |
| Lista de mestres conhecidos (RF21) | Should, fora do fluxo de ensaio |
| Buscar posição (seek) na sala | Não previsto na UI_SPEC da sala; só loop (feature 2) muda a posição |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| Início com parte da sala pronta | "Iniciar para todos" ativo quando o aparelho do Mestre está pronto | Um cantor lento não trava o ensaio | y (D1) |
| Quem fica pronto com a música tocando | Começa sincronizado no ponto atual | Cantor não fica parado | y (D2) |
| Volta depois de queda | Automática por até 2 min, sem nova aprovação, com prova da chave anterior e nova troca de chaves | "Reconectando… tentativa N" da UI_SPEC §6.10b | y (D3) |
| Mestre canta | Naipe e mix próprios na Sala do Mestre | RF03 "inclusive mestre"; PRD §7.1 | y (D4) |
| Trocar música | Só com a reprodução parada ou pausada; todos voltam a preparar | Evita troca no meio do canto | y (D5) |
| Música recebida | Fica na biblioteca como recebida (só leitura); arquivos iguais não baixam de novo | RF12 | y (D6) |
| Pausar e continuar | "Pausar para todos" para todos na mesma posição; o botão vira "Continuar para todos", que retoma da posição pausada do Mestre | Ensaio repete trechos; voltar ao início a cada pausa atrapalha | n |
| Fim da música | Ao chegar ao fim, todos param, a posição volta a 0:00 e o botão volta a "Iniciar para todos" | Mesmo comportamento do Modo solo | n |
| Conexão fraca (lado do Mestre) | O Mestre sonda cada pessoa a cada 2 s; "Conexão fraca" quando a latência estimada passa de 150 ms ou 3 sondagens seguidas ficam sem resposta; volta a normal após 3 respostas seguidas de até 150 ms | Nenhum limite definido no PRD; 150 ms fica acima da meta de 100 ms e abaixo do perceptível em canto coletivo | n |
| Conexão fraca (lado do Cantor) | "Conexão fraca" quando nada chega do Mestre por 5 s; "Sem rede" quando a conexão cai | O Cantor não mede latência; silêncio do Mestre é o sinal disponível | n |
| Latência mostrada | Em ms, Geist Mono, na `ParticipantRow` ("38 ms"); sem a palavra RTT | AGENTS.md: sem jargão; COMPONENTS.md `ParticipantRow` | n |
| Naipe inicial | Nenhum escolhido: toca o coro completo em volume igual e a tela pede "Escolha seu naipe" | RF04: escolha a cada música, sem persistir | n |
| Mix inicial | 0,5 ("meio a meio") a cada música; ganhos pelo `AudioMixCalculator` (minha voz = mix, coro = 1 − mix; o Playback conta como coro) | Calculadora da Fase 1 já define a regra | n |
| "Silenciar" | Zera o volume de todas as faixas só neste aparelho, sem sair da linha do tempo; toast "Áudio silenciado" / "Áudio de volta" | Desmutar cai no ponto certo, sem ressincronizar | n |
| Letra na Sala do Mestre | `SegmentedControl` "Pessoas" / "Letra" no corpo da Sala do Mestre | PRD §6.9 pede a letra; UI_SPEC não tem espaço fixo para ela (PRD > UI_SPEC) | n |
| Música de mesmo id já existente no Cantor | Se a cópia local é recebida, é atualizada pela do Mestre; se foi criada no aparelho, a sala toca a versão do Mestre e a cópia local não é alterada | Nunca sobrescrever o que a pessoa criou | n |
| Encerrar × queda | O Mestre avisa o encerramento antes de fechar; o Cantor vê "O Mestre encerrou a sala." e não tenta reconectar | Com reconexão, só a queda pode disparar novas tentativas | n |
| Tela bloqueada na sala (RF24) | Notificação com nome da música e "Sala de <Mestre>". No Mestre, Tocar/Pausar = para todos. No Cantor, Pausar/Tocar = Silenciar/voltar só no aparelho. Seek ignorado | Cantor não controla a sala; o handler antigo da Fase 4 é absorvido por `PlaybackRemote` (dívida do handoff) | n |
| Versão do protocolo | Mensagens novas sobem `roomProtocolVersion` para 2; aparelho com versão 1 recebe a recusa de protocolo existente | AD-015 | n |
| Fim das tentativas de volta | Depois de 2 min: "Não deu para voltar à sala." com "Sair" e "Pedir para entrar de novo" (entrada normal, com aprovação) | Mesmo prazo que o Mestre guarda o lugar | n |
| Queda sem aviso (lado do Cantor) | Nada do Mestre por 10 s (5 sondagens perdidas) com a conexão aberta: o Cantor fecha a conexão e entra em "Sem rede" com as tentativas de volta (REH-72) | Uma queda de Wi‑Fi muitas vezes não fecha o socket; sem isso o Cantor ficaria em "Conexão fraca" para sempre | y (2026-11-28) |
| Queda sem aviso (lado do Mestre) | Uma volta que prova a chave **atual** é aceita mesmo com o Mestre ainda vendo a pessoa conectada; o socket velho é descartado | Mesmo motivo; AD-017 emendada | y (2026-11-28) |
| Intervalo entre tentativas | Nova tentativa 3 s depois de cada falha; cada tentativa espera até 5 s | Cabe ~20 tentativas em 2 min sem inundar a rede | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Preparar a música na sala ⭐ MVP

**User Story**: Como Mestre, quero que a música escolhida chegue e carregue em todos os aparelhos e ver quem está pronto, para iniciar sabendo quem vai ouvir.

**Why P1**: Sem preparação não há reprodução coletiva (RF07, PRD §7.1).

**Acceptance Criteria**:

1. WHEN a sala tem música e uma pessoa fica conectada THEN o Mestre SHALL enviar a ela os dados da música (id, nome, autor, versão, faixas com naipe, nome do naipe próprio, atraso, hash e tamanho, letra). (REH-01)
2. WHEN o Cantor recebe os dados da música THEN o app SHALL pedir só as faixas cujo hash ainda não está no aparelho e reaproveitar as demais sem transferir. (REH-02)
3. WHEN todas as faixas do Cantor têm o hash conferido e estão carregadas no motor com o atraso de cada uma THEN o Cantor SHALL informar "pronto" ao Mestre para aquele id e versão de música. (REH-03)
4. WHEN o Cantor fica pronto e não existe música local com aquele id THEN o app SHALL salvar a música com origem recebida, com faixas e letra, e ela SHALL aparecer na Biblioteca. (REH-04)
5. IF já existe música local com aquele id e origem recebida THEN o app SHALL substituí-la pela versão do Mestre. (REH-05)
6. IF já existe música local com aquele id criada no aparelho THEN o app SHALL tocar a versão do Mestre na sala sem alterar a música local. (REH-06)
7. WHILE uma pessoa recebe faixas a Sala do Mestre SHALL mostrar na `ParticipantRow` dela "Cantor · carregando" e o cabeçalho SHALL mostrar "N de M prontos · <nome> ainda carregando" (M = pessoas conectadas + o Mestre). (REH-07)
8. WHEN uma pessoa informa "pronto" THEN a `ParticipantRow` dela SHALL mostrar "Cantor · pronto" em `accent`. (REH-08)
9. IF a recepção de uma faixa falha (hash errado depois das novas tentativas, falta de espaço ou conexão) THEN o Cantor SHALL ver "Não deu para carregar a música." com "Tentar de novo", e a `ParticipantRow` no Mestre SHALL mostrar "Cantor · falha ao carregar". (REH-09)
10. WHEN o Cantor toca "Tentar de novo" THEN o app SHALL pedir de novo ao Mestre só as faixas que faltam. (REH-10)
11. WHILE a sala não tem música a Sala do Mestre SHALL mostrar "Escolha a música do ensaio" com a ação "Escolher música" e o Cantor SHALL ver "Aguardando o Mestre escolher a música". (REH-11)
12. WHILE a reprodução está parada ou pausada a Sala do Mestre SHALL oferecer "Trocar música", que abre a `SongChoiceSheet`. (REH-12)
13. WHILE a reprodução está tocando a Sala do Mestre SHALL esconder "Trocar música". (REH-13)
14. WHEN o Mestre escolhe outra música THEN todos os aparelhos SHALL descarregar a anterior, voltar a "carregando" e preparar a nova, e o anúncio da sala SHALL passar a mostrar o nome da nova música. (REH-14)
15. The app SHALL não aceitar dados de música, faixas ou comandos de reprodução vindos de quem não é o Mestre da sala. (REH-15)

**Independent Test**: Dois aparelhos (ou duas instâncias em teste E2E com transporte local): o Mestre cria a sala com música, o Cantor entra, recebe, fica pronto; o Mestre vê "1 de 2 prontos" → "2 de 2 prontos"; a música aparece na Biblioteca do Cantor como recebida.

---

### P1: Iniciar e pausar para todos ⭐ MVP

**User Story**: Como Mestre, quero iniciar e pausar a música para todos com um toque, para que o coral cante junto.

**Why P1**: É o centro do ensaio coletivo (RF05, RF07).

**Acceptance Criteria**:

1. WHILE o aparelho do Mestre não está pronto a ação primária "Iniciar para todos" SHALL ficar desativada com a frase "Carregando a música neste aparelho". (REH-16)
2. WHILE o aparelho do Mestre está pronto e a reprodução está parada a ação "Iniciar para todos" SHALL ficar ativa, mesmo com pessoas ainda carregando. (REH-17)
3. WHEN o Mestre toca "Iniciar para todos" THEN o Mestre SHALL enviar a cada pessoa pronta o comando de tocar com id da música, posição inicial e instante de início pelo menos 2 s depois do envio, já convertido para o relógio daquela pessoa pelo offset medido nas sondagens (AD-016). (REH-18)
4. WHEN o Mestre toca "Iniciar para todos" THEN o aparelho do Mestre SHALL agendar o próprio início para o mesmo instante, sem esperar mensagem da rede. (REH-19)
5. WHEN chega o instante agendado THEN cada aparelho SHALL tocar todas as faixas carregadas a partir da posição indicada. (REH-20)
6. WHILE a reprodução está tocando a ação primária SHALL ser "Pausar para todos" e o cabeçalho SHALL mostrar "Tocando · m:ss de m:ss". (REH-21)
7. WHEN o Mestre toca "Pausar para todos" THEN todos os aparelhos SHALL pausar na posição do Mestre no momento do toque. (REH-22)
8. WHILE a reprodução está pausada a ação primária SHALL ser "Continuar para todos" e o cabeçalho SHALL mostrar "Pausado · m:ss de m:ss". (REH-23)
9. WHEN o Mestre toca "Continuar para todos" THEN a reprodução SHALL recomeçar em todos os aparelhos a partir da posição pausada, com o mesmo agendamento de REH-18. (REH-24)
10. WHEN a reprodução chega ao fim da música THEN todos os aparelhos SHALL parar, voltar a 0:00, e a ação primária SHALL voltar a "Iniciar para todos". (REH-25)
11. WHEN uma pessoa fica pronta com a música tocando THEN o aparelho dela SHALL começar a tocar no ponto atual da sala, agendado pelo mesmo mecanismo de REH-18. (REH-26)
12. WHILE a música toca o Cantor SHALL ver `PlaybackProgress` com a mesma posição da sala, sem controle de reprodução. (REH-27)
13. IF um comando de reprodução chega com instante já passado THEN o aparelho SHALL tocar na posição correspondente ao tempo decorrido, em vez de começar do ponto antigo. (REH-28)

**Independent Test**: Teste E2E com dois controladores e motores falsos com relógio controlado: "Iniciar" → os dois `playAt` recebem o mesmo instante (≥ 2 s); "Pausar" → os dois pausam na mesma posição; "Continuar" → recomeçam da posição pausada.

---

### P1: Naipe, mix e letra do Cantor ⭐ MVP

**User Story**: Como Cantor (e como Mestre que canta), quero escolher meu naipe e ajustar quanto ouço a minha voz e o coro, acompanhando a letra, para ensaiar a minha parte.

**Why P1**: RF03, RF04, RF05, RF06; é o que diferencia o Cantaê de tocar um áudio.

**Acceptance Criteria**:

1. The app SHALL mostrar no `SegmentedControl` de naipe só os naipes que têm faixa na música da sala, padrão na ordem Soprano, Contralto, Tenor, Baixo e depois os próprios, para Cantor e Mestre. (REH-29)
2. WHILE nenhum naipe foi escolhido para a música atual o app SHALL tocar todas as faixas no mesmo volume e mostrar "Escolha seu naipe". (REH-30)
3. WHEN a pessoa escolhe um naipe THEN o app SHALL aplicar os volumes do `AudioMixCalculator` (faixas do naipe = mix; demais e Playback = 1 − mix) sem parar a reprodução e mostrar o toast "Naipe: <nome>". (REH-31)
4. WHEN a pessoa move o `MixSlider` THEN o app SHALL aplicar os novos volumes sem parar a reprodução e mostrar o rótulo "mais você" (mix > 0,6), "meio a meio" (0,4–0,6) ou "mais coro" (< 0,4). (REH-32)
5. WHEN a música da sala muda THEN o app SHALL limpar o naipe escolhido e voltar o mix a 0,5. (REH-33)
6. WHEN o Cantor escolhe um naipe THEN o Mestre SHALL mostrar o selo desse naipe na `ParticipantRow` da pessoa. (REH-34)
7. IF o naipe informado por uma pessoa não existe na música da sala THEN o Mestre SHALL ignorar a informação. (REH-35)
8. WHEN a pessoa toca "Silenciar" THEN o app SHALL zerar o volume de todas as faixas só neste aparelho, manter a linha do tempo correndo e mostrar o toast "Áudio silenciado"; tocar de novo SHALL voltar os volumes e mostrar "Áudio de volta". (REH-36)
9. WHILE a música toca a tela do Cantor SHALL mostrar o `LyricView` no ponto da sala, com "Próxima é sua" quando a próxima linha é do naipe escolhido. (REH-37)
10. IF a música não tem letra com tempo THEN a área da letra SHALL mostrar "Esta música não tem letra sincronizada.". (REH-38)
11. WHEN o Mestre escolhe "Letra" no seletor "Pessoas / Letra" THEN a Sala do Mestre SHALL mostrar o `LyricView` com o naipe do Mestre; "Pessoas" SHALL mostrar as `ParticipantRow`. (REH-39)

**Independent Test**: Widget test da Tela do Cantor com um estado de sala falso: só os naipes da música aparecem; trocar o naipe chama o motor com os volumes do calculador e mostra o toast; o slider muda o rótulo.

---

### P1: Conexão fraca, sem rede e volta à sala ⭐ MVP

**User Story**: Como Cantor, quero que meu áudio continue se a rede cair e que eu volte sozinho, para não perder o ensaio; como Mestre, quero ver quem está com a conexão ruim.

**Why P1**: RF22, RNF-CONF-02, UI_SPEC §6.10b.

**Acceptance Criteria**:

1. WHILE a sala está sincronizada a Tela do Cantor SHALL mostrar `StatusPill.synced` "Sincronizado". (REH-40)
2. IF nada chega do Mestre por 5 s com a conexão aberta THEN a Tela do Cantor SHALL mostrar `StatusPill.weak` "Conexão fraca". (REH-41)
3. WHILE o Mestre está na sala o Mestre SHALL sondar cada pessoa conectada a cada 2 s e mostrar a latência estimada em ms na `ParticipantRow`. (REH-42)
4. IF a latência estimada de uma pessoa passa de 150 ms ou 3 sondagens seguidas ficam sem resposta THEN a `ParticipantRow` SHALL mostrar a latência em `warningInline` e a Sala do Mestre SHALL mostrar o `InlineBanner` warning "<nome> está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador.". (REH-43)
5. WHEN a pessoa responde 3 sondagens seguidas com latência de até 150 ms THEN o aviso de conexão fraca dela SHALL sumir. (REH-44)
6. IF a conexão do Cantor com o Mestre cai THEN o áudio já carregado SHALL continuar tocando no próprio relógio, e a tela SHALL mostrar `StatusPill.offline` "× Sem rede", o card "Seu áudio continua tocando" + "A faixa já está no aparelho. Pausas do Mestre chegam quando a rede voltar." e "Reconectando… tentativa N". (REH-45)
7. WHILE o Cantor está sem rede o app SHALL tentar voltar à sala a cada 3 s depois de cada falha, cada tentativa esperando até 5 s, e a ação primária SHALL ser "Reconectar agora", que inicia uma tentativa na hora. (REH-46)
8. WHEN um aparelho que caiu há menos de 2 min pede para voltar provando a chave da sessão anterior THEN o Mestre SHALL aceitá-lo sem pedido de aprovação, com uma nova troca de chaves. (REH-47)
9. IF o pedido de volta chega depois de 2 min da queda, de um aparelho que saiu por vontade própria, ou com prova inválida THEN o Mestre SHALL recusá-lo sem aceitar o aparelho de volta. (REH-48)
10. WHEN o Cantor volta à sala THEN o app SHALL aplicar o estado atual da sala (música, tocando/pausado/parado, posição): pausar ou parar se o Mestre pausou, ou realinhar a posição se a sala toca, e a tela SHALL voltar a "Sincronizado". (REH-49)
11. IF as tentativas de volta passam de 2 min sem sucesso, ou o Mestre recusa a volta THEN o Cantor SHALL ver "Não deu para voltar à sala." com "Sair" e "Pedir para entrar de novo". (REH-50)
12. WHILE uma pessoa está fora da sala dentro dos 2 min a `ParticipantRow` dela SHALL mostrar "Cantor · sem rede" e ela SHALL contar para o limite de 8 pessoas. (REH-51)
13. WHEN os 2 min de uma pessoa fora passam sem volta THEN o Mestre SHALL tirá-la da lista e liberar a vaga. (REH-52)

**Independent Test**: E2E com transporte TCP local: derrubar a conexão do Cantor durante a reprodução → o motor dele continua; reabrir → volta sem pedido no Mestre e o estado da sala é aplicado; repetir passados 2 min (relógio falso) → recusa.

---

### P1: Encerrar e sair ⭐ MVP

**User Story**: Como Mestre, quero encerrar a sala para todos; como Cantor, quero sair quando quiser, sabendo o que aconteceu.

**Why P1**: RF29; ação destrutiva com efeito fora da tela (AGENTS.md).

**Acceptance Criteria**:

1. WHEN o Mestre toca "Encerrar" THEN o app SHALL abrir o `ConfirmSheet` "Encerrar a sala? Todos saem e o áudio para.". (REH-53)
2. WHEN o Mestre confirma o encerramento THEN o Mestre SHALL avisar o encerramento a cada pessoa, parar o próprio áudio, fechar as conexões, invalidar as chaves e voltar à Biblioteca. (REH-54)
3. WHEN o Cantor recebe o aviso de encerramento THEN o app SHALL parar o áudio, não tentar reconectar, voltar à Biblioteca e mostrar o toast "O Mestre encerrou a sala.". (REH-55)
4. WHEN o Cantor toca "Sair" THEN o app SHALL abrir o `ConfirmSheet` "Sair da sala? Seu áudio para."; ao confirmar SHALL avisar o Mestre, parar o áudio e voltar à Biblioteca. (REH-56)
5. WHEN o Mestre recebe o aviso de saída de uma pessoa THEN o Mestre SHALL tirá-la da lista na hora, liberar a vaga e mostrar o toast "<nome> saiu da sala.". (REH-57)
6. The app SHALL substituir as salas provisórias da room-entry: as rotas da sala do Mestre e da sala do Cantor SHALL abrir a Sala do Mestre e a Tela do Cantor desta feature. (REH-58)

**Independent Test**: Widget/E2E: Encerrar → ConfirmSheet → confirmar → o Cantor recebe o aviso, para, não reconecta e volta à Biblioteca com o toast.

---

### P2: Sala com a tela bloqueada

**User Story**: Como pessoa na sala, quero continuar ouvindo com a tela bloqueada e ver o que toca na notificação.

**Why P2**: RF24 já vale no Modo solo; na sala, o áudio já continua com a mesma sessão de áudio, e a notificação completa a experiência.

**Acceptance Criteria**:

1. WHILE a pessoa está na sala com música carregada o app SHALL publicar na notificação o nome da música, "Sala de <Mestre>", a duração, a posição e se está tocando. (REH-59)
2. WHEN o Mestre toca Pausar ou Tocar na notificação THEN o app SHALL executar "Pausar para todos" ou "Continuar/Iniciar para todos". (REH-60)
3. WHEN o Cantor toca Pausar ou Tocar na notificação THEN o app SHALL silenciar ou voltar o áudio só no aparelho, como "Silenciar" (REH-36). (REH-61)
4. WHEN a notificação pede para buscar uma posição na sala THEN o app SHALL ignorar o pedido. (REH-62)
5. WHEN a pessoa sai ou a sala é encerrada THEN o app SHALL tirar a notificação. (REH-63)
6. The app SHALL ter um só `audio_service` handler registrado: o `BackgroundAudioHandler` da Fase 4 SHALL ser removido e seu uso passar por `PlaybackRemote`. (REH-64)

**Independent Test**: Teste com um `PlaybackRemote` falso: o Mestre recebe `RemotePause` → os Cantores recebem o comando de pausa; o Cantor recebe `RemotePause` → só o próprio motor fica com volume 0.

---

## Edge Cases

- IF a sala tem 8 pessoas e uma delas está nos 2 min fora THEN um novo pedido SHALL receber "Sala cheia" (REH-51 conta a vaga). (REH-65)
- IF o Mestre troca de música enquanto um Cantor ainda recebe faixas da anterior THEN a transferência anterior SHALL ser cancelada e os arquivos parciais apagados. (REH-66)
- IF chegam dados de música de uma versão já superada (trocada pelo Mestre) THEN o Cantor SHALL descartá-los. (REH-67)
- WHEN o Cantor fica sem rede com a música pausada THEN o áudio SHALL continuar pausado e a tela SHALL mostrar o mesmo estado sem rede, com "Seu áudio está pausado." em vez de "Seu áudio continua tocando". (REH-68)
- IF o "pronto" de uma pessoa chega para uma música que não é mais a da sala THEN o Mestre SHALL ignorá-lo. (REH-69)
- IF o aparelho do Mestre não consegue carregar uma faixa da própria música (arquivo apagado ou ilegível) THEN a Sala do Mestre SHALL mostrar "Uma faixa desta música não abre neste aparelho." com "Trocar música", e "Iniciar para todos" SHALL continuar desativado. (REH-70)
- IF a pessoa tenta abrir o Modo solo enquanto está numa sala THEN o app SHALL não abrir o Modo solo e SHALL mostrar o toast "Saia da sala para usar o Modo solo." (o motor de áudio pertence à sala; aprovado no Design). (REH-71)
- IF nada chega do Mestre por 10 s com a conexão aberta THEN o Cantor SHALL fechar a conexão e seguir o caminho de queda de REH-45/46 (áudio continua, "× Sem rede", tentativas de volta). (REH-72)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| REH-01 | P1: Preparar | Design | Implementing |
| REH-02 | P1: Preparar | Design | Implementing |
| REH-03 | P1: Preparar | Design | Implementing |
| REH-04 | P1: Preparar | Design | Implementing |
| REH-05 | P1: Preparar | Design | Implementing |
| REH-06 | P1: Preparar | Design | Implementing |
| REH-07 | P1: Preparar | Design | Implementing |
| REH-08 | P1: Preparar | Design | Implementing |
| REH-09 | P1: Preparar | Design | Implementing |
| REH-10 | P1: Preparar | Design | Implementing |
| REH-11 | P1: Preparar | Design | Implementing |
| REH-12 | P1: Preparar | Design | Implementing |
| REH-13 | P1: Preparar | Design | Implementing |
| REH-14 | P1: Preparar | Design | Implementing |
| REH-15 | P1: Preparar | Design | Implementing |
| REH-16 | P1: Iniciar/pausar | Design | Implementing |
| REH-17 | P1: Iniciar/pausar | Design | Implementing |
| REH-18 | P1: Iniciar/pausar | Design | Implementing |
| REH-19 | P1: Iniciar/pausar | Design | Implementing |
| REH-20 | P1: Iniciar/pausar | Design | Implementing |
| REH-21 | P1: Iniciar/pausar | Design | Implementing |
| REH-22 | P1: Iniciar/pausar | Design | Implementing |
| REH-23 | P1: Iniciar/pausar | Design | Implementing |
| REH-24 | P1: Iniciar/pausar | Design | Implementing |
| REH-25 | P1: Iniciar/pausar | Design | Implementing |
| REH-26 | P1: Iniciar/pausar | Design | Implementing |
| REH-27 | P1: Iniciar/pausar | Design | Implementing |
| REH-28 | P1: Iniciar/pausar | Design | Implementing |
| REH-29 | P1: Naipe/mix/letra | Design | Implementing |
| REH-30 | P1: Naipe/mix/letra | Design | Implementing |
| REH-31 | P1: Naipe/mix/letra | Design | Implementing |
| REH-32 | P1: Naipe/mix/letra | Design | Implementing |
| REH-33 | P1: Naipe/mix/letra | Design | Implementing |
| REH-34 | P1: Naipe/mix/letra | Design | Implementing |
| REH-35 | P1: Naipe/mix/letra | Design | Implementing |
| REH-36 | P1: Naipe/mix/letra | Design | Implementing |
| REH-37 | P1: Naipe/mix/letra | Design | Implementing |
| REH-38 | P1: Naipe/mix/letra | Design | Implementing |
| REH-39 | P1: Naipe/mix/letra | Design | Implementing |
| REH-40 | P1: Conexão | Design | Implementing |
| REH-41 | P1: Conexão | Design | Implementing |
| REH-42 | P1: Conexão | Design | Implementing |
| REH-43 | P1: Conexão | Design | Implementing |
| REH-44 | P1: Conexão | Design | Implementing |
| REH-45 | P1: Conexão | Design | Implementing |
| REH-46 | P1: Conexão | Design | Implementing |
| REH-47 | P1: Conexão | Design | Implementing |
| REH-48 | P1: Conexão | Design | Implementing |
| REH-49 | P1: Conexão | Design | Implementing |
| REH-50 | P1: Conexão | Design | Implementing |
| REH-51 | P1: Conexão | Design | Implementing |
| REH-52 | P1: Conexão | Design | Implementing |
| REH-53 | P1: Encerrar/sair | Design | Implementing |
| REH-54 | P1: Encerrar/sair | Design | Implementing |
| REH-55 | P1: Encerrar/sair | Design | Implementing |
| REH-56 | P1: Encerrar/sair | Design | Implementing |
| REH-57 | P1: Encerrar/sair | Design | Implementing |
| REH-58 | P1: Encerrar/sair | Design | Implementing |
| REH-59 | P2: Tela bloqueada | Design | Implementing |
| REH-60 | P2: Tela bloqueada | Design | Implementing |
| REH-61 | P2: Tela bloqueada | Design | Implementing |
| REH-62 | P2: Tela bloqueada | Design | Implementing |
| REH-63 | P2: Tela bloqueada | Design | Implementing |
| REH-64 | P2: Tela bloqueada | Design | Implementing |
| REH-65 | Edge | Design | Implementing |
| REH-66 | Edge | Design | Implementing |
| REH-67 | Edge | Design | Implementing |
| REH-68 | Edge | Design | Implementing |
| REH-69 | Edge | Design | Implementing |
| REH-70 | Edge | Design | Implementing |
| REH-71 | Edge | Design | Implementing |
| REH-72 | Edge | Design | Implementing |

**Coverage:** 72 total, 0 mapped to tasks, 71 unmapped ⚠️ (mapeamento no Tasks)

---

## Implicit-requirement dimensions

| Dimension | Coverage |
| --- | --- |
| Input validation & bounds | REH-35 (naipe fora da música), REH-28 (instante passado), REH-67/69 (versão superada) |
| Failure / partial-failure | REH-09/10 (falha ao carregar), REH-66 (parciais apagados), REH-70 (faixa local ilegível) |
| Idempotency / retry / dedup | REH-02 (hash já presente não baixa), REH-10 (só o que falta), REH-46 (tentativas) |
| Auth boundaries | REH-15 (só o Mestre comanda), REH-47/48 (volta com prova de chave) |
| Concurrency / ordering | REH-14/66/67 (troca de música durante transferência), REH-26 (pronto com música tocando) |
| Data lifecycle / expiry | REH-04/05/06 (música recebida), REH-52 (vaga liberada em 2 min) |
| Observability | N/A because o app não tem telemetria nem servidor; o estado aparece na UI (REH-07/08/43) |
| External-dependency failure | REH-45 (rede cai, áudio continua), REH-50 (volta falha) |
| State-transition integrity | REH-13 (trocar só parado), REH-16/17/21/23/25 (estados da ação primária), REH-55 (encerrado não reconecta) |

---

## Success Criteria

- [ ] Em teste E2E com dois controladores, "Iniciar para todos" agenda o mesmo instante (≥ 2 s à frente) nos dois motores, e "Pausar" e "Continuar" deixam os dois na mesma posição.
- [ ] Uma mensagem de reprodução forjada, repetida ou vinda de um Cantor não altera nenhum motor (teste E2E).
- [ ] Um Cantor que perde a conexão continua tocando e volta sem pedido de aprovação dentro de 2 min (teste E2E com relógio falso).
- [ ] Roteiro de teste em aparelho cobre a diferença de início audível ≤ 100 ms entre dois celulares (não executado sem aparelho).
