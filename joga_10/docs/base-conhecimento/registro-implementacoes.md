# Registro de implementações

Este log é cumulativo. Não substitui Git nem a matriz detalhada da tarefa.

## 2026-08-03 — Firebase confiável e primeira fatia SOLID

**Estado:** PARCIAL / REPROVADO PARA RELEASE  
**Objetivo:** corrigir comunicação do APK com Firebase/Firestore e iniciar
arquitetura SOLID/feature-first.

### Implementado no worktree

- bootstrap com `initializing`, `ready`, `failed`, `timedOut` e retry;
- `BackendConfig` para Firebase, Emulator e demo debug;
- separação Google identity → sincronização de perfis → releitura server;
- FirebaseAuth como autoridade pretendida e cache local não autoritativo;
- regras Firestore/Storage deny-default e índices compostos;
- transações/IDs determinísticos para partidas e amizades;
- harness `demo-joga10` e migração V1→V2 com dry-run/rollback;
- Storage desabilitado por capability, pois o bucket remoto não existe;
- assinatura Android release sem fallback debug;
- inventário de 62 imagens e documentação de arquitetura.

### Evidência obtida

- `flutter analyze`: 0 issues;
- `flutter test`: 58/58;
- Emulator/rules/migração: 18/18;
- build release: bloqueio esperado por ausência de `key.properties`;
- nenhum commit, push, deploy, incremento de versão ou APK autorizado.

### Reprovações e pendências

- autoridade contínua do AuthGate/fallback legado;
- corrida Auth→profile sync;
- invariantes dos contadores de partidas V2;
- validação integral da migração;
- cenários anônimos e Auth Emulator real;
- vulnerabilidades do harness Node;
- DI/SOLID incompleto em páginas legadas;
- staging, signing real, SHA/OAuth/App Check e smoke test de release.

### Fontes

- `docs/equipe-desenvolvimento/2026-08-03-bootstrap-auth-solid.md`
- `docs/equipe-desenvolvimento/migracao_partidas_v1_v2_2026-08-03.md`
- `docs/architecture.md`
- `docs/firebase_migration.md`

## Modelo para futuras entradas

```markdown
## AAAA-MM-DD — Título

Estado: VIGENTE | PARCIAL | BLOQUEADO | HISTÓRICO
Objetivo e RF/RN/CA:
Decisões:
Arquivos/componentes:
Firebase (paths/rules/indexes):
Migração/rollback:
Testes executados:
Testes não executados:
Riscos/pendências:
Commit/deploy/release:
Fontes:
```
