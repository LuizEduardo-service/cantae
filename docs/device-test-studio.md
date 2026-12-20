# Roteiro de teste no aparelho — Studio (corte de áudio)

Confirma nos celulares o que o computador não consegue provar: o seletor de arquivos do sistema, o FFmpeg de verdade cortando e tocando a prévia num celular, o build e o canal `cantae/storage` no iOS e o tamanho do app publicado (spec `.specs/features/studio/spec.md`; STU-01–STU-09, STU-23–STU-27, STU-31–STU-38, STU-55, STU-60, STU-63, STU-64; AD-023). Os testes `test/e2e/studio_flow_test.dart` e `test/e2e/studio_draft_test.dart` já cobrem o fluxo com o banco, as pastas e o salvamento das faixas de verdade, com um FFmpeg falso; `integration_test/studio_toolkit_test.dart` cobre o FFmpeg no emulador Android. Aqui valem o `file_picker`, o `ffmpeg_kit_flutter_new_audio`, o `just_audio` e o canal nativo em aparelhos reais.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Um celular Android 8 ou mais novo (de preferência arm64) e um iPhone com iOS 14 ou mais novo. Um Mac com Xcode para o build do iOS.
- Nos dois celulares, em Arquivos/Downloads:
  - `ensaio-geral.mp3`: 20 min, com os naipes em sequência (Soprano 0:00–5:00, Contralto 5:00–10:00, Tenor 10:00–15:00, Baixo 15:00–20:00); pode ser gerado com `ffmpeg -f lavfi -i "sine=440:d=300" ...` em quatro tons e concatenado;
  - `foto.mp3`: uma foto PNG renomeada para `.mp3`;
  - `ensaio-longo.wav`: um WAV de mais de 60 min (ou de mais de 400 MB).
- Em cada celular, "Ave Verum Corpus" (Mozart) criada no aparelho, só com a faixa de Soprano.
- Instalar a versão de **release**: `flutter run --release -d <aparelho>`.

## Passos

### Importar a fonte

1. Detalhe de "Ave Verum Corpus" → "Cortar áudio no Studio".
   - **Esperado:** "Nenhum áudio ainda" e "Importe o áudio com os naipes em sequência." com "Importar áudio".
2. "Importar áudio" e cancelar o seletor do sistema.
   - **Esperado:** volta ao mesmo estado, sem toast.
3. "Importar áudio" e escolher `foto.mp3`.
   - **Esperado:** toast "Não deu para ler este áudio. Use MP3, M4A ou WAV."; nada novo no Studio.
4. "Importar áudio" e escolher `ensaio-longo.wav`.
   - **Esperado:** toast "Este áudio é grande demais para o Studio.".
5. "Importar áudio" e escolher `ensaio-geral.mp3`. Anotar o tempo até a forma de onda.
   - **Esperado:** "Lendo o áudio…" (o leitor de tela anuncia a frase) e nenhum botão; depois "ensaio-geral.mp3", "Duração 20:00.0", a forma de onda com a régua e o playhead. A tela não trava durante a leitura.

### Trechos e prévia

6. Criar 4 trechos com "Adicionar trecho": ajustar o primeiro arrastando as alças e os outros digitando os tempos; destinos Soprano, Contralto, Tenor e Baixo.
   - **Esperado:** cada alça segue o dedo e o campo mostra o tempo; o trecho na onda tem a cor e a letra do naipe.
7. Com o TalkBack / VoiceOver ligado, focar uma alça e deslizar para cima e para baixo.
   - **Esperado:** "Início de Soprano", o valor em `mm:ss.s` e passos de 0,1 s.
8. "Ouvir" no trecho do Contralto (5:00–10:00), esperar o fim; depois "Ouvir" no Soprano e, no meio, "Ouvir" no Tenor.
   - **Esperado:** toca só o trecho certo, para sozinho no fim e o botão volta a "Ouvir"; tocar outro trecho para o anterior.
9. Durante a prévia do Tenor, arrastar o fim para 12:00 e depois sair do Studio com "Guardar rascunho".
   - **Esperado:** a prévia respeita o novo fim; ao sair, o som para.

### Extrair

