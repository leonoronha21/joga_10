import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/application/use_cases/entrar_com_google.dart';
import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/model/Usuario.dart';

void main() {
  const identity = IdentidadeFirebase(
    uid: 'uid-textual',
    email: 'jogador@example.test',
    nomeExibicao: 'Jogador Teste',
  );
  final user = Usuario(
    id: 42,
    primeiroNome: 'Jogador',
    segundoNome: 'Teste',
    email: 'jogador@example.test',
  );

  test('cancelamento nao sincroniza perfil nem salva sessao', () async {
    final auth = _AuthFake(
      const ResultadoIdentidadeFirebase.falha(
        TipoFalhaAutenticacao.cancelada,
      ),
    );
    final profiles = _ProfileFake(user);
    final session = _SessionFake();
    final useCase = EntrarComGoogle(
      autenticacao: auth,
      perfis: profiles,
      sessao: session,
    );

    final result = await useCase.execute();

    expect(result.falha, TipoFalhaEntradaGoogle.cancelada);
    expect(profiles.syncCount, 0);
    expect(session.atual, isNull);
    expect(auth.signOutCount, 0);
  });

  test('salva sessao somente depois do perfil confirmado', () async {
    final auth = _AuthFake(
      const ResultadoIdentidadeFirebase.sucesso(identity),
    );
    final profiles = _ProfileFake(user);
    final session = _SessionFake();
    final useCase = EntrarComGoogle(
      autenticacao: auth,
      perfis: profiles,
      sessao: session,
    );

    final result = await useCase.execute();

    expect(result.sucesso, isTrue);
    expect(profiles.receivedUid, 'uid-textual');
    expect(session.atual, same(user));
    expect(auth.signOutCount, 0);
  });

  test('permission-denied desfaz auth e nao conserva cache', () async {
    final auth = _AuthFake(
      const ResultadoIdentidadeFirebase.sucesso(identity),
    );
    final profiles = _ProfileFake(
      user,
      failure: const FalhaPerfilFirebase(
        TipoFalhaPerfil.permissaoNegada,
        'mensagem segura',
      ),
    );
    final session = _SessionFake()..atual = user;
    final useCase = EntrarComGoogle(
      autenticacao: auth,
      perfis: profiles,
      sessao: session,
    );

    final result = await useCase.execute();

    expect(result.falha, TipoFalhaEntradaGoogle.permissaoNegada);
    expect(auth.signOutCount, 1);
    expect(session.atual, isNull);
  });

  test('timeout de identidade desfaz qualquer sessao parcial', () async {
    final auth = _PendingAuthFake();
    final session = _SessionFake()..atual = user;
    final useCase = EntrarComGoogle(
      autenticacao: auth,
      perfis: _ProfileFake(user),
      sessao: session,
      timeout: const Duration(milliseconds: 5),
    );

    final result = await useCase.execute();

    expect(result.falha, TipoFalhaEntradaGoogle.timeout);
    expect(auth.signOutCount, 1);
    expect(session.atual, isNull);
  });
}

class _AuthFake implements AutenticacaoFirebaseContract {
  final ResultadoIdentidadeFirebase result;
  int signOutCount = 0;

  _AuthFake(this.result);

  @override
  bool get autenticado => usuarioUid != null;

  @override
  String? get usuarioUid => result.identidade?.uid;

  @override
  Stream<String?> get mudancasUsuarioUid => Stream.value(usuarioUid);

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() async => result;

  @override
  Future<void> sair() async => signOutCount++;
}

class _PendingAuthFake extends _AuthFake {
  _PendingAuthFake()
      : super(
          const ResultadoIdentidadeFirebase.falha(
            TipoFalhaAutenticacao.desconhecida,
          ),
        );

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() =>
      Completer<ResultadoIdentidadeFirebase>().future;
}

class _ProfileFake implements PerfilFirebaseContract {
  final Usuario user;
  final FalhaPerfilFirebase? failure;
  int syncCount = 0;
  String? receivedUid;

  _ProfileFake(this.user, {this.failure});

  @override
  Future<Usuario> carregar(String uid) async => user;

  @override
  Future<Usuario> sincronizar(IdentidadeFirebase identidade) async {
    syncCount++;
    receivedUid = identidade.uid;
    if (failure != null) throw failure!;
    return user;
  }
}

class _SessionFake implements SessaoContract {
  @override
  Usuario? atual;

  @override
  Future<bool> estaLogado() async => atual != null;

  @override
  Future<Usuario?> restaurarLocal() async => atual;

  @override
  Future<void> sair() async => atual = null;

  @override
  Future<void> salvar(Usuario usuario) async => atual = usuario;

  @override
  Future<int?> get usuarioId async => atual?.id;
}
