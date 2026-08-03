# Arquitetura do Joga10

O produto ativo e o aplicativo Flutter em `joga_10/joga_10`, integrado ao
Firebase. O diretorio `joga10-backend` e os scripts PostgreSQL em `db/` sao
historicos: podem esclarecer regras antigas, mas nao sao dependencias nem
arquitetura alvo do aplicativo.

## Direcao das dependencias

As dependencias apontam para contratos e regras internas:

```text
pages/widgets -> application/use_cases -> domain/contracts + domain/services
                                  ^
                                  |
repositories/services/firebase --+

main -> app/bootstrap -> core/firebase
main -> core/app_dependencies -> implementacoes concretas
```

- `domain/contracts`: interfaces pequenas e modelos de resultado/erro seguros.
- `domain/services`: regras puras, sem Flutter, Firebase ou plugins.
- `application/use_cases`: coordena operacoes, estados e confirmacoes.
- `repositories` e `services`: adaptadores Firebase, plugins e legado isolado.
- `pages`: coleta entrada, apresenta loading/sucesso/erro e chama casos de uso.
- `core/app_dependencies.dart`: unico ponto de composicao concreta.
- `app/bootstrap`: estado de inicializacao e UI de retry testaveis.
- `core/firebase`: inicializacao do SDK, App Check e Emulator Suite.

A migracao e incremental. Arquivos antigos permanecem como adaptadores; novas
superficies nao devem ampliar `FirestoreCompatIds` nem introduzir IDs inteiros.

## Ambientes

`BackendConfig` define tres composicoes explicitas:

| Modo | Ativacao | Persistencia |
| --- | --- | --- |
| `firebase` | padrao; unico modo aceito em release | projeto Firebase configurado |
| `firebaseEmulator` | debug com `JOGA10_BACKEND=emulator` | Auth/Firestore locais, nunca producao |
| `demo` | debug com `JOGA10_BACKEND=demo` | adaptadores locais historicos |

Um `dart-define` nao habilita demo em release. O endereco do emulator e
configuravel; no Android Emulator o padrao e `10.0.2.2`.

## Bootstrap

O processo principal renderiza antes de aguardar rede. `BootstrapController`
publica `initializing`, `ready`, `failed` ou `timedOut`. Falha e timeout exibem
mensagem segura e botao acessivel de nova tentativa; o app funcional e composto
somente em `ready`. No modo emulator, Auth e Firestore sao conectados aos
emuladores antes de qualquer uso. App Check nao aponta para producao nesse modo.

## Autenticacao e sessao

No caminho Firebase, `FirebaseAuth` e a autoridade. SharedPreferences guarda
somente cache de exibicao e nunca abre a Home quando `currentUser` e nulo.

```text
Google identity
  -> FirebaseAuth UID textual
  -> batch usuarios/{uid} + usuariosPublicos/{uid}
  -> releitura Source.server dos dois documentos
  -> cache de sessao
  -> Home
```

Cancelamento nao cria sessao. Falha de permissao, rede, timeout ou perfil
inconsistente impede sucesso e tenta desfazer a autenticacao. Erros Firebase
sao convertidos em tipos seguros para UI; logs contem somente codigo/tipo, sem
email, UID, token ou payload.

O admin local existe apenas quando `BackendConfig.isDemo` em debug. Logout no
caminho Firebase aguarda FirebaseAuth antes de limpar cache e navegar.

## Firestore e mutacoes

- IDs novos sao textuais e derivados da identidade/autogeracao do Firebase.
- Escritas de perfil usam batch e somente viram sucesso apos releitura do
  servidor; operacao offline enfileirada nao e apresentada como confirmada.
- Regras negam por padrao e aplicam ownership; o cliente nao e autoridade para
  role, pagamento ou status sensivel.
- Alteracoes de contrato de dados devem atualizar regras, indices, testes do
  Emulator Suite e estrategia de compatibilidade no mesmo trabalho.
- Pages nao instanciam repositorios ou servicos concretos.

## Midia e dados sensiveis

O bucket remoto nao esta provisionado. A composicao injeta
`MediaStorageDesabilitado`, cuja capability `uploadsHabilitados` e `false`.
Nenhuma tela deve alegar upload/sincronizacao de imagem. Nao se grava imagem em
base64 no Firestore.

Documento de identidade e biometria nao devem ser persistidos sem contrato de
privacidade, retencao e seguranca aprovado. Secrets, tokens, CVC e numero
completo de cartao nunca pertencem ao app, logs ou Firestore.

## Regra para novas funcionalidades

1. Registrar requisito/CA -> regra -> codigo/regra Firebase -> teste/evidencia.
2. Manter regra em `domain/services` ou `application/use_cases`.
3. Implementar integracao por contrato e compor em `AppDependencies`.
4. Tratar loading, sucesso e erro seguro; aguardar toda mutacao.
5. Testar unidade/componentes e, para Firebase, regras reais com pelo menos
   dois usuarios no Emulator Suite antes de release.
