# Roteiro de teste no aparelho — Controles da sala de ensaio

Confirma nos celulares o que o computador não consegue provar: a volta do loop soando junta nos aparelhos, o respiro de 0,5 s mesmo num aparelho lento, o clique do metrônomo no volume de cada um, a troca de Mestre com o áudio continuando e a sala que fecha sozinha (spec `.specs/features/rehearsal-room-controls/spec.md`; CTL-05, CTL-08, CTL-16, CTL-18, CTL-27, CTL-29, CTL-34–CTL-37, CTL-43). Os testes `test/e2e/rehearsal_room_controls_flow_test.dart` e `test/e2e/master_handover_flow_test.dart` já cobrem o fluxo com relógios iguais e motores de áudio que só registram; aqui valem os relógios, o Wi‑Fi (mDNS) e o áudio de verdade.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Três celulares no **mesmo Wi‑Fi** (não uma rede de visitantes): pelo menos um Android 8 ou mais novo e um iPhone com iOS 14 ou mais novo. Se der, um deles antigo ou lento (o "aparelho lento" do passo 4).
- Fones com fio do mesmo modelo (Bluetooth soma atraso próprio).
- No celular de Marina, "Ave Verum Corpus" (Mozart) com faixas de Soprano, Contralto, Tenor e Baixo, letra marcada e andamento "72 BPM · 4 tempos" (Modo solo → "Ajustar andamento"), sem "ligar ao abrir".
- Um aparelho para gravar o som (gravador do celular ou do computador).
- Instalar a versão de **release** nos três: `flutter run --release -d <aparelho>`.
- Seguir antes `docs/device-test-rehearsal-room.md` até Pedro e Ana estarem na sala com a música pronta. Marina é o Mestre (Android); Pedro (iPhone) e Ana (o terceiro) são Cantores.

## Passos

### Loop

1. **Marina:** com a música parada, olhar a linha de controles.
   - **Esperado:** "Marcar início do loop" desativado com "Inicie a música para marcar o loop." acima; "Metrônomo ♩ 72" ativo (72 em fonte de números).
2. **Marina:** "Iniciar para todos"; em 0:41, "Marcar início do loop"; em 1:12, "Marcar fim do loop".
   - **Esperado:** depois do primeiro toque, o botão vira "Marcar fim do loop" e nada muda nos Cantores. Depois do segundo, o botão vira "Desligar loop" (verde claro), a barra de Marina mostra a região do trecho com "Repetindo trecho 0:41–1:12"; em Pedro e Ana, a região e "Repetindo trecho 0:41–1:12 · Mestre: Marina".
3. **Volta do loop soando junta:** os três celulares lado a lado com o alto‑falante ligado (ou os fones encostados no microfone do gravador). Gravar três voltas do trecho.
   - **Esperado:** em cada volta, os três param em 1:12, ficam meio segundo em silêncio (o respiro) e recomeçam em 0:41 juntos: no gravador, o ataque de 0:41 dos três aparelhos com intervalo ≤ 100 ms. Anotar os intervalos das três voltas. A volta acontece sem rede: repetir uma volta com o Wi‑Fi de Ana desligado e ela também volta junto.
4. **Respiro num aparelho lento:** se houver um aparelho antigo, abrir outros apps pesados nele antes e repetir o passo 3.
   - **Esperado:** o respiro continua audível (um corte curto, não um salto) e o recomeço segue junto com os outros (≤ 100 ms). Anotar se o aparelho lento atrasa ou corta o começo do trecho.
5. **Marina:** "Pausar para todos" no meio do trecho e "Continuar para todos".
   - **Esperado:** todos param e voltam do mesmo ponto, dentro do trecho; o loop continua ("Desligar loop" ainda verde).
6. **Marina:** "Desligar loop" em 0:55.
   - **Esperado:** ninguém volta ao começo da música: os três seguem de 0:55 adiante e passam de 1:12 normalmente; a região some das barras.
7. **Início marcado e a música acaba:** "Marcar início do loop" perto do fim (2:50) e não marcar o fim.
   - **Esperado:** quando a música acaba, o início marcado é descartado e o botão volta a "Marcar início do loop" (CTL-44). ("Trecho recusado" não aparece na sala: sem arrastar, a posição só anda para frente; ele está coberto nos testes.)

### Metrônomo

8. **Marina:** tocando, "Metrônomo ♩ 72".
   - **Esperado:** o toast "Metrônomo ligado para todos"; o botão fica verde claro; nos três aparelhos o clique soa no tempo da música, junto com as vozes (≤ 100 ms entre aparelhos na gravação); a linha "Metrônomo" (volume e M) aparece no painel de Marina e no painel inferior de Pedro e Ana, em 100 %.
