# Roteiro de teste no aparelho — Visitante na sala

Confirma nos celulares o que o computador não consegue provar: o Visitante que não baixa nada sem liberação, o áudio liberado começando junto com a sala, a tela bloqueada que só silencia o próprio aparelho, a queda de Wi‑Fi com o áudio continuando e a troca de Mestre com um Visitante na sala (spec `.specs/features/room-visitor/spec.md`; VIS-01, VIS-05, VIS-08, VIS-28–VIS-39, VIS-40–VIS-46, VIS-51, VIS-53). Os testes `test/e2e/visitor_flow_test.dart` e `test/e2e/visitor_handover_flow_test.dart` já cobrem o fluxo com relógios iguais e motores de áudio que só registram; aqui valem os relógios, o Wi‑Fi (mDNS) e o áudio de verdade.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Três celulares no **mesmo Wi‑Fi** (não uma rede de visitantes): pelo menos um Android 8 ou mais novo e um iPhone com iOS 14 ou mais novo.
- Fones com fio do mesmo modelo (Bluetooth soma atraso próprio).
- No celular de Marina, "Ave Verum Corpus" (Mozart) com faixas de Soprano, Contralto, Tenor e Baixo e letra marcada. No celular de Ana, a Biblioteca **sem** essa música.
- Um aparelho para gravar o som (gravador do celular ou do computador).
- Instalar a versão de **release** nos três: `flutter run --release -d <aparelho>`.
- Marina (Android) é o Mestre; Pedro (iPhone) entra como Cantor seguindo `docs/device-test-rehearsal-room.md` até estar com a música pronta. Ana (o terceiro) é a Visitante.

## Passos

### Entrar como Visitante

1. **Ana:** "Entrar em sala", escolher "Sala de Marina" e olhar o rodapé.
   - **Esperado:** "Entrar como" com "Cantor" selecionado. Ao tocar "Visitante", aparece "Visitantes acompanham a letra e só ouvem o áudio se o Mestre liberar.".
2. **Ana:** com "Visitante", digitar o código da sala.
   - **Esperado:** enquanto o pedido espera, o controle "Entrar como" fica desativado. Em Marina, o pedido mostra "Ana" com "quer entrar como Visitante" e só "Recusar" / "Aprovar" (sem "Aprovar como visitante").
3. **Marina:** "Aprovar".
   - **Esperado:** Ana abre a Tela do Visitante, não a do Cantor: título da música, "Sala de Marina · parado", o cartão "Você está sem áudio" com "Pedir áudio", a letra sem destaque de naipe e o rodapé "Visitantes acompanham a letra. Só o Mestre controla a sala.". Em Marina, "Pessoas" mostra Ana com o selo "V" e "Visitante · sem áudio"; a contagem de prontos não espera por Ana.

### Sem áudio, nada baixa

4. **Ana:** anotar o espaço usado pelo Cantaê (Ajustes do sistema → Apps → Cantaê → Armazenamento). **Marina:** "Iniciar para todos" e deixar tocar 30 s.
   - **Esperado:** em Ana, nenhum som; o cabeçalho passa a "Sala de Marina · tocando" com o tempo andando junto com o de Marina (anote a diferença que vir) e a letra acompanha. O espaço do app em Ana não cresce (0 MB de áudio recebido). Ana não vê nenhum botão de tocar, pausar, loop ou naipe.

### Liberar o áudio

5. **Ana:** "Pedir áudio".
   - **Esperado:** o cartão vira "Pedido enviado" com "Cancelar pedido". Em Marina, Ana fica "Visitante · pediu áudio" com "Recusar" e "Liberar áudio" logo abaixo.
6. **Ana:** "Cancelar pedido"; depois "Pedir áudio" de novo. **Marina:** "Recusar".
   - **Esperado:** ao cancelar, Marina volta a ver "Visitante · sem áudio". Depois da recusa, Ana vê o toast "Marina não liberou o áudio." e o cartão "Você está sem áudio" de novo.
7. **Ana:** "Pedir áudio". **Marina:** "Liberar áudio", com a música tocando.
   - **Esperado:** em Ana, "Carregando a música…" e, quando termina, o áudio entra no ponto em que a sala está, com todas as faixas no mesmo volume. Em Marina, Ana passa por "Visitante · carregando" e fica "Visitante · pronto".
8. **Começo junto:** os três celulares lado a lado com o alto‑falante ligado (ou os fones encostados no microfone do gravador). **Marina:** "Pausar para todos" e, depois de uns segundos, "Continuar para todos". Gravar três vezes.
   - **Esperado:** no gravador, o recomeço dos três aparelhos com intervalo ≤ 100 ms em cada vez. Anotar os três intervalos. Com o loop ligado por Marina (0:41–1:12), Ana volta ao começo do trecho junto com os outros; com o metrônomo ligado, Ana ouve o clique.
9. **Ana:** "Silenciar" e depois "Voltar o áudio".
   - **Esperado:** só o aparelho de Ana cala e volta, no ponto certo da música; Marina e Pedro não mudam.

### Tela bloqueada

10. **Ana:** com o áudio liberado e tocando, bloquear a tela.
    - **Esperado:** a notificação e a tela bloqueada mostram "Ave Verum Corpus" e "Sala de Marina", com um só controle de mídia do Cantaê. O áudio continua com a tela apagada.
11. **Ana:** na tela bloqueada, "Pausar" e depois "Tocar".
    - **Esperado:** só Ana cala e volta ao ponto em que a sala está; a sala continua tocando em Marina e Pedro. Arrastar a barra na tela bloqueada não muda nada.
12. **Ana sem áudio:** Ana sai da sala, entra de novo como Visitante sem pedir áudio e bloqueia a tela.
    - **Esperado:** nenhum controle de mídia do Cantaê na tela bloqueada.

### Wi‑Fi cai e volta

13. **Ana:** com o áudio liberado e tocando, desligar o Wi‑Fi por 20 s e religar.
    - **Esperado:** o áudio de Ana **não para** enquanto o Wi‑Fi está desligado; o selo vira "Sem rede" (ou "Conexão fraca" antes). Em Marina, Ana fica "Visitante · sem rede". Ao religar, Ana volta sozinha, sem pedir para entrar, ainda como Visitante com áudio: em Marina, "Visitante · pronto"; o áudio de Ana se realinha com a sala (um corte curto é aceitável, não uma parada).

### Passar mestre com um Visitante

14. **Marina:** tocando, "Pessoas" → "Passar mestre".
    - **Esperado:** a lista mostra só Pedro; Ana (Visitante) não aparece.
15. **Marina:** escolher Pedro e confirmar.
    - **Esperado:** o áudio de Ana **não para**. Ana recebe "Pedro agora é o Mestre.", o cabeçalho passa a "Sala de Pedro" e ela continua com o áudio, sem pedir para entrar. Em Pedro, "Pessoas" mostra Ana como "Visitante · pronto".
16. **Pedro:** "Pausar para todos" e "Continuar para todos".
    - **Esperado:** Ana pausa e continua junto com os outros (≤ 100 ms, como no passo 8).

## O que registrar no STATE.md

- Aparelhos e versões.
- O espaço do app em Ana antes e depois do passo 4.
- Os intervalos de cada recomeço do passo 8 (em ms) e se algum passou de 100 ms.
- Passos com resultado diferente do esperado, em especial 4 (nada baixa), 8 (começo junto), 11 (só silencia Ana), 13 (queda de Wi‑Fi) e 15 (troca de Mestre).
