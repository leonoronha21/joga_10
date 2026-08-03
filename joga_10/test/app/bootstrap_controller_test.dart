import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/app/bootstrap/bootstrap_controller.dart';

void main() {
  test('transita de initializing para ready', () async {
    final controller = BootstrapController(
      bootstrapper: _BootstrapperFake(() async {}),
    );

    await controller.start();

    expect(controller.state.status, BootstrapStatus.ready);
  });

  test('falha pode ser recuperada por retry', () async {
    var attempts = 0;
    final controller = BootstrapController(
      bootstrapper: _BootstrapperFake(() async {
        attempts++;
        if (attempts == 1) throw StateError('falha interna');
      }),
    );

    await controller.start();
    expect(controller.state.status, BootstrapStatus.failed);
    expect(controller.state.safeMessage, isNot(contains('falha interna')));

    await controller.retry();
    expect(controller.state.status, BootstrapStatus.ready);
    expect(attempts, 2);
  });

  test('timeout encerra o loading sem aguardar splash infinita', () async {
    final pending = Completer<void>();
    final controller = BootstrapController(
      bootstrapper: _BootstrapperFake(() => pending.future),
      timeout: const Duration(milliseconds: 5),
    );

    await controller.start();

    expect(controller.state.status, BootstrapStatus.timedOut);
  });
}

class _BootstrapperFake implements AppBootstrapper {
  final Future<void> Function() callback;

  const _BootstrapperFake(this.callback);

  @override
  Future<void> initialize() => callback();
}
