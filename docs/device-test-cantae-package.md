# Roteiro de teste no aparelho — Pacote `.cantae` e "Exportar meus dados"

Confirma nos celulares o que o computador não consegue provar: o menu Compartilhar do sistema, o seletor de arquivos do sistema e um pacote que viaja de verdade por WhatsApp e Google Drive (spec `.specs/features/cantae-package/spec.md`; PKG-01–PKG-04, PKG-08–PKG-14, PKG-20–PKG-31, PKG-38, PKG-39). Os testes `test/e2e/song_package_flow_test.dart`, `test/e2e/song_package_conflict_test.dart` e `test/e2e/personal_data_export_test.dart` já cobrem o fluxo com o ZIP, os hashes e o banco de verdade; aqui valem os plugins `share_plus` e `file_picker` e os apps de terceiros.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Dois celulares: um Android 8 ou mais novo (Marina) e um iPhone com iOS 14 ou mais novo (Ana). Os dois com WhatsApp e Google Drive instalados e uma conta em cada.
- No celular de Marina, "Ave Verum Corpus" (Mozart) com faixas de Soprano, Contralto, Tenor e Baixo e letra marcada, e uma música "Jubilate Deo" **sem** faixas.
- No celular de Ana, a Biblioteca **sem** "Ave Verum Corpus".
- Instalar a versão de **release** nos dois: `flutter run --release -d <aparelho>`.

## Passos

### Exportar

1. **Marina:** abrir "Jubilate Deo" e tocar "Exportar".
   - **Esperado:** toast "Adicione uma faixa antes de exportar."; o menu Compartilhar não abre.
2. **Marina:** abrir "Ave Verum Corpus" e tocar "Exportar"; tocar de novo logo em seguida.
   - **Esperado:** a pílula mostra "Preparando pacote…" e o segundo toque não faz nada. Depois abre o menu Compartilhar do sistema com o arquivo "Ave Verum Corpus.cantae".
3. **Marina:** fechar o menu Compartilhar sem escolher nada.
   - **Esperado:** volta ao Detalhe, sem toast; a pílula volta a "Exportar".
4. **Marina:** "Exportar" de novo e enviar pelo WhatsApp para Ana.
   - **Esperado:** a conversa mostra um documento "Ave Verum Corpus.cantae" com o tamanho próximo à soma das faixas.
5. **Marina:** "Exportar" de novo e salvar no Google Drive.
   - **Esperado:** o arquivo aparece no Drive com o mesmo nome e tamanho do passo 4.

### Importar num aparelho vazio

6. **Ana:** baixar o documento do WhatsApp. No Cantaê, Biblioteca vazia → "Abrir pacote .cantae".
   - **Esperado:** abre o seletor de arquivos do sistema.
7. **Ana:** cancelar o seletor.
   - **Esperado:** volta à Biblioteca, sem toast e sem mudança.
8. **Ana:** "Abrir pacote .cantae" e escolher o arquivo do WhatsApp.
   - **Esperado:** "Verificando pacote…" (com o leitor de tela ligado, ele anuncia a frase); depois abre o Detalhe de "Ave Verum Corpus" com o toast "Música importada.", 4 naipes com faixa e "Criada por você".
9. **Ana:** "Ensaiar só" e tocar a música; abrir "Sincronizar letra".
   - **Esperado:** as 4 faixas tocam juntas, como em Marina; a letra está lá com os tempos marcados e pode ser editada.

### Pacote alterado e arquivo errado

10. **Ana:** "Importar" e escolher uma foto ou um PDF qualquer.
    - **Esperado:** "Este pacote está corrompido ou foi alterado." com "Escolher outro pacote"; a Biblioteca não muda.
11. **Ana:** "Escolher outro pacote" e escolher o arquivo do Google Drive (passo 5).
    - **Esperado:** sem folha de conflito: volta à Biblioteca com o toast "Você já tem esta música.".

### Conflito

12. **Marina:** em "Ave Verum Corpus", trocar o atraso de uma faixa em "Alinhar entradas", salvar, exportar e enviar para Ana pelo WhatsApp. **Ana:** "Importar" e escolher o novo arquivo.
    - **Esperado:** a folha com o nome do arquivo, "✓ Pacote íntegro", "Você já tem esta música", "Sua versão" / "Do pacote" e as três opções sem nenhuma marcada; o botão diz "Escolha uma opção" e não responde.
13. **Ana:** tocar "Substituir a minha".
    - **Esperado:** a opção fica vermelha, aparece o aviso "Suas faixas, alinhamento e letra desta música serão trocados pelos do pacote." e o botão vira "Substituir minha música", vermelho. Com o leitor de tela, as opções são lidas como botões de opção (rádio), com o estado marcado.
14. **Ana:** tocar fora da folha (no fundo escurecido).
    - **Esperado:** a folha fecha, volta à Biblioteca sem toast e nada muda.
15. **Ana:** importar o mesmo arquivo, "Manter as duas" → "Importar como cópia".
    - **Esperado:** abre o Detalhe de "Ave Verum Corpus (cópia)" com o toast "Música importada."; a Biblioteca mostra as duas.
16. **Ana:** ensaiar 1 minuto a original no Modo solo. Importar o arquivo de novo, "Substituir a minha" → "Substituir minha música".
    - **Esperado:** abre o Detalhe com o toast "Música substituída."; o atraso novo aparece em "Alinhar entradas" e "Ensaios anteriores (1)" continua lá.

### Exportar meus dados

17. **Ana:** Perfil → "Privacidade e exclusão" → "Exportar meus dados".
    - **Esperado:** o botão é cinza (não verde), mostra "Exportando…" e depois abre o menu Compartilhar com "cantae-meus-dados-AAAA-MM-DD.json", com a data de hoje.
18. **Ana:** salvar o arquivo no Google Drive e abrir o conteúdo no computador.
    - **Esperado:** o nome de exibição, o naipe padrão, "showNameInRooms", o tema e o ensaio do passo 16 (música, início, duração, modo, papel, participantes, loops). Nenhum id do aparelho, nome do arquivo da foto, caminho ou áudio.

### Fonte grande e tema escuro

19. **Ana:** fonte do sistema no maior tamanho que o aparelho deixar e tema Escuro no Perfil; repetir os passos 2, 12 e 17.
    - **Esperado:** nada corta nem vaza; a folha de conflito rola quando não cabe; os textos têm contraste nos dois temas.

## O que registrar no STATE.md

- Aparelhos e versões.
- O tamanho do pacote nos passos 4 e 5 e o tempo de "Verificando pacote…" no passo 8.
- Se o menu Compartilhar e o seletor abriram e fecharam como esperado em cada sistema (passos 2, 3, 6, 7).
- Passos com resultado diferente do esperado, em especial 8 (importar), 10 (arquivo errado), 14 (fechar sem mudar), 16 (histórico mantido) e 18 (nada pessoal no arquivo).
