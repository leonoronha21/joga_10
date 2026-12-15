import 'package:flutter_test/flutter_test.dart';
import 'package:joga_10/domain/services/buscar_partidas_com_vagas.dart';
import 'package:joga_10/model/Partida.dart';
import 'package:joga_10/model/PartidaMembro.dart';

void main() {
  final agora = DateTime(2026, 12, 15, 19);

  Partida partida({
    int id = 1,
    int minutos = 30,
    String modalidade = ModalidadePartida.futebol,
    String status = PartidaStatus.agendada,
    String visibilidade = VisibilidadePartida.publica,
    List<PartidaMembro> membros = const [],
    String local = 'Arena São José',
  }) =>
      Partida(
        id: id,
        organizadorId: 24,
        dataHora: agora.add(Duration(minutes: minutos)),
        preco: 25,
        modalidade: modalidade,
        formato: modalidade == ModalidadePartida.volei ? '2x2' : '5x5',
        status: status,
        visibilidade: visibilidade,
        membros: membros,
        estabelecimentoNome: local,
        quadraNome: 'Quadra Coberta',
      );

  List<PartidaMembro> jogadores(int time1, int time2) => [
        for (var i = 0; i < time1; i++)
          PartidaMembro(equipe: Equipe.time1, nome: 'A$i'),
        for (var i = 0; i < time2; i++)
          PartidaMembro(equipe: Equipe.time2, nome: 'B$i'),
      ];

  test('disponibilidade considera a lotação de cada time e o limite total', () {
    expect(partida(membros: jogadores(5, 4)).vagasAbertas, 1);
    expect(partida(membros: jogadores(6, 3)).vagasAbertas, 1);
    expect(partida(membros: jogadores(6, 4)).vagasAbertas, 0);
    expect(partida(modalidade: ModalidadePartida.volei).vagasAbertas, 4);
  });

  test('descoberta mostra apenas partidas públicas futuras com vaga', () {
    final maisCedo = partida(id: 2, minutos: 2);
    final maisTarde = partida(id: 3);
    final candidatas = [
      partida(visibilidade: VisibilidadePartida.privada),
      partida(status: PartidaStatus.emAndamento),
      partida(status: PartidaStatus.cancelada),
      partida(minutos: 0),
      partida(minutos: -1),
      partida(membros: jogadores(5, 5)),
      maisTarde,
      maisCedo,
    ];
    expect(buscarPartidasComVagas(candidatas, agora: agora), [
      maisCedo,
      maisTarde,
    ]);
  });

  test('filtra local sem acentos, nome da quadra e modalidade em conjunto', () {
    final futebol = partida();
    final volei = partida(id: 3, modalidade: ModalidadePartida.volei);
    final candidatas = [futebol, volei, partida(local: 'Arena do Sol')];
    expect(
      buscarPartidasComVagas(
        candidatas,
        agora: agora,
        local: ' SAO JOSE ',
        modalidade: ModalidadePartida.volei,
      ),
      [volei],
    );
    expect(
      buscarPartidasComVagas([futebol], agora: agora, local: 'quadra coberta'),
      [futebol],
    );
  });
}
