import 'dart:async';

import 'package:flutter/foundation.dart';

enum BootstrapStatus { initializing, ready, failed, timedOut }

class BootstrapState {
  final BootstrapStatus status;
  final String? safeMessage;

  const BootstrapState._(this.status, [this.safeMessage]);

  const BootstrapState.initializing() : this._(BootstrapStatus.initializing);
  const BootstrapState.ready() : this._(BootstrapStatus.ready);
  const BootstrapState.failed(String message)
      : this._(BootstrapStatus.failed, message);
  const BootstrapState.timedOut(String message)
      : this._(BootstrapStatus.timedOut, message);
}

abstract interface class AppBootstrapper {
  Future<void> initialize();
}

class BootstrapController extends ChangeNotifier {
  final AppBootstrapper _bootstrapper;
  final Duration timeout;

  BootstrapState _state = const BootstrapState.initializing();
  int _attempt = 0;

  BootstrapController({
    required AppBootstrapper bootstrapper,
    this.timeout = const Duration(seconds: 15),
  }) : _bootstrapper = bootstrapper;

  BootstrapState get state => _state;

  Future<void> start() async {
    final attempt = ++_attempt;
    _setState(const BootstrapState.initializing());
    try {
      await _bootstrapper.initialize().timeout(timeout);
      if (attempt != _attempt) return;
      _setState(const BootstrapState.ready());
    } on TimeoutException {
      if (attempt != _attempt) return;
      _setState(
        const BootstrapState.timedOut(
          'A inicializacao demorou mais que o esperado.',
        ),
      );
    } catch (error, stackTrace) {
      if (attempt != _attempt) return;
      debugPrint(
        'bootstrap_failed type=${error.runtimeType}\n'
        '${StackTrace.fromString(stackTrace.toString().split('\n').take(4).join('\n'))}',
      );
      _setState(
        const BootstrapState.failed(
          'Nao foi possivel iniciar os servicos do Joga10.',
        ),
      );
    }
  }

  Future<void> retry() => start();

  void _setState(BootstrapState value) {
    _state = value;
    notifyListeners();
  }
}
