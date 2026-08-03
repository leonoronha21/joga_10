# Arquitetura e dados

## Direção alvo

```text
page/widget
  -> controller/estado de apresentação
    -> application/use_case
      -> domain/contract
        -> adapter Firebase/plugin
          -> serviço externo
```

Implementações concretas devem ser selecionadas em
`lib/core/app_dependencies.dart`. Páginas não devem escolher backend, executar
SQL ou instanciar novos adaptadores. A migração é incremental e ainda existem
páginas/repositórios fora desse desenho.

## Ambientes

| `BackendMode` | Uso | Regra |
| --- | --- | --- |
| `firebase` | padrão e único modo release | projeto configurado no FlutterFire |
| `firebaseEmulator` | desenvolvimento/testes | Auth/Firestore locais; projeto `demo-joga10` |
| `demo` | demonstração histórica debug | dados locais/legado, nunca release |

Release ignora tentativa de selecionar demo/emulator por `dart-define`.

## Coleções Firestore

| Coleção/caminho | Finalidade | Princípio de acesso |
| --- | --- | --- |
| `usuarios/{uid}` | perfil privado | somente proprietário; role/biometria não confiadas ao cliente |
| `usuariosPublicos/{uid}` | dados mínimos de busca/exibição | leitura autenticada; escrita do proprietário |
| `cartoes/{uid}/...` | metadados seguros do cartão | proprietário; sem número completo/CVC |
| `estabelecimentos`, `quadras` | catálogo de locais | leitura conforme rules; mutação restrita |
| `partidas/{id}` | partida, acesso, capacidade e contadores | organizador/participante conforme operação |
| `partidas/{id}/membros/{id}` | escalação e participação | coerência atômica com o pai |
| `amizades/{pairId}` | relação e transições | par determinístico; destinatário responde |
| `postagens/{id}` | feed público/amigos | audiência e autor |
| `postagens/{id}/comentarios/{id}` | comentários | exige acesso ao post pai |
| `goleiros`, `contratacoesGoleiro` | oferta e solicitação | somente envolvidos nos dados privados |
| `clubes`, `clubeJogadores`, `ligas`, `ligaClubes`, `confrontos` | competições | ownership conforme entidade |
| `rateios`, `cobrancas` | divisão de custos | organizador/devedor; cliente não confirma pagamento |

As regras terminam em negação global para caminhos não declarados. Os
índices compostos versionados cobrem amizades, partidas, postagens,
contratações e cobranças usadas pelas consultas atuais.

## Storage

Os caminhos previstos são `perfis/{uid}`, `postagens/{uid}`,
`documentos/{uid}` e `comprovantes/{uid}`. Rules locais validam ownership,
tipo, tamanho e exclusão. O bucket remoto não está provisionado; portanto
`MediaStorageDesabilitado` é a implementação vigente no app.

## Segurança

- UID, role, preço, biometria e pagamento não podem ser confiados ao cliente.
- Firestore/Storage negam por padrão e validam campos mutáveis.
- Mutações devem ser aguardadas e confirmadas por releitura.
- Logs não incluem UID bruto, e-mail, telefone, token ou payload completo.
- Mudança de schema exige compatibilidade, migração idempotente e rollback.
- Testes integrados usam `demo-joga10`, nunca o projeto de produção.

## Dívidas arquiteturais conhecidas

- repositórios híbridos e `FirestoreCompatIds` ainda existem;
- algumas páginas instanciam concretos fora de `AppDependencies`;
- AuthGate/fallback fail-closed estava em correção no último gate;
- contratos feature-first de partidas, amizades e social ainda não estão
  integralmente separados;
- confirmação `PAGO` precisa de backend/Cloud Function confiável.

