# Handoff de desenvolvimento: bootstrap, Auth, sessao e composicao

Data: 2026-08-03  
Papel: Desenvolvedor A  
Escopo: RF-001, RF-002, RF-003, RF-005, RF-006, RF-011 a RF-015  
Resultado do desenvolvimento de baixo nivel: **APROVADO**

Este veredito cobre implementacao, analise estatica do recorte e testes
unitarios/componentes. O gate integrado Firebase Emulator, Guardrail, QA e
Especialista permanece obrigatorio antes de commit, versao ou APK.

## Escopo e decisoes

- Bootstrap passou a ter estados `initializing`, `ready`, `failed` e
  `timedOut`, mensagem segura e retry acessivel.
- `BackendConfig` possui factories Firebase, emulator e demo. Release sempre
  escolhe Firebase; demo/emulator exigem debug e `dart-define` explicito.
- Identidade Firebase foi separada da sincronizacao de perfil.
- Login somente salva cache/navega apos batch dos dois perfis e releitura
  `Source.server`. Falha tenta logout e limpa cache.
- FirebaseAuth e autoridade no caminho Firebase. Cache local sozinho nao abre
  Home; admin local existe somente no modo demo debug.
- Media Storage permanece desabilitado, pois nao ha bucket remoto.
- Login, Perfil e Dados Cadastrais usam `AppDependenciesScope`/contratos.
  PartidaDetalhe ja estava injetada e nao precisou ser alterada. As demais
  paginas de partidas nao foram tocadas para evitar conflito com o Dev B.
- O legado PostgreSQL e `joga10-backend` foram documentados como historicos.
- As 62 imagens externas foram inventariadas sem alterar os originais.

## Matriz de rastreabilidade

| Requisito/CA | Regra | Codigo | Firebase | Teste/evidencia | Resultado |
| --- | --- | --- | --- | --- | --- |
| RF-001; CA-001/002/003 | Inicializacao termina em ready/erro/timeout e permite retry | `lib/app/bootstrap/*`, `lib/core/firebase/firebase_bootstrapper.dart`, `lib/main.dart` | Usa `DefaultFirebaseOptions`; App Check no Firebase real; Auth/Firestore emulator antes do uso | `bootstrap_controller_test.dart`, `bootstrap_gate_test.dart` | APROVADO, 4 cenarios |
| RF-002; CA-004/007 | Auth real e autoridade; nulo/logout nao abre Home; cancelamento e distinto | `lib/app.dart`, `lib/application/use_cases/restaurar_sessao.dart`, `lib/pages/login_page.dart`, `lib/pages/perfil_page.dart` | UID vem somente de FirebaseAuth | testes `entrar_com_google` e `restaurar_sessao_firebase` | APROVADO, 5 cenarios |
| RF-003; CA-005/006/008 | Mesmo UID nos dois perfis; sucesso so apos batch + releitura | `lib/services/firebase_perfil_repository.dart`, `lib/application/use_cases/entrar_com_google.dart` | `usuarios/{uid}` + `usuariosPublicos/{uid}`, batch e `Source.server` | caso de uso prova ordem/rollback; regras/emulator ficam para gate integrado | APROVADO unitario; integracao pendente |
| RF-005; CA-010/011 | Mutacao aguardada, confirmada e protegida de duplo toque | `entrar_com_google.dart`, `login_page.dart`, `usuario_repository.dart` | batch aguardado; dois docs relidos; offline nao confirma | testes de sucesso/falha; `_loading` bloqueia repeticao | APROVADO no recorte |
| RF-006 | Erros tipados e mensagens/logs sem PII | contratos Auth/perfil, servicos Firebase e pages | `FirebaseException.code` mapeado; email/UID/token nao entram no log | teste nao expoe erro interno do bootstrap | APROVADO |
| RF-011/012; CA-026/027/028 | Integracoes por contratos e concretos apenas na composicao | `lib/core/app_dependencies.dart`, contratos Auth/perfil/ViaCEP, pages tocadas | factories por ambiente; media disabled | `dart analyze` do recorte sem achados | APROVADO |
| RF-013; CA-029 | Entrega incremental com regressao de auth local | adapters antigos preservados | Demo somente debug | `autenticar_usuario_test.dart` junto da nova suite | APROVADO |
| RF-014; CA-031 | Arquitetura ativa e legado explicito | `docs/architecture.md`, `docs/firebase_migration.md` | Firebase alvo; PostgreSQL historico | revisao documental no diff | APROVADO |
| RF-015; CA-030 | Todas as imagens rastreaveis, originais preservados | `manifesto-imagens-externas.md` | N/A | 62 arquivos = 62 linhas = 62 hashes | APROVADO |
| CA-033 | Gates proporcionais e sem release | fontes formatadas, testes focados e analise | Nenhum deploy/produção | comandos abaixo | APROVADO no Dev; gates seguintes pendentes |
| CA-033; hardening Android | Release nunca reutiliza a chave debug e falha claramente sem assinatura valida | `android/app/build.gradle` | N/A | `assembleRelease --dry-run` bloqueado; `assembleDebug --dry-run` aprovado | APROVADO |

