# Qualidade e evolução

## Estratégia de testes

| Camada | Objetivo |
| --- | --- |
| Domínio/unitário | regras puras, transições, capacidade, cálculos e erros |
| Application | ordem de chamadas, rollback, timeout, idempotência e confirmação |
| Widget/componente | loading, erro, retry, acessibilidade, lifecycle e navegação |
| Repositório | mapeamento, IDs, payload e releitura |
| Emulator Suite | Auth real, regras reais, ownership, A/B/C/anônimo, concorrência |
| Staging/aparelho | Google Sign-In, SHA, Play Integrity, índices e comportamento do APK |

Mocks e `FakeFirebaseFirestore` aceleram testes, mas não aprovam integração.

## Última evidência consolidada

| Gate/comando | Resultado | Interpretação |
| --- | --- | --- |
| `flutter analyze` | PASS, 0 issues | análise estática limpa no estado testado |
| `flutter test` | PASS, 58/58 | regressão Flutter passou no estado testado |
| rules hash | PASS, v2026.08.03-2 | arquivos locais íntegros |
| Emulator Suite | PASS, 18/18 | rules/migração diretas; cobertura incompleta do app/Auth |
| format global | REPROVADO | QA relatou arquivos fora do formato; precisa repetir após correções |
| Guardrail | REPROVADO | achados bloqueadores/altos abaixo |
| QA | REPROVADO | integração Flutter→Auth/Firestore não executada |

## Achados abertos no último gate

1. `AuthGate` e Login precisavam manter autoridade contínua e eliminar a
   corrida entre `authStateChanges` e sincronização de perfil.
2. A seleção Firebase/demo não pode depender de `currentUser`; ausência de UID
   deve falhar fechada, nunca cair em PostgreSQL/demo.
3. Partidas V2 precisam manter `membrosCount` e contadores por equipe em
   join/leave/adicionar/remover, com rules e testes coerentes.
4. A migração V1→V2 deve recusar documentos que não satisfaçam o schema
   mínimo usado pelas rules.
5. Testes precisam incluir anônimo e Auth Emulator real, além dos contextos
   autenticados sintéticos.
6. Dependências do harness Node apresentaram vulnerabilidades e exigem
   atualização/auditoria.
7. Páginas ainda instanciam concretos; a migração para `AppDependencies` deve
   continuar por fatias.

As correções chegaram a ser iniciadas no worktree, mas o ciclo de agentes foi
interrompido por limite externo antes de novos Guardrail/QA/Especialista. O
estado continua `REPROVADO para release` até repetição completa.

## Roadmap técnico recomendado

1. Fechar AuthGate e backend fail-closed com testes de widget/regressão.
2. Corrigir invariantes V2 e migração; repetir rules e Emulator.
3. Usar Auth Emulator real com clientes Flutter/JS e identidades distintas.
4. Atualizar dependências do harness e zerar vulnerabilidades altas/críticas.
5. Migrar partidas, amizades, social e goleiros para contratos feature-first.
6. Criar staging para Google Sign-In/App Check/índices.
7. Provisionar Storage somente após política de privacidade/retenção.
8. Implementar pagamento confirmado por backend confiável.
9. Repetir Guardrail, QA, Base de Conhecimento e Especialista.

