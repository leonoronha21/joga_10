import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/application/use_cases/restaurar_sessao.dart';
import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/domain/contracts/usuario_repository_contract.dart';
import 'package:joga_10/model/Usuario.dart';

void main() {
  final cached = Usuario(
    id: 7,
    primeiroNome: 'Cache',
    email: 'cache@example.test',
  );
  final confirmed = Usuario(
    id: 8,
    primeiroNome: 'Servidor',
    email: 'server@example.test',
  );

  test('FirebaseAuth nulo invalida cache local', () async {
    final session = _SessionFake()..atual = cached;
    final useCase = RestaurarSessao(
      sessao: session,
      usuarios: _UsersFake(),
      autenticacaoFirebase: _AuthFake(null),
      perfisFirebase: _ProfileFake(confirmed),
      firebaseAuthority: true,
    );

    expect(await useCase.execute(), isFalse);
    expect(session.atual, isNull);
  });

  test('sessao Firebase usa perfil relido para o UID atual', () async {
    final session = _SessionFake()..atual = cached;
    final profiles = _ProfileFake(confirmed);
    final useCase = RestaurarSessao(
      sessao: session,
      usuarios: _UsersFake(),
      autenticacaoFirebase: _AuthFake('uid-real'),
      perfisFirebase: profiles,
      firebaseAuthority: true,
    );

    expect(await useCase.execute(), isTrue);
    expect(profiles.loadedUid, 'uid-real');
    expect(session.atual, same(confirmed));
  });
}

class _UsersFake extends Fake implements UsuarioRepositoryContract {}

class _AuthFake implements AutenticacaoFirebaseContract {
  @override
  final String? usuarioUid;

  _AuthFake(this.usuarioUid);

  @override
  bool get autenticado => usuarioUid != null;

  @override
  Stream<String?> get mudancasUsuarioUid => Stream.value(usuarioUid);

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() async =>
      const ResultadoIdentidadeFirebase.falha(
        TipoFalhaAutenticacao.indisponivel,
      );

  @override
  Future<void> sair() async {}
}

class _ProfileFake implements PerfilFirebaseContract {
  final Usuario user;
  String? loadedUid;

  _ProfileFake(this.user);

  @override
  Future<Usuario> carregar(String uid) async {
    loadedUid = uid;
    return user;
  }

  @override
  Future<Usuario> sincronizar(IdentidadeFirebase identidade) async => user;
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
