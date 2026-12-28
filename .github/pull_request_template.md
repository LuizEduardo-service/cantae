## O que muda

<!-- Telas ou módulos afetados e por quê. -->

## Verificação

<!-- Testes rodados, estados cobertos, temas claro e escuro conferidos. -->

## Checklist de segurança

Marque cada item ou escreva "não se aplica" ao lado. Base: PRD §11 e RNF-SEC.

- [ ] Só o Mestre autenticado emite comando global (iniciar, pausar, loop, metrônomo, troca de Mestre, encerrar sala).
- [ ] Mensagem da sala depois do handshake continua com HMAC-SHA-256, sequência monotônica e rejeição de repetida.
- [ ] Participante não aprovado não recebe sessão, letra nem arquivo; o Visitante não baixa áudio sem liberação.
- [ ] Arquivo recebido ou importado só aparece na biblioteca depois do hash final; falha não deixa arquivo parcial acessível.
- [ ] Nenhum log, histórico ou erro leva letra, áudio, chave, token, código da sala ou IP completo.
- [ ] Dados ficam no armazenamento privado do app e fora do backup do sistema; arquivo novo fora de `Documents` foi conferido.
- [ ] "Apagar tudo" ainda remove o que este PR passou a guardar.
- [ ] SQL só com parâmetros (sem montar consulta com texto do usuário).
- [ ] Nome, letra e título aparecem como texto simples, sem HTML nem markup.
- [ ] Nenhuma primitiva criptográfica própria; só `crypto` e `cryptography`.
- [ ] Dependência nova ou atualizada passou na auditoria do CI e tem motivo descrito acima.
- [ ] IDs novos são UUID do app, sem identificador fixo do aparelho.
