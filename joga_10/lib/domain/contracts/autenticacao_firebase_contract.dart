enum TipoFalhaAutenticacao {
  cancelada,
  permissaoNegada,
  indisponivel,
  timeout,
  rede,
  desconhecida,
}

class IdentidadeFirebase {
  final String uid;
  final String email;
  final String nomeExibicao;
  final String? fotoUrl;

  const IdentidadeFirebase({
    required this.uid,
    required this.email,
    required this.nomeExibicao,
    this.fotoUrl,
  });
}

class ResultadoIdentidadeFirebase {
  final IdentidadeFirebase? identidade;
  final TipoFalhaAutenticacao? falha;

  const ResultadoIdentidadeFirebase.sucesso(this.identidade) : falha = null;
  const ResultadoIdentidadeFirebase.falha(this.falha) : identidade = null;

  bool get sucesso => identidade != null;
}

abstract interface class AutenticacaoFirebaseContract {
  bool get autenticado;
  String? get usuarioUid;
  Stream<String?> get mudancasUsuarioUid;

  Future<ResultadoIdentidadeFirebase> entrarComGoogle();

  Future<void> sair();
}
