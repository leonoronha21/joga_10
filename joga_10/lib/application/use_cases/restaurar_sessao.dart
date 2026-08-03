import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/domain/contracts/usuario_repository_contract.dart';

class RestaurarSessao {
  final SessaoContract sessao;
  final UsuarioRepositoryContract usuarios;
  final AutenticacaoFirebaseContract? autenticacaoFirebase;
  final PerfilFirebaseContract? perfisFirebase;
  final bool firebaseAuthority;

  const RestaurarSessao({
    required this.sessao,
    required this.usuarios,
    this.autenticacaoFirebase,
    this.perfisFirebase,
    this.firebaseAuthority = false,
  });

  Future<bool> execute() async {
    if (firebaseAuthority) return _restoreFirebase();
    return _restoreDemo();
  }

  Future<bool> _restoreFirebase() async {
    final auth = autenticacaoFirebase;
    final profiles = perfisFirebase;
    if (auth == null || profiles == null) return false;
    final uid = auth.usuarioUid;
    if (uid == null) {
      await sessao.sair();
      return false;
    }

    // SharedPreferences e apenas cache: a sessao so e aceita apos releitura
    // confirmada do perfil pertencente ao UID atual do FirebaseAuth.
    final usuario = await profiles.carregar(uid);
    await sessao.salvar(usuario);
    return true;
  }

  Future<bool> _restoreDemo() async {
    if (!await sessao.estaLogado()) return false;

    final usuarioLocal = await sessao.restaurarLocal();
    try {
      final id = await sessao.usuarioId;
      if (id == null) return false;
      if (id <= 0) return usuarioLocal != null;

      final usuario = await usuarios.buscarPorId(id);
      if (usuario == null) return usuarioLocal != null;

      await sessao.salvar(usuario);
      return true;
    } catch (_) {
      return usuarioLocal != null;
    }
  }
}
