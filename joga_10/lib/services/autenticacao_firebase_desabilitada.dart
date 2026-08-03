import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';

class AutenticacaoFirebaseDesabilitada implements AutenticacaoFirebaseContract {
  const AutenticacaoFirebaseDesabilitada();

  @override
  bool get autenticado => false;

  @override
  String? get usuarioUid => null;

  @override
  Stream<String?> get mudancasUsuarioUid => Stream<String?>.value(null);

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() async =>
      const ResultadoIdentidadeFirebase.falha(
        TipoFalhaAutenticacao.indisponivel,
      );

  @override
  Future<void> sair() async {}
}
