import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/model/Usuario.dart';

class PerfilFirebaseDesabilitado implements PerfilFirebaseContract {
  const PerfilFirebaseDesabilitado();

  Never _unavailable() => throw const FalhaPerfilFirebase(
        TipoFalhaPerfil.desconhecida,
        'Perfil Firebase indisponivel no modo demonstracao.',
      );

  @override
  Future<Usuario> carregar(String uid) async => _unavailable();

  @override
  Future<Usuario> sincronizar(IdentidadeFirebase identidade) async =>
      _unavailable();
}
