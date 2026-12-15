import 'package:joga_10/model/Partida.dart';

List<Partida> buscarPartidasComVagas(
  Iterable<Partida> candidatas, {
  required DateTime agora,
  String local = '',
  String? modalidade,
}) {
  final termo = _normalizar(local);
  return candidatas.where((partida) {
    if (!partida.aceitaInscricoesEm(agora)) return false;
    if (modalidade != null && partida.modalidade != modalidade) return false;
    if (termo.isEmpty) return true;
    final lugar = _normalizar(
      '${partida.estabelecimentoNome ?? ''} ${partida.quadraNome ?? ''}',
    );
    return lugar.contains(termo);
  }).toList()
    ..sort((a, b) => a.dataHora.compareTo(b.dataHora));
}

String _normalizar(String texto) {
  var resultado = texto.toLowerCase().trim();
  const grupos = {
    'a': 'áàãâä',
    'e': 'éèêë',
    'i': 'íìîï',
    'o': 'óòõôö',
    'u': 'úùûü',
    'c': 'ç',
  };
  grupos.forEach((letra, variantes) {
    resultado = resultado.replaceAll(RegExp('[$variantes]'), letra);
  });
  return resultado;
}
