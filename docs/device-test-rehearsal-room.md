# Roteiro de teste no aparelho — Sala de ensaio

Confirma nos celulares o que o computador não consegue provar: a diferença audível de início entre dois aparelhos (meta ≤ 100 ms), a queda de Wi‑Fi com o áudio continuando e a volta sozinha, e a sala na tela bloqueada (spec `.specs/features/rehearsal-room/spec.md`; REH-18, REH-45, REH-46, REH-47, REH-49, REH-50, REH-55, REH-59–REH-64). O teste automatizado `test/e2e/rehearsal_room_flow_test.dart` já cobre o fluxo com relógios iguais; aqui valem os relógios, o Wi‑Fi e o áudio de verdade.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Dois celulares no **mesmo Wi‑Fi** (de casa ou do ensaio, não uma rede de visitantes, que costuma isolar os aparelhos). O ideal é um Android 8 ou mais novo e um iPhone com iOS 14 ou mais novo.
- Dois fones com fio do mesmo modelo (fone Bluetooth soma atraso próprio e estraga a medição do passo 6).
- No celular do Mestre, "Ave Verum Corpus" (Mozart) com faixas de Soprano, Contralto, Tenor e Baixo e a letra marcada no Editor de letra. Uma faixa com um clique ou ataque bem marcado no início ajuda o passo 6.
- Um terceiro aparelho para gravar o som (gravador do próprio celular ou do computador).
- Instalar a versão de **release** nos dois: `flutter run --release -d <aparelho>`.
- Seguir antes o roteiro `docs/device-test-room-entry.md` até o Cantor entrar na sala.

## Passos

1. **Mestre (Android):** criar a sala com "Ave Verum Corpus" (no Detalhe, "Ensaiar em grupo"), tocar "Começar a conduzir".
   - **Esperado:** a Sala do Mestre com "Sala <código>", o nome da música, "1 de 1 prontos" quando o aparelho terminar de carregar, a aba "Pessoas / Letra" e "Iniciar para todos" ativo. Antes de carregar: "Iniciar para todos" desativado com "Carregando a música neste aparelho".
2. **Cantor (iPhone):** entrar na sala como "Ana" e esperar.
   - **Esperado:** no Cantor, "Ave Verum Corpus", "Mestre: Marina", "Sincronizado" e, ao terminar de receber, "Escolha seu naipe" e a barra de tempo. No Mestre, Ana em "Cantor · carregando" e depois "Cantor · pronto" (verde) com a latência em ms; o cabeçalho passa a "2 de 2 prontos". Na Biblioteca do Cantor (depois do ensaio), a música aparece como recebida.
3. **Cantor:** tocar "Tenor".
   - **Esperado:** o aviso "Naipe: Tenor"; no Mestre, o selo T na linha de Ana.
4. **Mestre:** tocar "Iniciar para todos".
   - **Esperado:** os dois começam cerca de 2 s depois do toque, juntos; o Mestre mostra "Tocando · 0:00 de 2:58" e "Pausar para todos"; "Trocar música" some. No Cantor, a letra acompanha e "Próxima é sua" aparece antes das linhas do Tenor.
5. **Cantor:** arrastar o "Minha voz × Coro" e tocar "Silenciar".
   - **Esperado:** o rótulo muda ("mais você", "meio a meio", "mais coro") sem parar o áudio; "Silenciar" zera o som só no Cantor com o aviso "Áudio silenciado"; tocar de novo volta com "Áudio de volta".
6. **Diferença de início (≤ 100 ms):** os dois celulares lado a lado, alto‑falante ligado (ou os dois fones encostados no microfone do gravador). Gravar, tocar "Pausar para todos", depois "Continuar para todos" e deixar tocar 10 s. Repetir 5 vezes.
   - **Esperado:** no gravador, o ataque de cada aparelho aparece duas vezes com intervalo ≤ 100 ms em todas as repetições. Anotar os 5 valores (um editor de áudio mostra o intervalo entre as duas ondas).
7. **Mestre:** tocar "Pausar para todos" em 1:00 e "Continuar para todos".
   - **Esperado:** os dois param no mesmo ponto ("Pausado · 1:00 de 2:58") e voltam dali, não do começo.
8. **Queda de Wi‑Fi no Cantor, tocando:** com a música tocando, desligar o Wi‑Fi do Cantor.
   - **Esperado:** o áudio do Cantor continua; a pílula vira "× Sem rede"; o card "Seu áudio continua tocando", "A faixa já está no aparelho. Pausas e loops do Mestre chegam quando a rede voltar." e "Reconectando… tentativa N" subindo; o botão "Reconectar agora". No Mestre, Ana em "Cantor · sem rede".
9. **Mestre, durante a queda:** tocar "Pausar para todos". **Cantor:** religar o Wi‑Fi em até 1 min.
   - **Esperado:** o Cantor volta sozinho, **sem pedido no Mestre**, a pílula volta a "Sincronizado" e o áudio pausa no ponto do Mestre.
10. **Queda longa:** desligar o Wi‑Fi do Cantor por mais de 2 min.
    - **Esperado:** depois de 2 min, "Não deu para voltar à sala." com "Sair" e "Pedir para entrar de novo". No Mestre, Ana some da lista. "Pedir para entrar de novo" (com o Wi‑Fi religado) abre Entrar em sala; o pedido aparece no Mestre como um pedido novo.
11. **Queda sem aviso:** com Ana na sala tocando, afastar o Cantor do roteador até o Wi‑Fi ficar ligado mas sem passar dados (ou bloquear o tráfego no roteador).
    - **Esperado:** depois de uns 5 s, "Conexão fraca"; depois de uns 10 s, "× Sem rede" e as tentativas. No Mestre, a latência de Ana em laranja e o aviso "Ana está com conexão fraca. O áudio já carregou e continua tocando. Peça para chegar perto do roteador.".
12. **Tela bloqueada, Mestre:** tocando, bloquear a tela do Mestre.
    - **Esperado:** o áudio continua; a notificação mostra "Ave Verum Corpus" e "Sala de Marina"; Pausar na notificação pausa **os dois** aparelhos; Tocar retoma os dois; arrastar a barra da notificação não muda nada; aparece **um só** controle de mídia do Cantaê (REH-64).
13. **Tela bloqueada, Cantor:** tocando, bloquear a tela do Cantor.
    - **Esperado:** a notificação com "Sala de Marina"; Pausar na notificação silencia **só o Cantor** (o Mestre continua tocando e a linha do tempo segue); Tocar devolve o som no ponto certo.
14. **Cantor:** tocar "Sair" e confirmar ("Sair da sala? Seu áudio para.").
    - **Esperado:** o Cantor para e volta à Biblioteca; no Mestre, o aviso "Ana saiu da sala." e a vaga liberada.
15. **Mestre:** com Ana de volta na sala, tocar "Encerrar" e confirmar ("Encerrar a sala? Todos saem e o áudio para.").
    - **Esperado:** os dois param; o Mestre volta à Biblioteca; o Cantor volta à Biblioteca com o aviso "O Mestre encerrou a sala." e **não** tenta reconectar; as notificações somem.

## O que registrar no STATE.md

- Aparelhos e versões.
- Os 5 intervalos do passo 6 (em ms) e se algum passou de 100 ms.
- Passos com resultado diferente do esperado, em especial 8–11 (rede) e 12–13 (tela bloqueada).
