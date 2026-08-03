import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:joga_10/application/authentication/autenticador_admin_local.dart';
import 'package:joga_10/application/authentication/autenticador_repositorio.dart';
import 'package:joga_10/application/use_cases/autenticar_usuario.dart';
import 'package:joga_10/application/use_cases/cadastrar_usuario.dart';
import 'package:joga_10/application/use_cases/entrar_com_google.dart';
import 'package:joga_10/application/use_cases/participar_da_partida.dart';
import 'package:joga_10/application/use_cases/restaurar_sessao.dart';
import 'package:joga_10/config/build_config.dart';
import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/monetizacao_repository_contract.dart';
import 'package:joga_10/domain/contracts/media_storage_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/pagamento_provider_contract.dart';
import 'package:joga_10/domain/contracts/partida_convite_contract.dart';
import 'package:joga_10/domain/contracts/partida_repository_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/domain/contracts/usuario_repository_contract.dart';
import 'package:joga_10/domain/contracts/via_cep_contract.dart';
import 'package:joga_10/repositories/monetizacao_repository.dart';
import 'package:joga_10/repositories/partida_repository.dart';
import 'package:joga_10/repositories/usuario_repository.dart';
import 'package:joga_10/services/partida_convite_service.dart';
import 'package:joga_10/services/autenticacao_firebase_service.dart';
import 'package:joga_10/services/autenticacao_firebase_desabilitada.dart';
import 'package:joga_10/services/firebase_perfil_repository.dart';
import 'package:joga_10/services/firestore_compat_ids.dart';
import 'package:joga_10/services/media_storage_desabilitado.dart';
import 'package:joga_10/services/pagamento_demo_provider.dart';
import 'package:joga_10/services/pagamento_registro_manual_provider.dart';
import 'package:joga_10/services/perfil_firebase_desabilitado.dart';
import 'package:joga_10/services/sessao.dart';
import 'package:joga_10/services/via_cep_service.dart';

enum FirebaseSessionSyncStatus { idle, synchronizingProfile, profileConfirmed }

class FirebaseSessionCoordinator extends ChangeNotifier {
  FirebaseSessionSyncStatus _status = FirebaseSessionSyncStatus.idle;

  FirebaseSessionSyncStatus get status => _status;
  bool get synchronizingProfile =>
      _status == FirebaseSessionSyncStatus.synchronizingProfile;

  void beginProfileSync() =>
      _setStatus(FirebaseSessionSyncStatus.synchronizingProfile);

  void confirmProfile() =>
      _setStatus(FirebaseSessionSyncStatus.profileConfirmed);

  void failProfileSync() => _setStatus(FirebaseSessionSyncStatus.idle);

  void _setStatus(FirebaseSessionSyncStatus value) {
    if (_status == value) return;
    _status = value;
    notifyListeners();
  }
}

class AppDependencies {
  final BackendConfig backend;
  final FirebaseSessionCoordinator firebaseSessionCoordinator;
  final UsuarioRepositoryContract usuarios;
  final AutenticacaoFirebaseContract autenticacaoFirebase;
  final PerfilFirebaseContract perfisFirebase;
  final PartidaRepositoryContract partidas;
  final MonetizacaoRepositoryContract monetizacao;
  final MediaStorageContract midia;
  final PagamentoProviderContract pagamentos;
  final SessaoContract sessao;
  final PartidaConviteContract convites;
  final ViaCepContract viaCep;
  final AutenticarUsuario autenticarUsuario;
  final EntrarComGoogle entrarComGoogle;
  final CadastrarUsuario cadastrarUsuario;
  final RestaurarSessao restaurarSessao;
  final ParticiparDaPartida participarDaPartida;

  AppDependencies({
    required this.backend,
    required this.firebaseSessionCoordinator,
    required this.usuarios,
    required this.autenticacaoFirebase,
    required this.perfisFirebase,
    required this.partidas,
    required this.monetizacao,
    required this.midia,
    required this.pagamentos,
    required this.sessao,
    required this.convites,
    required this.viaCep,
    required this.autenticarUsuario,
    required this.entrarComGoogle,
    required this.cadastrarUsuario,
    required this.restaurarSessao,
    required this.participarDaPartida,
  }) {
    FirestoreCompatIds.configurar(
      backend: backend,
      usuarioUidProvider: () => autenticacaoFirebase.usuarioUid,
    );
  }

  factory AppDependencies.fromConfig(BackendConfig config) {
    final usuarios = UsuarioRepository();
    final AutenticacaoFirebaseContract autenticacaoFirebase = config.isDemo
        ? const AutenticacaoFirebaseDesabilitada()
        : AutenticacaoFirebaseService();
    final PerfilFirebaseContract perfisFirebase = config.isDemo
        ? const PerfilFirebaseDesabilitado()
        : FirebasePerfilRepository();
    final partidas = PartidaRepository();
    const midia = MediaStorageDesabilitado();
    final PagamentoProviderContract pagamentos = config.isDemo
        ? const PagamentoDemoProvider()
        : const PagamentoRegistroManualProvider();
    final monetizacao = MonetizacaoRepository(pagamentos: pagamentos);
    final sessao = Sessao();
    final convites = PartidaConviteService();

    return AppDependencies(
      backend: config,
      firebaseSessionCoordinator: FirebaseSessionCoordinator(),
      usuarios: usuarios,
      autenticacaoFirebase: autenticacaoFirebase,
      perfisFirebase: perfisFirebase,
      partidas: partidas,
      monetizacao: monetizacao,
      midia: midia,
      pagamentos: pagamentos,
      sessao: sessao,
      convites: convites,
      viaCep: ViaCepService(),
      autenticarUsuario: AutenticarUsuario(
        autenticadores: [
          if (config.isDemo) const AutenticadorAdminLocal(),
          if (config.isDemo) AutenticadorRepositorio(usuarios),
        ],
        sessao: sessao,
      ),
      entrarComGoogle: EntrarComGoogle(
        autenticacao: autenticacaoFirebase,
        perfis: perfisFirebase,
        sessao: sessao,
      ),
      cadastrarUsuario: CadastrarUsuario(
        usuarios: usuarios,
        sessao: sessao,
      ),
      restaurarSessao: RestaurarSessao(
        sessao: sessao,
        usuarios: usuarios,
        autenticacaoFirebase: autenticacaoFirebase,
        perfisFirebase: perfisFirebase,
        firebaseAuthority: config.isFirebase,
      ),
      participarDaPartida: ParticiparDaPartida(
        partidas: partidas,
        sessao: sessao,
      ),
    );
  }

  factory AppDependencies.firebase() =>
      AppDependencies.fromConfig(const BackendConfig.firebase());

  factory AppDependencies.firebaseEmulator({required String host}) =>
      AppDependencies.fromConfig(BackendConfig.firebaseEmulator(host: host));

  factory AppDependencies.demo() =>
      AppDependencies.fromConfig(const BackendConfig.demo());
}

class AppDependenciesScope extends InheritedWidget {
  final AppDependencies dependencies;

  const AppDependenciesScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  static AppDependencies of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppDependenciesScope>();
    assert(scope != null, 'AppDependenciesScope nao encontrado.');
    return scope!.dependencies;
  }

  @override
  bool updateShouldNotify(AppDependenciesScope oldWidget) {
    return dependencies != oldWidget.dependencies;
  }
}
