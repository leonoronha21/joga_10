import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/model/Partida.dart';
import 'package:joga_10/model/PartidaMembro.dart';
import 'package:joga_10/model/Usuario.dart';
import 'package:joga_10/pages/partidas_page.dart';
import 'package:joga_10/services/local_demo_data.dart';
import 'package:joga_10/services/sessao.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));
  testWidgets('jogador encontra vagas e organizador abre a publicação', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final deps = AppDependencies.demo();
    await Sessao.instance.salvar(
      Usuario(
        id: 0,
        primeiroNome: 'Admin',
        segundoNome: 'Local',
        email: 'admin',
        role: 'ADMIN',
      ),
    );
    await tester.pumpWidget(
      AppDependenciesScope(
        dependencies: deps,
        child: const MaterialApp(home: PartidasPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Encontrar partidas'), findsOneWidget);
    expect(find.text('Arena Joga10 Paulista'), findsOneWidget);
    expect(find.text('5 vagas'), findsOneWidget);

    await tester.tap(find.text('Arena Joga10 Paulista'));
    await tester.pumpAndSettle();
    expect(find.text('Convidar para preencher 5 vagas'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Ibirapuera');
    await tester.pumpAndSettle();
    expect(find.text('Arena Joga10 Paulista'), findsNothing);
    expect(find.text('Centro Esportivo Ibirapuera'), findsOneWidget);

    await tester.tap(find.text('Preciso de jogadores'));
    await tester.pumpAndSettle();
    expect(find.text('Publicar partida'), findsOneWidget);
    expect(find.text('Pública'), findsOneWidget);
    expect(find.text('Privada'), findsOneWidget);
    final organizadorJoga = find.widgetWithText(
      SwitchListTile,
      'Também vou jogar',
    );
    await tester.scrollUntilVisible(
      organizadorJoga,
      350,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.widget<SwitchListTile>(organizadorJoga).value, isTrue);
    await tester.tap(organizadorJoga);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(organizadorJoga).value, isFalse);
  });

  testWidgets('jogador sozinho confirma uma vaga numa partida existente',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final deps = AppDependencies.demo();
    await Sessao.instance.salvar(
      Usuario(
        id: 0,
        primeiroNome: 'Admin',
        segundoNome: 'Local',
        email: 'admin',
        role: 'ADMIN',
      ),
    );
    final demo = LocalDemoData.instance;
    final id = demo.novoId();
    demo.partidas.add(
      Partida(
        id: id,
        organizadorId: -11,
        organizadorNome: 'Bruno Silva',
        estabelecimentoNome: 'Quadra Teste Jogo Aberto',
        dataHora: DateTime.now().add(const Duration(hours: 2)),
        status: PartidaStatus.agendada,
        preco: 0,
        membros: [PartidaMembro(nome: 'Bruno', equipe: Equipe.time1)],
      ),
    );
    addTearDown(() => demo.partidas.removeWhere((partida) => partida.id == id));

    await tester.pumpWidget(
      AppDependenciesScope(
        dependencies: deps,
        child: const MaterialApp(
          home: PartidasPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quadra Teste Jogo Aberto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar nesta partida'));
    await tester.pumpAndSettle();

    final atual = demo.buscarPartida(id)!;
    expect(atual.membros, hasLength(2));
    expect(atual.membroDoUsuario(0)?.equipe, Equipe.time2);
    expect(find.text('Entrar nesta partida'), findsNothing);
  });
}