10. "Retomar corte" no Detalhe, voltar o fim do Tenor para 15:00 e "Extrair faixas".
    - **Esperado:** "Substituir faixas?" listando Soprano.
11. "Cancelar" e "Extrair faixas" de novo → "Substituir faixas"; no meio do segundo trecho, "Cancelar extração".
    - **Esperado:** o primeiro "Cancelar" não muda nada. Durante a extração, "Soprano: 40 %" avançando (anunciado pelo leitor de tela) e "Cancelar extração". Depois de cancelar, os 4 trechos continuam e o Detalhe ainda mostra só a faixa antiga de Soprano.
12. "Extrair faixas" → "Substituir faixas" e esperar o fim, com a tela bloqueada no meio. Anotar o tempo total.
    - **Esperado:** "Faixas criadas" com os 4 naipes e "05:00.0" em cada; meta: menos de 2 minutos para os 20 min.
13. "Guardar para recortar depois" → "Alinhar entradas" → "Ouvir em loop"; depois "Ensaiar só".
    - **Esperado:** o Alinhamento lista Soprano, Contralto, Tenor e Baixo com atraso 0; cada naipe toca o trecho certo, sem estalo no começo nem no fim; o Modo solo toca as 4 juntas.
14. Sem espaço: encher o armazenamento até sobrar menos de 100 MB e "Extrair faixas" (antes, adicione um trecho com destino Playback, para haver o que extrair).
    - **Esperado:** toast "Falta espaço no celular para extrair as faixas." e nada começa.

### Fechar no meio e privacidade

15. Iniciar uma extração e, no meio, fechar o app pelo gerenciador de tarefas; abrir de novo.
    - **Esperado:** o Detalhe mostra "Você tem um corte em andamento."; a música não mudou; o Studio abre com os trechos como antes.
16. Exportar "Ave Verum Corpus" como `.cantae` e abrir o ZIP no computador.
    - **Esperado:** só `manifest.json` e as faixas publicadas; nenhum `ensaio-geral`, `source` ou `waveform`.
17. Perfil → "Seus dados" → apagar tudo.
    - **Esperado:** o app volta ao onboarding; pelo Device Explorer do Android Studio ou pelo Download Container do Xcode, a pasta `library/studio/` não existe mais.

### Fonte grande, tema escuro e acessibilidade

18. Fonte do sistema em 130 % (ou o maior tamanho) e tema Escuro; repetir os passos 5, 6, 11 e 12.
    - **Esperado:** nada corta nem vaza; alças e botões com pelo menos 44 dp; textos com contraste nos dois temas.

### iOS (num Mac)

19. `cd ios && pod install && cd .. && flutter build ios --release`, depois rodar no iPhone pelo Xcode.
    - **Esperado:** o build passa com o `ffmpeg_kit_flutter_new_audio` 2.6.x e o alvo iOS 14.0.
20. Repetir os passos 1–13 no iPhone.
    - **Esperado:** os mesmos resultados. No passo 14, o canal `cantae/storage` devolve o espaço livre (o toast aparece); se o canal falhar, a extração não é bloqueada e uma falha cai no resultado como trecho que falhou.

### Tamanho do app (AD-023)

21. `flutter build appbundle --release` e `flutter build apk --release --split-per-abi`.
    - **Esperado:** o APK `app-arm64-v8a-release.apk` cresce cerca de 21 MB em relação à versão sem o Studio (spike: 22,3 → 42,9 MB de `.so`); o APK universal não é o que se publica. Para o bundle, conferir no Play Console (ou `bundletool get-size total`) o tamanho entregue a um aparelho arm64.

## O que registrar no STATE.md

- Aparelhos e versões.
- Tempo de leitura da fonte (passo 5) e da extração dos 20 min (passo 12).
- Diferença de duração de cada faixa gerada para o trecho (meta: até 50 ms), lida no Alinhamento ou com `ffprobe`.
- Tamanhos do passo 21 (APK por ABI e tamanho entregue pelo bundle).
- Passos com resultado diferente do esperado, em especial 3 (arquivo falso), 11 (cancelar), 15 (app fechado no meio), 16 (pacote sem rascunho) e 20 (iOS).
