# Base de Conhecimento do Joga10

Este é o índice documental do produto ativo em `joga_10/joga_10`. A base deve
ser atualizada pelo agente `base_conhecimento` depois de Guardrail e QA e antes
da revisão final do Especialista.

## Estado em 2026-08-03

| Tema | Estado | Evidência principal |
| --- | --- | --- |
| Produto Flutter + Firebase | VIGENTE | `lib/main.dart`, `docs/architecture.md` |
| Migração SOLID/feature-first | PARCIAL | `lib/app`, `application`, `domain/contracts`, adaptadores legados |
| Auth/perfil com confirmação de servidor | PARCIAL | implementado, mas o gate encontrou corrida/navegação a corrigir |
| Rules e Emulator Suite | PARCIAL | 18 cenários passaram; faltam integração real Auth→Flutter e coberturas apontadas pelos gates |
| Storage remoto | BLOQUEADO | bucket não provisionado; capability de upload desabilitada |
| APK release | BLOQUEADO | assinatura release ausente e gates críticos reprovados |
| Java/PostgreSQL/AWS | HISTÓRICO | fora da arquitetura alvo |

Não interprete `flutter analyze`, testes unitários ou build isoladamente como
aprovação de release. O estado final depende de Guardrail, QA e Especialista.

## Conteúdo

- [Projeto e módulos](projeto-e-modulos.md)
- [Arquitetura e dados](arquitetura-e-dados.md)
- [Operação, build e release](operacao-build-release.md)
- [Qualidade e evolução](qualidade-e-evolucao.md)
- [Registro de implementações](registro-implementacoes.md)

## Fontes canônicas

1. `AGENTS.md` e requisitos/critérios aprovados.
2. Código, regras, índices e testes do app ativo.
3. `docs/architecture.md` e `docs/firebase_migration.md`.
4. Relatórios em `docs/equipe-desenvolvimento/`.
5. READMEs, imagens, PDFs, Java, PostgreSQL e AWS históricos.

Quando duas fontes divergirem, documente a divergência e use a fonte de maior
autoridade. Nunca copie segredos, tokens, senhas, PII, documentos ou biometria.

## Como atualizar

Cada implementação deve registrar:

```text
data e objetivo
-> RF/RN/CA e decisões
-> arquivos/componentes
-> caminhos, regras e índices Firebase
-> migração/rollback
-> testes executados e não executados
-> evidência e veredito
-> estado de commit/deploy/release
```

