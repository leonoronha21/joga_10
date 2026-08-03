# Operação, build e release

## Diretório correto

Todos os comandos Flutter devem ser executados na pasta que contém
`pubspec.yaml`:

```powershell
cd C:\Users\leonardo.a\Documents\Joga10_MVP\Joga10_MVP\joga_10\joga_10
flutter pub get
```

`flutter build apl -release` possui dois erros: `apl` não é um alvo e
`-release` é interpretado como opção curta `-r`. O comando válido é:

```powershell
flutter build apk --release
```

## Assinatura Android

O build release é fail-closed. `android/app/build.gradle` exige:

- `android/key.properties` fora do Git;
- `storeFile`, `storePassword`, `keyAlias` e `keyPassword` preenchidos;
- arquivo de keystore existente;
- nenhuma reutilização de `signingConfigs.debug`.

Para criar uma nova chave de upload, defina antes a política de guarda e
backup. O comando solicita senhas interativamente:

```powershell
keytool -genkeypair -v `
  -keystore android/app/upload-keystore.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Crie localmente `android/key.properties`:

```properties
storePassword=<senha-do-keystore>
keyPassword=<senha-da-chave>
keyAlias=upload
storeFile=upload-keystore.jks
```

Os dois arquivos já estão cobertos por `.gitignore`. Nunca envie senhas ou o
keystore ao chat, logs, commit ou documentação. Guarde backup seguro; perder a
chave pode impedir atualizações fora de fluxos de recuperação da loja.

Obtenha SHA-1 e SHA-256 sem revelar a senha:

```powershell
keytool -list -v -keystore android/app/upload-keystore.jks -alias upload
```

Antes de distribuir, registre os fingerprints da chave correta no app Android
do Firebase/Google OAuth e valide Google Sign-In e App Check/Play Integrity em
staging. A chave debug registrada não prova a release real.

## Outras configurações

- Google Maps: `maps.apiKey` em `android/local.properties` ou variável
  `MAPS_API_KEY`; não versionar a credencial.
- Firebase: `google-services.json`/`firebase_options.dart` precisam apontar para
  o app `br.com.joga10.app` no projeto esperado.
- `.firebaserc` usa `demo-joga10` como padrão de segurança para emuladores.
  Qualquer deploy real exige projeto explícito, gate aprovado e autorização.

## Gates antes de APK/release

```powershell
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test

cd firebase_tests
npm.cmd run verify:rules
npm.cmd test
```

Além dos comandos, são obrigatórios:

1. Guardrail aprovado sem achado alto/bloqueador.
2. QA aprovado com Auth/Firestore/Storage Emulator conforme o fluxo.
3. Migração/rollback validados para mudança de schema.
4. Especialista emitindo `PRONTO_PARA_COMMIT`.
5. Chave release, SHA/OAuth/App Check e smoke test em ambiente seguro.

No estado documentado em 2026-08-03, esses gates não estão concluídos e o
keystore não existe. Portanto, a falha de build observada é esperada e uma APK
release não deve ser produzida ainda.

## Deploy e rollback

Regras, índices e migrações devem ser aplicados em ordem planejada, primeiro
em ambiente não produtivo. Registre hash/versionamento das rules, dry-run,
journal de migração e comando de rollback. Nunca use o projeto padrão do CLI
para inferir produção.

