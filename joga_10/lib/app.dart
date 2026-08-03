import 'dart:async';

import 'package:flutter/material.dart';

import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/pages/home_shell.dart';
import 'package:joga_10/pages/login_page.dart';
import 'package:joga_10/pages/partida_detalhe_page.dart';
import 'package:joga_10/theme/app_colors.dart';
import 'package:joga_10/theme/app_theme.dart';
import 'package:joga_10/widgets/partida_link_redirect.dart';

class JogaApp extends StatefulWidget {
  final AppDependencies dependencies;

  const JogaApp({super.key, required this.dependencies});

  @override
  State<JogaApp> createState() => _JogaAppState();
}

class _JogaAppState extends State<JogaApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<int>? _partidaLinkSub;

  @override
  void initState() {
    super.initState();
    final conviteService = widget.dependencies.convites;
    _partidaLinkSub = conviteService.partidaLinks.listen(_abrirPartidaPorLink);
    conviteService.iniciar();
  }

  @override
  void dispose() {
    _partidaLinkSub?.cancel();
    unawaited(widget.dependencies.convites.dispose());
    widget.dependencies.viaCep.dispose();
    super.dispose();
  }

  Future<void> _abrirPartidaPorLink(int partidaId) async {
    final conviteService = widget.dependencies.convites;
    conviteService.guardarPartidaPendente(partidaId);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final nav = _navigatorKey.currentState;
      if (nav == null) return;

      var autenticado = false;
      try {
        autenticado = widget.dependencies.backend.isFirebase
            ? await widget.dependencies.restaurarSessao.execute()
            : await widget.dependencies.sessao.estaLogado();
      } catch (error) {
        debugPrint(
            'deep_link_session_restore_failed type=${error.runtimeType}');
      }
      if (autenticado) {
        conviteService.consumirPartidaPendente();
        nav.push(
          MaterialPageRoute(
            builder: (_) => PartidaDetalhePage(partidaId: partidaId),
          ),
        );
        return;
      }

      nav.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const AuthGate(),
        ),
        (route) => false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Joga 10',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  final WidgetBuilder? authenticatedBuilder;

  const AuthGate({super.key, this.authenticatedBuilder});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Future<bool>? _futuro;
  String? _uidEmRestauracao;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dependencies = AppDependenciesScope.of(context);
    if (dependencies.backend.isDemo) {
      _futuro ??= dependencies.restaurarSessao.execute();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dependencies = AppDependenciesScope.of(context);
    if (dependencies.backend.isFirebase) {
      return ListenableBuilder(
        listenable: dependencies.firebaseSessionCoordinator,
        builder: (context, _) => StreamBuilder<String?>(
          stream: dependencies.autenticacaoFirebase.mudancasUsuarioUid,
          initialData: dependencies.autenticacaoFirebase.usuarioUid,
          builder: (context, snapshot) {
            final uid = snapshot.data;
            if (uid == null) {
              _uidEmRestauracao = null;
              _futuro = null;
              unawaited(dependencies.sessao.sair());
              return LoginPage(
                redirectPartidaId:
                    dependencies.convites.consumirPartidaPendente(),
              );
            }
            if (dependencies
                .firebaseSessionCoordinator.synchronizingProfile) {
              return _loading();
            }
            if (_uidEmRestauracao != uid) {
              _uidEmRestauracao = uid;
              _futuro = dependencies.restaurarSessao
                  .execute()
                  .timeout(const Duration(seconds: 15));
            }
            return _sessionFuture(dependencies);
          },
        ),
      );
    }
    return _sessionFuture(dependencies);
  }

  Widget _loading() {
    return const Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );
  }

  Widget _sessionFuture(AppDependencies dependencies) {
    return FutureBuilder<bool>(
      future: _futuro!,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _loading();
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.sync_problem_outlined, size: 44),
                    const SizedBox(height: 12),
                    const Text(
                      'Nao foi possivel confirmar sua sessao no servidor.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      key: const Key('auth_gate_retry'),
                      onPressed: () => setState(() {
                        _futuro = dependencies.restaurarSessao
                            .execute()
                            .timeout(const Duration(seconds: 15));
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final partidaPendente = dependencies.convites.consumirPartidaPendente();
        if (snapshot.data == true) {
          final authenticated = widget.authenticatedBuilder?.call(context) ??
              const HomeShell();
          if (partidaPendente != null) {
            return PartidaLinkRedirect(
              partidaId: partidaPendente,
              child: authenticated,
            );
          }
          return authenticated;
        }
        return LoginPage(redirectPartidaId: partidaPendente);
      },
    );
  }
}
