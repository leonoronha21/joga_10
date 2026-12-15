# Joga10

Aplicativo Flutter para organizar partidas, encontrar locais esportivos, montar
escalações, acompanhar placares e interagir com outros jogadores.

## Produto ativo

O app ativo está em [`joga_10/`](joga_10/) e usa Flutter + Firebase. Firebase
Auth é a autoridade de identidade e o Firestore é o banco alvo. O backend Java,
os scripts PostgreSQL e o acesso SQL direto permanecem apenas como legado e
referência de regras antigas; não são a arquitetura de release.

```text
Flutter UI
  -> application/use_cases
    -> domain/contracts
      -> adapters Firebase
        -> Auth / Firestore / Storage
```

A migração arquitetural é incremental. Consulte a
[arquitetura vigente](joga_10/docs/architecture.md) e a
[Base de Conhecimento](joga_10/docs/base-conhecimento/README.md) antes de
alterar um fluxo.

## Executar

```powershell
cd joga_10
flutter pub get

# Firebase configurado
flutter run

# Firebase Local Emulator Suite, somente debug
flutter run --dart-define=JOGA10_BACKEND=emulator

# Dados locais históricos, somente debug
flutter run --dart-define=JOGA10_BACKEND=demo
```

## Encontrar partida ou completar o time

- **Quero jogar:** abra Partidas, use a aba pública e filtre por modalidade ou
  pelo nome/local. Abra um jogo futuro com vaga, confira horário e local e toque
  em participar. Não é necessário já ter um time.
- **Preciso de jogadores:** abra Partidas e crie uma partida. Escolha
  **Pública** para aparecer na busca; use **Privada** para manter o convite
  restrito. Informe uma data futura e a capacidade. Após salvar, abra o convite
  pelo detalhe da partida e compartilhe pelo canal que preferir.
- A prévia do site não compartilha dados com o app. As operações reais no app
  continuam usando o Firebase Auth e as regras existentes.

### Aceite em ambiente de teste

1. Use `JOGA10_BACKEND=demo` para ver os dois fluxos sem dados reais. Use
   `JOGA10_BACKEND=emulator` para conferir duas contas de teste independentes.
2. Com a conta organizadora, crie uma partida pública futura com vagas.
   Confira o detalhe, a disponibilidade e o convite.
3. Com a outra conta, encontre e entre na partida; confira a vaga decrementada
   e que é possível sair. Partidas privadas, passadas e lotadas não devem
   aparecer no catálogo público.
4. Para release, repita o fluxo em homologação autenticada; não use o Firebase
   de produção como ambiente de teste.

## Verificar

```powershell
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test

cd firebase_tests
npm.cmd test
```

Testes Firebase devem usar exclusivamente o projeto isolado `demo-joga10`.
Nunca use produção como ambiente de teste.

## Release Android

O comando correto, executado na pasta que contém `pubspec.yaml`, é:

```powershell
cd joga_10
flutter build apk --release
```

Uma release exige assinatura própria em `android/key.properties` e um keystore
fora do Git. O projeto bloqueia deliberadamente qualquer fallback para a chave
debug. Veja o [guia de build e release](joga_10/docs/base-conhecimento/operacao-build-release.md).

Gerar um APK não substitui os gates de testes, regras Firebase, QA e segurança.

## Documentação

- [Base de Conhecimento](joga_10/docs/base-conhecimento/README.md)
- [Arquitetura](joga_10/docs/architecture.md)
- [Migração Firebase](joga_10/docs/firebase_migration.md)
- [Evidências da equipe](joga_10/docs/equipe-desenvolvimento/)
- [Configuração Google Maps](joga_10/docs/google_maps_setup.md)
