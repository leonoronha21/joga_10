import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/app/bootstrap/bootstrap_controller.dart';
import 'package:joga_10/app/bootstrap/bootstrap_gate.dart';

void main() {
  testWidgets('exibe erro seguro e permite retry acessivel', (tester) async {
    var attempts = 0;
    final bootstrapper = _BootstrapperFake(() async {
      attempts++;
      if (attempts == 1) throw StateError('segredo-interno');
    });

    await tester.pumpWidget(
      BootstrapGate(
        bootstrapper: bootstrapper,
        readyBuilder: (_) => const MaterialApp(home: Text('Aplicativo pronto')),
      ),
    );
    await tester.pump();

    expect(find.text('Nao foi possivel iniciar os servicos do Joga10.'),
        findsOneWidget);
    expect(find.text('segredo-interno'), findsNothing);

    await tester.tap(find.byKey(const Key('bootstrap_retry')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Aplicativo pronto'), findsOneWidget);
    expect(attempts, 2);
  });
}

class _BootstrapperFake implements AppBootstrapper {
  final Future<void> Function() callback;

  const _BootstrapperFake(this.callback);

  @override
  Future<void> initialize() => callback();
}