9. **Clique no volume de cada um:** Ana baixa a linha "Metrônomo" para uns 30 %; Pedro toca M.
   - **Esperado:** o clique de Ana fica mais baixo só no aparelho dela; o de Pedro some só nele; o de Marina continua em 100 %. As vozes não mudam em ninguém. "Silenciar" em Ana cala vozes e clique; "Voltar o áudio" devolve o clique a 30 %.
10. **Clique com o loop:** ligar de novo o loop (passo 2) com o metrônomo ligado.
    - **Esperado:** o clique acompanha a volta do trecho e o respiro, sem tique fora do tempo depois do recomeço.
11. **Marina:** "Metrônomo ♩ 72" de novo.
    - **Esperado:** o toast "Metrônomo desligado para todos"; o clique para nos três; a linha "Metrônomo" some.

### Passar mestre

12. **Duas salas com o mesmo nome no Wi‑Fi:** antes de passar, Pedro olha "Entrar em sala" num quarto aparelho (ou anota pelo Ana, saindo e voltando depois).
    - **Esperado:** "Sala de Marina" na lista. Durante a troca (passo 14), o anúncio novo do aparelho de Pedro e o antigo de Marina coexistem por um instante com o mesmo nome do serviço: no Android e no iOS, nenhum dos dois falha ao registrar (o sistema renomeia um deles sozinho, por exemplo com "(2)"), e a lista nunca fica vazia.
13. **Bia** (quarto aparelho, se houver): pede para entrar e fica esperando a aprovação de Marina.
14. **Marina:** tocando com o loop ligado, "Pessoas" → "Passar mestre" → escolher Pedro → confirmar ("Passar mestre para Pedro?" / "Pedro passa a controlar a sala. Você continua cantando.", "Passar mestre"). Cronometrar do toque em "Passar mestre" até Pedro ver os controles.
    - **Esperado:** em Marina, por um instante, os controles desativados com "Passando o mestre para Pedro…". O áudio **não para** em ninguém e a próxima volta do loop acontece no tempo de sempre. Pedro abre a Sala do Mestre com o toast "Você agora é o Mestre.", o mesmo código, o mesmo naipe e mix; Marina vai para a Tela do Cantor com "Pedro agora é o Mestre." e o naipe e mix dela; Ana recebe "Pedro agora é o Mestre." e "Mestre: Pedro", sem pedir para entrar. Anotar o tempo até os controles voltarem em Pedro (meta: poucos segundos, nunca mais de 10 s).
15. **A sala continua listada durante a troca:** com o quarto aparelho em "Entrar em sala" durante o passo 14.
    - **Esperado:** a sala não some da lista: passa de "Sala de Marina" para "Sala de Pedro" sem ficar vazia mais que um instante. O código continua o mesmo.
16. **Bia:** olhar a tela depois do passo 14.
    - **Esperado:** "A sala mudou de Mestre" com "Peça para entrar de novo." e "Pedir para entrar de novo"; tocar o botão faz o pedido aparecer em Pedro.
17. **Pedro:** "Pausar para todos" e "Continuar para todos".
    - **Esperado:** Marina (agora Cantora) e Ana pausam e continuam juntas com Pedro.
18. **Tela bloqueada depois da troca:** bloquear as telas de Pedro e de Marina.
    - **Esperado:** nos três, a notificação mostra "Sala de Pedro". Em Pedro, Pausar/Tocar valem para todos; em Marina, Pausar/Tocar só silenciam ou voltam o áudio dela. Aparece um só controle de mídia do Cantaê em cada aparelho.
19. **Falha ao passar:** Pedro passa o mestre para Ana e, logo depois de confirmar, Ana desliga o Wi‑Fi.
    - **Esperado:** em até 10 s, Pedro vê "Não deu para passar o mestre." e continua Mestre, com os controles de volta; Ana volta sozinha ao religar o Wi‑Fi (até 2 min).

### Sala parada

20. **Fechar por inatividade:** Pedro pausa e ninguém mexe na sala por 30 min (o relógio do aparelho não serve para adiantar: o sistema acerta a hora pela rede).
    - **Esperado:** aos 25 min, só Pedro vê "A sala fecha em 5 min sem atividade" com "Manter aberta"; tocar "Manter aberta" tira o aviso. Sem tocar em nada mais 30 min, todos param e voltam à Biblioteca com o aviso "A sala fechou depois de 30 min sem atividade.".

## O que registrar no STATE.md

- Aparelhos e versões.
- Os intervalos de cada volta do passo 3 (em ms) e se algum passou de 100 ms; o resultado do passo 4 no aparelho lento.
- O tempo do passo 14 até os controles voltarem em Pedro.
- Se no passo 12 algum registro mDNS falhou ou a sala sumiu da lista no passo 15 (Android e iOS).
- Passos com resultado diferente do esperado, em especial 3–4 (loop), 9 (volume do clique) e 14–19 (troca de Mestre).
