# Quality & Release Specification

## Problem Statement

A Fase 6 do PRD (`docs/prd-cantae-refatorado.md` §14) ainda tem quatro itens abertos que não dependem de aparelho: checklist de segurança por PR, build Android e iOS a cada PR, golden tests de tema e naipes, e testes de autoridade, privacidade e importação. A auditoria do código contra o §11 e os RNF-SEC achou uma lacuna real: o backup do sistema copia o banco e a biblioteca para o Google Drive (Android, `allowBackup` ausente = ligado) e para o iCloud (iOS, pasta Documents) sem o Cantaê pedir, contra "tudo é local" e "backup só executa em destino aprovado".

## Goals

- [ ] O backup do sistema deixa de copiar os dados do Cantaê no Android e no iOS.
- [ ] Todo PR abre com o checklist de segurança do §11.
- [ ] O CI compila Android e iOS em todo PR.
- [ ] Golden tests travam as cores dos temas e dos naipes.

## Out of Scope

| Feature | Reason |
| --- | --- |
| Testes em aparelho, build assinado e publicação na loja | Sem aparelho; seguem nos roteiros `docs/device-test-*.md`. |
| Impedir a transferência direta entre aparelhos no Android 12+ | A documentação do Android diz que alguns fabricantes não deixam o app desligar; `allowBackup=false` desliga a nuvem. |
| Backup próprio do app (RF de backup local) | Não tem tela implementada; é feature própria. |
| Keystore/Keychain (RNF-SEC-07) | O app não grava segredo de longo prazo: as chaves de sessão vivem só na memória. Volta a valer quando houver segredo persistido. |
| Goldens com a fonte Geist | Decisão do usuário: fonte de teste. |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --- | --- | --- | --- |
| iOS no build do CI | Job Android (APK debug, Ubuntu) e job iOS (`--no-codesign`, macOS) em paralelo | Repositório público, runner de macOS gratuito; pega quebra nativa nos dois | y (2026-12-28) |
| Fonte dos goldens | Fonte de teste do Flutter (glifos quadrados) | Idêntica no Windows e no Linux; confere cor, forma e layout | y (2026-12-28) |
| Goldens fora do Linux (achado no CI do PR #20: formas ~1 px deslocadas, até 228/255 por canal) | Goldens gerados e comparados só no Linux: `scripts/goldens/update_goldens.sh` roda o Flutter do CI num contêiner Ubuntu 24.04; fora do Linux os testes são pulados | Tolerância não serve: a troca de cor de um naipe muda menos que o deslocamento | y (2026-12-28) |
| Backup do sistema | Desligado nos dois: Android `allowBackup="false"`; iOS marca a pasta Documents e seus itens com `isExcludedFromBackup` a cada abertura do app | PRD §11.2 e critério "backup só em destino aprovado" | y (2026-12-28) |
| Como testar o iOS sem Mac | O job iOS do CI compila o Swift; um teste Dart lê o `AppDelegate.swift` e falha se a marca sumir; o comportamento entra no roteiro de aparelho | Sem Mac nem iPhone; a Apple diz que a marca é orientação ao sistema, não garantia | n |
| Onde fica o checklist de segurança | `.github/pull_request_template.md`, em pt-BR, com os itens do §11 e dos RNF-SEC que um PR pode quebrar | GitHub preenche a descrição do PR com ele | n |
| O que os goldens cobrem | Os quatro naipes e as divisões do `VoicePartBadge` em todas as variantes, e os botões, banners e status do tema, cada um no tema claro e no escuro | São os componentes cujas cores vêm direto dos tokens | n |
| Testes de autoridade, privacidade e importação | Já existem das features anteriores; a validação confere cada um com `arquivo:linha` e cria teste só para o que faltar | Não duplicar cobertura | n |

**Open questions:** none - all resolved or logged above (required before the spec is confirmed).

---

## User Stories

### P1: Dados ficam no aparelho ⭐ MVP

**User Story**: Como regente, quero que o repertório e o histórico do coral não saiam do celular sem eu pedir, para confiar que tudo é local.

**Acceptance Criteria**:

1. WHEN o app Android é construído THEN o manifesto SHALL declarar `android:allowBackup="false"` no `<application>`. (QR-01)
2. WHEN o app iOS abre THEN o `AppDelegate` SHALL marcar a pasta Documents e cada item dentro dela com `isExcludedFromBackup = true`. (QR-02)
3. WHEN a marca do iOS ou o `allowBackup="false"` for removido do código THEN um teste SHALL falhar. (QR-03)
4. WHEN alguém roda o roteiro de aparelho do iOS THEN ele SHALL ter o passo que confere, em Ajustes > iCloud > Backup, que o Cantaê não entra no backup. (QR-04)

### P1: Checklist de segurança por PR ⭐ MVP

**User Story**: Como mantenedor, quero que todo PR traga o checklist de segurança, para que nenhuma mudança quebre o modelo de segurança sem alguém olhar.

**Acceptance Criteria**:

1. WHEN alguém abre um PR THEN a descrição SHALL vir com o checklist de segurança em pt-BR: autoridade do mestre, HMAC e replay, arquivo validado por hash, nada sensível em log, dados só no sandbox e fora do backup do sistema, SQL parametrizado, texto do usuário como texto simples, sem criptografia própria, dependência nova auditada. (QR-05)

### P1: Build nos dois sistemas ⭐ MVP

**User Story**: Como mantenedor, quero que o CI compile Android e iOS em todo PR, para ver quebra de configuração nativa antes do merge.

**Acceptance Criteria**:

1. WHEN um PR é aberto ou atualizado THEN o CI SHALL compilar o APK Android de debug e falhar se o build falhar. (QR-06)
2. WHEN um PR é aberto ou atualizado THEN o CI SHALL compilar o app iOS sem assinatura e falhar se o build falhar. (QR-07)

### P2: Goldens de tema e naipes

**User Story**: Como mantenedor, quero que uma mudança de cor em token ou naipe apareça como diferença de imagem, para não trocar cor sem querer.

**Acceptance Criteria**:

1. WHEN os testes rodam THEN os goldens dos quatro naipes e das divisões, em todas as variantes do `VoicePartBadge`, SHALL bater nos temas claro e escuro. (QR-08)
2. WHEN os testes rodam THEN os goldens dos botões, banners e status do tema SHALL bater nos temas claro e escuro. (QR-09)
3. WHEN os goldens rodam no Linux (CI ou `scripts/goldens/update_goldens.sh --check`) THEN SHALL bater com as imagens versionadas, geradas no Linux pelo script; fora do Linux SHALL ser pulados. (QR-10)

---

## Edge Cases

- WHEN o usuário apaga todos os dados e o app recria o banco THEN a próxima abertura SHALL marcar o arquivo novo no iOS (a marca é reaplicada a cada abertura).
- WHEN o app é atualizado sobre uma instalação com backup já feito THEN o backup antigo continua na conta do usuário; o app não apaga backup do sistema (registrado no roteiro de aparelho).

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| --- | --- | --- | --- |
| QR-01 | P1: Dados ficam no aparelho | Execute | Implemented |
| QR-02 | P1: Dados ficam no aparelho | Execute | Implemented |
| QR-03 | P1: Dados ficam no aparelho | Execute | Implemented |
| QR-04 | P1: Dados ficam no aparelho | Execute | Implemented |
| QR-05 | P1: Checklist de segurança por PR | Execute | Implemented |
| QR-06 | P1: Build nos dois sistemas | Execute | Pending |
| QR-07 | P1: Build nos dois sistemas | Execute | Pending |
| QR-08 | P2: Goldens de tema e naipes | Execute | Implemented |
| QR-09 | P2: Goldens de tema e naipes | Execute | Implemented |
| QR-10 | P2: Goldens de tema e naipes | Execute | Pending |

**Coverage:** 10 total, 10 mapped to tasks, 0 unmapped

---

## Success Criteria

- [ ] Nenhum dado do Cantaê vai para o backup do sistema por padrão.
- [ ] CI verde com os jobs de build Android e iOS e com os goldens.
