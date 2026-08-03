# Migracao para Firebase

Projeto configurado no aplicativo: `joga10-ec65f`.

## Estado confiavel

- Flutter/Firebase e o produto ativo.
- Firebase Core, Authentication, Firestore e App Check possuem bootstrap no
  cliente.
- Release usa somente a composicao Firebase; demo e emulator sao opcoes de
  debug explicitas.
- FirebaseAuth e autoridade de sessao no caminho Firebase.
- Perfil privado `usuarios/{uid}` e perfil de busca
  `usuariosPublicos/{uid}` sao gravados em batch e relidos do servidor antes
  do login ser concluido.
- O bucket Cloud Storage remoto nao esta disponivel. Uploads permanecem
  desabilitados por configuracao e nao ha provisionamento/deploy nesta entrega.
- `FirestoreCompatIds` ainda adapta modelos antigos com `int`; e divida de
  migracao, nao padrao para superficies novas.

Nao se deve inferir que um fluxo esta integrado apenas porque ha codigo de
cliente. A aprovacao de cada mutacao exige regras reais, identidades distintas,
releitura e evidencias no Firebase Local Emulator Suite.

## Modos de execucao

```powershell
# Firebase configurado (padrao)
flutter run

# Emulator Suite; Android Emulator usa 10.0.2.2 por padrao
flutter run --dart-define=JOGA10_BACKEND=emulator

# Demo local historica, somente debug
flutter run --dart-define=JOGA10_BACKEND=demo
```

Hosts/portas opcionais: `FIREBASE_EMULATOR_HOST`,
`FIREBASE_AUTH_EMULATOR_PORT` e `FIRESTORE_EMULATOR_PORT`. Mesmo que
`JOGA10_BACKEND=demo` seja informado, uma build release escolhe Firebase.

## Contrato de autenticacao/perfil

1. O provedor retorna cancelamento ou uma identidade com UID textual.
2. O cliente autenticado escreve somente os campos permitidos do proprio UID.
3. `usuarios/{uid}` e `usuariosPublicos/{uid}` sao escritos no mesmo batch.
4. Ambos sao relidos com `Source.server`.
5. A sessao local e salva e a Home abre apenas depois da confirmacao.
6. Permission denied, timeout, indisponibilidade ou divergencia nao viram
   sucesso; a UI informa uma categoria segura e permite nova tentativa.

O cliente nao atribui role privilegiada. Email/endereco permanecem no perfil
privado; o documento publico contem somente dados necessarios a busca/exibicao.

## Storage

O estado atual e **indisponivel por capability**. `AppDependencies` injeta
`MediaStorageDesabilitado` em todos os modos. Ativar upload no futuro requer,
em uma entrega propria:

1. provisionar o bucket fora do app;
2. validar tipo, tamanho e caminho por UID;
3. manter Firestore apenas com URL/metadados minimos;
4. testar allow/deny e ownership no Storage Emulator com dois usuarios;
5. revisar privacidade de foto, documento e biometria;
6. habilitar uma implementacao concreta somente depois dos gates.

## Legado e proximas migracoes

`joga10-backend`, `db/` e acesso PostgreSQL direto sao historicos. O modo demo
os conserva apenas para desenvolvimento local explicito; eles nao devem ser
reativados em release. A sequencia recomendada e:

1. trocar IDs inteiros restantes por strings no dominio/deep links;
2. remover `FirestoreCompatIds` por fluxo, com testes de regressao;
3. mover repositorios antigos para adaptadores feature-first;
4. provar cada escrita no Emulator Suite com regras e indices versionados;
5. integrar pagamentos somente por backend/webhooks, nunca por segredo no app.

Nenhum teste desta aplicacao deve apontar para producao.
