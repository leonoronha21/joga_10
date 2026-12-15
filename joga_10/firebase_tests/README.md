# Firebase Local Emulator Suite — Joga10

Este harness executa regras reais de Auth, Firestore e Storage apenas no projeto
isolado `demo-joga10`. O prefixo `demo-` faz o Firebase CLI bloquear chamadas a
serviços não emulados; os testes não usam credenciais nem configuração de
produção.

## Execução única

Use Node.js 22 ou superior. Para os emuladores, instale Java 21 ou superior
(Java 25 é recomendado para as próximas versões da CLI).

A CLI do Firebase ainda declara `tar` 7.x. O `overrides` mantém a versão
corrigida para as dependências diretas e transitivas da suíte. Antes de remover
esse override numa atualização da CLI, valide `npm ls tar --all`,
`npm audit --package-lock-only` e `npm test`.
O override de gRPC se restringe ao SDK do Firestore usado por esta suíte.
Os overrides de `glob`, `uuid` e `@opentelemetry/core` cobrem avisos
transitivos cujas versões corrigidas ainda não entram nos intervalos dos
pacotes pais. Mantenha as versões fixas até que os pacotes pais as adotem
e valide a suíte antes de remover os overrides.

No Windows/PowerShell, a partir desta pasta:

```powershell
npm.cmd ci
npm.cmd test
```

Nos demais ambientes, use `npm ci` e `npm test`. O script sobe Auth
(`9099`), Firestore (`8080`) e Storage (`9199`), executa `test/rules.test.mjs` e
encerra os emuladores. A UI local está configurada na porta `4000` para uso
manual com `firebase emulators:start --project demo-joga10`.

Os cenários usam três identidades fixas sem PII: organizador A, participante B
e intruso C. Eles validam allow/deny, persistência e releitura de perfil,
partidas/membership, amizade, feed/comentários, goleiros, rateio/cobrança e
arquivos no Storage.

## Integridade das regras

Após qualquer alteração deliberada nas regras, atualize a versão e os hashes em
`rules-version.json`. Para verificar o manifesto atual:

```powershell
npm.cmd run verify:rules
```

O harness não faz deploy, import/export de dados nem aponta para produção.

## Migração administrativa de partidas V1 → V2

A ferramenta `scripts/migrate-v1-partidas.mjs` calcula `capacidade`,
`membrosCount`, `membrosTime1Count`, `membrosTime2Count` e `schemaVersion: 2`.
Ela detecta equipe inválida, participação duplicada, excesso de capacidade,
schema mais novo e divergências de contadores. Documentos com inconsistência
fatal são ignorados; relatórios exibem apenas hash curto do documento e
contagens, nunca nomes, UIDs, contatos ou tokens.

O modo padrão é somente leitura. Com os emuladores já ativos:

```powershell
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8080'
npm.cmd run migrate:partidas -- --project demo-joga10 --dry-run
```

Para aplicar no Emulator, informe explicitamente `--apply` e um journal de
rollback fora do repositório. O journal é criado antes da primeira escrita e
não pode sobrescrever arquivo existente:

```powershell
$plano = Join-Path $env:TEMP 'joga10-partidas-v1-v2-rollback.json'
npm.cmd run migrate:partidas -- --project demo-joga10 --apply --plan-out $plano
```

Rollback explícito e idempotente:

```powershell
npm.cmd run migrate:partidas -- --project demo-joga10 --rollback $plano
```

O apply usa transação por partida, relê os campos após gravar e pode ser
repetido sem novas alterações. O rollback só restaura os cinco campos
gerenciados e recusa sobrescrever documentos que divergiram do estado gravado.
Proteja o journal como artefato administrativo e não o envie ao repositório.

Projetos com aparência de produção são recusados antes de abrir conexão.
Staging exige simultaneamente um project ID terminado em `staging`, `homolog`,
`sandbox`, `development` ou `dev`, a opção `--allow-staging` e a variável
`JOGA10_ALLOW_STAGING_MIGRATION=YES`. Credenciais devem vir de ADC do ambiente;
nunca grave chaves ou tokens no projeto.
