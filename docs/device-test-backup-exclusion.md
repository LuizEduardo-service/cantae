# Roteiro de teste no aparelho — Dados fora do backup do sistema

Confirma nos celulares que o backup do sistema não leva os dados do Cantaê (spec `.specs/features/quality-release/spec.md`; QR-01, QR-02, QR-04). O teste `test/platform/backup_exclusion_test.dart` só confere que a configuração está no código; o efeito depende do sistema. A Apple trata a marca `isExcludedFromBackup` como orientação ao sistema, não como garantia.

**Situação:** ainda não executado. Ao executar, anote para cada passo "ok" ou o que aconteceu, o modelo dos aparelhos e a versão do sistema, e registre o resultado em `.specs/STATE.md`.

## Preparação

- Um iPhone com iOS 14 ou mais novo, com Backup do iCloud ligado.
- Um Android 8 ou mais novo, com o backup do Google ligado (Configurações → Sistema → Backup).
- Instalar a versão de **release**: `flutter run --release -d <aparelho>`.
- Em cada aparelho, importar "Ave Verum Corpus" (Mozart) com as quatro faixas, para a biblioteca ocupar alguns MB.

## Passos

### iPhone

1. Abrir o Cantaê uma vez, fechar e abrir de novo.
2. Ajustes → [seu nome] → iCloud → Gerenciar Armazenamento → Backups → este iPhone.
   - **Esperado:** o Cantaê não aparece na lista de apps do backup, ou aparece com 0 KB / alguns KB, sem os MB da biblioteca.
3. No Cantaê, Perfil → "Privacidade e exclusão" → "Apagar tudo", confirmando as duas etapas. Importar a música de novo. Fechar e abrir o app.
4. Repetir o passo 2.
   - **Esperado:** o mesmo do passo 2; a marca é reaplicada ao abrir, e o banco recriado também fica fora.

### Android

5. Com o Cantaê instalado e a biblioteca com a música, rodar no computador: `adb shell bmgr backupnow com.cantae.cantae`.
   - **Esperado:** a saída diz que o pacote não participa do backup (`Package com.cantae.cantae with result: Backup is not allowed` ou equivalente).

## Limites conhecidos

- Um backup feito por uma versão anterior do app continua na conta do usuário; o Cantaê não apaga backups do sistema.
- No Android 12 ou mais novo, alguns fabricantes ainda copiam os dados na transferência direta de um aparelho para outro; o app não consegue desligar isso.
