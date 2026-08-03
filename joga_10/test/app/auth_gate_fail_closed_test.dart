import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/app.dart';
import 'package:joga_10/application/use_cases/autenticar_usuario.dart';
import 'package:joga_10/application/use_cases/cadastrar_usuario.dart';
import 'package:joga_10/application/use_cases/entrar_com_google.dart';
import 'package:joga_10/application/use_cases/participar_da_partida.dart';
import 'package:joga_10/application/use_cases/restaurar_sessao.dart';
import 'package:joga_10/config/build_config.dart';
import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/media_storage_contract.dart';
import 'package:joga_10/domain/contracts/monetizacao_repository_contract.dart';
import 'package:joga_10/domain/contracts/pagamento_provider_contract.dart';
import 'package:joga_10/domain/contracts/partida_convite_contract.dart';
import 'package:joga_10/domain/contracts/partida_repository_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/domain/contracts/usuario_repository_contract.dart';
import 'package:joga_10/domain/contracts/via_cep_contract.dart';
import 'package:joga_10/model/Partida.dart';
import 'package:joga_10/model/Usuario.dart';
import 'package:joga_10/pages/login_page.dart';

void main() {
  final user = Usuario(
    id: 42,
    primeiroNome: 'Jogador',
    email: 'jogador@example.test',
  );

  testWidgets('login Firebase libera Home somente depois do perfil confirmado',
      (tester) async {
    final auth = _AuthFake();
    final sync = Completer<Usuario>();
    final profiles = _ProfileFake(user, sync: sync);
    final dependencies = _dependencies(
      backend: const BackendConfig.firebase(),
      auth: auth,
      profiles: profiles,
      session: _SessionFake(),
    );

    await tester.pumpWidget(_testApp(dependencies));
    await tester.pump();
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.tap(find.text('Continuar com Google'));
    await tester.pump();

    expect(auth.usuarioUid, 'uid-firebase');
    expect(profiles.syncCount, 1);
    expect(find.text('HOME_CONFIRMADA'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    sync.complete(user);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('HOME_CONFIRMADA'), findsOneWidget);
    expect(profiles.loadCount, 1);
    expect(dependencies.sessao.atual, same(user));
    await auth.dispose();
  });

  testWidgets('perda do UID remove Home e volta ao Login', (tester) async {
    final auth = _AuthFake(initialUid: 'uid-firebase');
    final dependencies = _dependencies(
      backend: const BackendConfig.firebase(),
      auth: auth,
      profiles: _ProfileFake(user),
      session: _SessionFake(),
    );

    await tester.pumpWidget(_testApp(dependencies));
    await tester.pumpAndSettle();
    expect(find.text('HOME_CONFIRMADA'), findsOneWidget);

    auth.emitUid(null);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('HOME_CONFIRMADA'), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(dependencies.sessao.atual, isNull);
    await auth.dispose();
  });

  testWidgets('backend demo ainda restaura sessao local', (tester) async {
    final demoUser = Usuario(
      id: 0,
      primeiroNome: 'Admin',
      email: 'admin',
      role: 'ADMIN',
    );
    final session = _SessionFake()..atual = demoUser;
    final auth = _AuthFake();
    final dependencies = _dependencies(
      backend: const BackendConfig.demo(),
      auth: auth,
      profiles: _ProfileFake(demoUser),
      session: session,
    );

    await tester.pumpWidget(_testApp(dependencies));
    await tester.pumpAndSettle();

    expect(find.text('HOME_CONFIRMADA'), findsOneWidget);
    expect(session.atual, same(demoUser));
    await auth.dispose();
  });
}

Widget _testApp(AppDependencies dependencies) {
  return AppDependenciesScope(
    dependencies: dependencies,
    child: MaterialApp(
      home: AuthGate(
        authenticatedBuilder: (_) => const Text('HOME_CONFIRMADA'),
      ),
    ),
  );
}

AppDependencies _dependencies({
  required BackendConfig backend,
  required _AuthFake auth,
  required _ProfileFake profiles,
  required _SessionFake session,
}) {
  final users = _UsersFake();
  final matches = _MatchesFake();
  final invitations = _InvitationsFake();
  return AppDependencies(
    backend: backend,
    firebaseSessionCoordinator: FirebaseSessionCoordinator(),
    usuarios: users,
    autenticacaoFirebase: auth,
    perfisFirebase: profiles,
    partidas: matches,
    monetizacao: _MonetizationFake(),
    midia: _MediaFake(),
    pagamentos: _PaymentFake(),
    sessao: session,
    convites: invitations,
    viaCep: _ViaCepFake(),
    autenticarUsuario: AutenticarUsuario(
      autenticadores: const [],
      sessao: session,
    ),
    entrarComGoogle: EntrarComGoogle(
      autenticacao: auth,
      perfis: profiles,
      sessao: session,
    ),
    cadastrarUsuario: CadastrarUsuario(usuarios: users, sessao: session),
    restaurarSessao: RestaurarSessao(
      sessao: session,
      usuarios: users,
      autenticacaoFirebase: auth,
      perfisFirebase: profiles,
      firebaseAuthority: backend.isFirebase,
    ),
    participarDaPartida:
        ParticiparDaPartida(partidas: matches, sessao: session),
  );
}

class _AuthFake implements AutenticacaoFirebaseContract {
  final StreamController<String?> _controller =
      StreamController<String?>.broadcast();
  String? _uid;

  _AuthFake({String? initialUid}) : _uid = initialUid;

  @override
  bool get autenticado => _uid != null;

  @override
  String? get usuarioUid => _uid;

  @override
  Stream<String?> get mudancasUsuarioUid => _controller.stream;

  void emitUid(String? value) {
    _uid = value;
    _controller.add(value);
  }

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() async {
    emitUid('uid-firebase');
    return const ResultadoIdentidadeFirebase.sucesso(
      IdentidadeFirebase(
        uid: 'uid-firebase',
        email: 'jogador@example.test',
        nomeExibicao: 'Jogador',
      ),
    );
  }

  @override
  Future<void> sair() async => emitUid(null);

  Future<void> dispose() => _controller.close();
}

class _ProfileFake implements PerfilFirebaseContract {
  final Usuario user;
  final Completer<Usuario>? sync;
  int syncCount = 0;
  int loadCount = 0;

  _ProfileFake(this.user, {this.sync});

  @override
  Future<Usuario> carregar(String uid) async {
    loadCount++;
    return user;
  }

  @override
  Future<Usuario> sincronizar(IdentidadeFirebase identidade) {
    syncCount++;
    return sync?.future ?? Future.value(user);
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

class _InvitationsFake extends Fake implements PartidaConviteContract {
  int? pending;

  @override
  int? consumirPartidaPendente() {
    final value = pending;
    pending = null;
    return value;
  }

  @override
  void guardarPartidaPendente(int partidaId) => pending = partidaId;
}

class _UsersFake extends Fake implements UsuarioRepositoryContract {}
class _MatchesFake extends Fake implements PartidaRepositoryContract {}
class _MonetizationFake extends Fake
    implements MonetizacaoRepositoryContract {}
class _PaymentFake extends Fake implements PagamentoProviderContract {}
class _ViaCepFake extends Fake implements ViaCepContract {}

class _MediaFake implements MediaStorageContract {
  @override
  bool get uploadsHabilitados => false;

  @override
  String get mensagemIndisponivel => 'indisponivel';

  @override
  Future<void> excluir(String id) async {}

  @override
  Future<MidiaArmazenada> enviar({
    required TipoMidia tipo,
    required String proprietarioId,
    required Uint8List bytes,
    required String contentType,
  }) =>
      throw UnsupportedError('indisponivel');
}
