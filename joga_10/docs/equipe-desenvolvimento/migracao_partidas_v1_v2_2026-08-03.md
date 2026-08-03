# Migração administrativa de partidas V1 → V2

Data: 2026-08-03  
Papel: Desenvolvedor B  
Veredito: **APROVADO para Guardrail e QA**

## Escopo e decisão

Foi criada uma ferramenta administrativa idempotente para completar partidas
legadas com os campos `capacidade`, `membrosCount`, `membrosTime1Count`,
`membrosTime2Count` e `schemaVersion: 2`.

O dry-run é o modo padrão. Apply e rollback são bloqueados para IDs com aparência
de produção. Em projeto `demo-*`, a ferramenta exige
`FIRESTORE_EMULATOR_HOST`; staging exige project ID explicitamente não produtivo,
flag e variável de confirmação. A ferramenta não contém credenciais e usa ADC
somente quando staging é autorizado externamente.

O journal de rollback é criado fora do repositório, antes da primeira escrita,
e nunca sobrescreve arquivo existente. Ele contém apenas ID técnico do documento
e os cinco campos gerenciados; relatórios exibem hash curto e contagens, sem
nomes, UIDs, contatos, tokens ou outros dados pessoais.

## Matriz de rastreabilidade

| Requisito/CA | Regra/decisão | Código/regra | Teste/evidência | Resultado |
|---|---|---|---|---|
| RF-005 / CA-008 | Apply transacional, releitura e repetição idempotente | `partida-migration-lib.mjs` | dry-run → apply → reread → segundo apply | PASS |
| RN-006 / RN-007 / CA-011/012 | Contagem real da subcoleção; capacidade por modalidade/formato | `analyzeMatch`, `capacityFor` | membros 1+1, total 2, capacidade 10 | PASS |
| Compatibilidade V1/V2 | V1 sem schema continua atualizável; V2 exige contadores por equipe | `firestore.rules` v2026.08.03-2 | update V1 permitido; V2 permitido | PASS |
| Segurança de schema | Cliente não pode rebaixar `schemaVersion` | `organizerUpdatesMatch` mantém schema imutável | update V2→V1 negado | PASS |
| Duplicidade/inconsistência | Duplicidade de usuário, equipe inválida, excesso e schema futuro bloqueiam apply | `analyzeMatch` | partida duplicada ignorada | PASS |
| Dry-run seguro | Padrão somente leitura | `migrate-v1-partidas.mjs` | estado antes/depois idêntico | PASS |
| Rollback | Restaura somente campos gerenciados; conflito não sobrescreve | `rollbackPartidas` | rollback + segundo rollback | PASS |
| CA-032 | Execução no projeto isolado `demo-joga10` | runner Emulator Suite | Auth/Firestore/Storage/UI reais | PASS |
| Segurança de ambiente | Produção recusada antes da conexão | `safeTarget` | CLI com ID produtivo | PASS |

## Arquivos

- `joga_10/joga_10/firestore.rules` — ajuste mínimo e indispensável de
  compatibilidade/imutabilidade do schema.
- `joga_10/joga_10/firebase_tests/rules-version.json` — versão e SHA-256.
- `joga_10/joga_10/firebase_tests/scripts/partida-migration-lib.mjs`.
- `joga_10/joga_10/firebase_tests/scripts/migrate-v1-partidas.mjs`.
- `joga_10/joga_10/firebase_tests/scripts/run-emulator-tests.mjs`.
- `joga_10/joga_10/firebase_tests/test/partida-migration.test.mjs`.
- `joga_10/joga_10/firebase_tests/test/rules.test.mjs`.
- `joga_10/joga_10/firebase_tests/package.json` e `package-lock.json`.
- `joga_10/joga_10/firebase_tests/README.md`.

## Comandos e evidências

Executados em `joga_10/joga_10/firebase_tests`:

```powershell
npm.cmd run verify:rules
node --check scripts\partida-migration-lib.mjs
node --check scripts\migrate-v1-partidas.mjs
node --check scripts\run-emulator-tests.mjs
node --check test\partida-migration.test.mjs
npm.cmd test
```

Resultados:

- Hash de rules v2026.08.03-2: PASS.
- Sintaxe Node dos scripts e teste: PASS.
- Emulator Suite: 18 testes, 18 aprovados, 0 falhas, 0 ignorados.
- Teste de migração comprovou dry-run sem escrita, apply, releitura,
  idempotência, detecção de duplicidade, rollback e rollback repetido.
- A suíte anterior de rules/Storage permaneceu verde.
- Nenhum deploy, commit, push, geração de APK ou acesso à produção.

## Plano de aplicação e rollback

1. Executar dry-run e revisar documentos ignorados/avisos.
2. Corrigir inconsistências fatais antes do apply; a ferramenta não tenta
   adivinhar equipe ou remover duplicidades.
3. Gerar journal fora do repositório e executar apply explícito.
4. Confirmar relatório, releitura e segundo dry-run sem alterações.
5. Em necessidade de reversão, executar `--rollback <journal>` no mesmo projeto.
6. Se um documento divergir do estado pós-migração, o rollback registra conflito
   e não sobrescreve a mudança concorrente.

## Riscos restantes

- Staging não foi acessado; somente Emulator foi testado.
- Documentos sinalizados com inconsistência fatal continuam V1 até correção
  administrativa deliberada.
- O runner encerra a árvore dos emuladores no Windows; o Firebase CLI registra
  mensagem de saída forçada do Java após o TAP, mas o comando retorna zero e as
  portas são liberadas.
- Apply/rollback real depende de autorização operacional e revisão de Guardrail;
  não foi executado fora do Emulator.