## Arquivos desta fatia

### Novos

- `lib/app/bootstrap/bootstrap_controller.dart`
- `lib/app/bootstrap/bootstrap_gate.dart`
- `lib/core/firebase/firebase_bootstrapper.dart`
- `lib/application/use_cases/entrar_com_google.dart`
- `lib/domain/contracts/perfil_firebase_contract.dart`
- `lib/domain/contracts/via_cep_contract.dart`
- `lib/services/autenticacao_firebase_desabilitada.dart`
- `lib/services/firebase_perfil_repository.dart`
- `lib/services/perfil_firebase_desabilitado.dart`
- quatro testes focados em `test/app/` e `test/application/`
- esta matriz e o manifesto de imagens

### Alterados

- `lib/main.dart`, `lib/app.dart`, `lib/config/build_config.dart`
- `lib/core/app_dependencies.dart`
- contratos de autenticacao e usuario
- `restaurar_sessao.dart`
- servicos de autenticacao, sessao de perfil/media e ViaCEP
- `login_page.dart`, `perfil_page.dart`, `dados_cadastrais_page.dart`
- `usuario_repository.dart` (confirmacao por releitura no perfil tocado)
- `android/app/build.gradle` (assinatura release obrigatoria e validada)
- `docs/architecture.md`, `docs/firebase_migration.md`

Arquivos de regras, indices, configuracao Firebase e repositorios de
partida/amizade/postagem/goleiro nao foram editados nesta fatia; alteracoes
visiveis neles pertencem ao trabalho paralelo do Dev B.

## Comandos e resultados

```text
dart format <27 fontes/testes da fatia>
=> Formatted 27 files (0 changed)

flutter test --no-pub test/app/bootstrap_controller_test.dart
  test/app/bootstrap_gate_test.dart
  test/application/entrar_com_google_test.dart
  test/application/restaurar_sessao_firebase_test.dart
  test/application/autenticar_usuario_test.dart
  test/services/via_cep_service_test.dart
=> 15 tests, All tests passed

dart analyze lib/app.dart lib/main.dart lib/core/app_dependencies.dart
  lib/core/firebase/firebase_bootstrapper.dart lib/pages/login_page.dart
  lib/pages/perfil_page.dart lib/pages/dados_cadastrais_page.dart
  lib/repositories/usuario_repository.dart
  lib/services/autenticacao_firebase_service.dart
  lib/services/firebase_perfil_repository.dart
=> No issues found

Inventario read-only PowerShell (Get-FileHash SHA256 + System.Drawing)
=> COUNT=62; manifesto_rows=62; hash_rows=62

android\\gradlew.bat :app:help --no-daemon --stacktrace
=> BUILD SUCCESSFUL; ausencia de key.properties nao bloqueia tarefa neutra

android\\gradlew.bat :app:assembleRelease --dry-run --no-daemon
=> falha esperada antes da execucao: "Assinatura Android release invalida:
   android/key.properties nao foi encontrado"

android\\gradlew.bat :app:assembleDebug --dry-run --no-daemon
=> BUILD SUCCESSFUL; todas as tarefas ficaram SKIPPED; nenhum APK foi gerado
```

Uma primeira execucao dos testes encontrou uso invalido de `const` em
`Semantics`; foi corrigido e toda a suite focada foi repetida com sucesso. Duas
tentativas iniciais de `flutter analyze`/`dart analyze` ficaram bloqueadas por
processos Dart concorrentes sem saida; os processos pertencentes a esta fatia
foram encerrados e a analise isolada posterior terminou verde. A tentativa
final de `flutter analyze --no-pub` global tambem expirou apos 244 s sem emitir
diagnostico; a analise direcionada final, incluindo fontes e testes alterados,
terminou novamente com `No issues found`.

Na correcao final de assinatura Android, a tentativa inicial
`:app:validateSigningRelease` nao foi usada como evidencia porque essa tarefa
nao existe no projeto. A listagem `:app:tasks --all` expirou sob concorrencia.
Os dry-runs de `assembleRelease` e `assembleDebug` validaram respectivamente o
bloqueio seguro e a ausencia de regressao em debug, sem executar empacotamento.

## Riscos e pendencias

- Executar login/sync/logout no Firebase Local Emulator Suite com regras reais,
  App Check conforme ambiente, dois usuarios e ownership negativo.
- Confirmar em aparelho Android os providers Google e Play Integrity; nenhum
  artefato APK foi gerado.
- Fluxos antigos ainda dependem de `FirestoreCompatIds`, singletons e adapters
  PostgreSQL. Nao foram ampliados nesta entrega.
- `UsuarioRepository` ainda e um adapter misto; a fatia tocada usa releitura do
  servidor, mas a separacao feature-first deve continuar incrementalmente.
- Storage/upload continua propositalmente indisponivel ate bucket, privacidade,
  regras e testes serem aprovados.
- Nao houve commit, push, deploy, incremento de versao ou geracao de APK.
- Uma release agora exige `android/key.properties` fora do versionamento, os
  quatro campos (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) e o
  arquivo de keystore existente; sem isso, o Gradle encerra com mensagem clara.

**APROVADO**
