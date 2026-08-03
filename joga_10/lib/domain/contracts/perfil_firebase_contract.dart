import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/model/Usuario.dart';

enum TipoFalhaPerfil {
  permissaoNegada,
  timeout,
  rede,
  inconsistente,
  desconhecida
}

class FalhaPerfilFirebase implements Exception {
  final TipoFalhaPerfil tipo;
  final String safeMessage;

  const FalhaPerfilFirebase(this.tipo, this.safeMessage);

  @override
  String toString() => 'FalhaPerfilFirebase(${tipo.name})';
}

abstract interface class PerfilFirebaseContract {
  Future<Usuario> sincronizar(IdentidadeFirebase identidade);

  Future<Usuario> carregar(String uid);
}
