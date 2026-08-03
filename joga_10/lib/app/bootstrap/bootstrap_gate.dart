import 'dart:async';

import 'package:flutter/material.dart';

import 'package:joga_10/app/bootstrap/bootstrap_controller.dart';
import 'package:joga_10/theme/app_colors.dart';

class BootstrapGate extends StatefulWidget {
  final AppBootstrapper bootstrapper;
  final WidgetBuilder readyBuilder;
  final Duration timeout;

  const BootstrapGate({
    super.key,
    required this.bootstrapper,
    required this.readyBuilder,
    this.timeout = const Duration(seconds: 15),
  });

  @override
  State<BootstrapGate> createState() => _BootstrapGateState();
}

class _BootstrapGateState extends State<BootstrapGate> {
  late final BootstrapController _controller;

  @override
  void initState() {
    super.initState();
    _controller = BootstrapController(
      bootstrapper: widget.bootstrapper,
      timeout: widget.timeout,
    )..addListener(_updated);
    unawaited(_controller.start());
  }

  void _updated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_updated)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.state.status == BootstrapStatus.ready) {
      return widget.readyBuilder(context);
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: Center(child: _content()),
        ),
      ),
    );
  }

  Widget _content() {
    final state = _controller.state;
    if (state.status == BootstrapStatus.initializing) {
      return Semantics(
        label: 'Inicializando o Joga10',
        liveRegion: true,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('Iniciando o Joga10...',
                style: TextStyle(color: Colors.white)),
          ],
        ),
      );
    }

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, color: Colors.white, size: 48),
            const SizedBox(height: 16),
            Text(
              state.safeMessage ?? 'Falha ao iniciar.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              key: const Key('bootstrap_retry'),
              onPressed: _controller.retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}
