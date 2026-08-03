class EnderecoViaCep {
  final String cep;
  final String logradouro;
  final String bairro;
  final String cidade;
  final String uf;

  const EnderecoViaCep({
    required this.cep,
    required this.logradouro,
    required this.bairro,
    required this.cidade,
    required this.uf,
  });
}

abstract interface class ViaCepContract {
  Future<EnderecoViaCep?> buscar(String cep);

  void dispose();
}
