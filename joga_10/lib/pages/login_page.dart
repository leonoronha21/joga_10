import 'package:flutter/material.dart';

import 'package:joga_10/application/use_cases/entrar_com_google.dart';
import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/pages/cadastro_page.dart';
import 'package:joga_10/pages/esqueci_senha_page.dart';
import 'package:joga_10/theme/app_colors.dart';

class LoginPage extends StatefulWidget {
  final int? redirectPartidaId;

  const LoginPage({super.key, this.redirectPartidaId});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_loading) return;
    if (!AppDependenciesScope.of(context).backend.isDemo) {
      _msg('Entre com Google para acessar o app.');
      return;
    }
    final login = _email.text.trim().toLowerCase();
    final senha = _senha.text;

    if (login.isEmpty || senha.isEmpty) {
      _msg('Preencha usuario e senha.');
      return;
    }

    setState(() => _loading = true);
    try {
      final dependencies = AppDependenciesScope.of(context);
      final usuario =
          await dependencies.autenticarUsuario.execute(login, senha);
      if (!mounted) return;
      if (usuario == null) {
        _msg('Usuario ou senha invalidos.');
        return;
      }
      _concluirLogin();
    } catch (_) {
      _msg('Nao foi possivel conectar ao banco. Verifique a conexao.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _entrarComGoogle() async {
    if (_loading) return;
    final dependencies = AppDependenciesScope.of(context);
    dependencies.firebaseSessionCoordinator.beginProfileSync();
    setState(() => _loading = true);
    try {
      final resultado = await dependencies.entrarComGoogle.execute();
      if (!resultado.sucesso) {
        dependencies.firebaseSessionCoordinator.failProfileSync();
        if (mounted) _msg(_mensagemFalhaGoogle(resultado.falha!));
        return;
      }
      dependencies.firebaseSessionCoordinator.confirmProfile();
      if (!mounted) return;
      _concluirLogin();
    } catch (error) {
      dependencies.firebaseSessionCoordinator.failProfileSync();
      debugPrint('google_login_ui_failed type=${error.runtimeType}');
      if (mounted) _msg('Nao foi possivel concluir a entrada com Google.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _mensagemFalhaGoogle(TipoFalhaEntradaGoogle falha) {
    return switch (falha) {
      TipoFalhaEntradaGoogle.cancelada => 'Entrada com Google cancelada.',
      TipoFalhaEntradaGoogle.permissaoNegada =>
        'Sem permissao para sincronizar o perfil. Nenhuma sessao foi aberta.',
      TipoFalhaEntradaGoogle.timeout =>
        'A entrada expirou. Verifique a conexao e tente novamente.',
      TipoFalhaEntradaGoogle.sincronizacao =>
        'Nao foi possivel confirmar o perfil. Nenhuma sessao foi aberta.',
      TipoFalhaEntradaGoogle.indisponivel =>
        'Login Google ainda nao esta habilitado para este app.',
      TipoFalhaEntradaGoogle.rede => 'Sem conexao para confirmar a entrada.',
      TipoFalhaEntradaGoogle.desconhecida =>
        'Nao foi possivel entrar com Google.',
    };
  }

  void _concluirLogin() {
    final dependencies = AppDependenciesScope.of(context);
    final redirectId = widget.redirectPartidaId;
    if (redirectId != null) {
      dependencies.convites.guardarPartidaPendente(redirectId);
    }

    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  void _msg(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    final redirectId = widget.redirectPartidaId;
    final localAuthEnabled = AppDependenciesScope.of(context).backend.isDemo;
    return Scaffold(
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(gradient: AppColors.heroGradient),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
                child: Column(
                  children: [
                    Image.asset(
                      'lib/assets/img/Joga_transparente.png',
                      height: 110,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.sports_soccer,
                        color: Colors.white,
                        size: 72,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Bora marcar a proxima pelada?',
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Entrar',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    redirectId == null
                        ? 'Acesse sua conta para jogar com a gente.'
                        : 'Entre para acessar a partida #$redirectId.',
                    style: const TextStyle(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 24),
                  if (localAuthEnabled) ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email ou usuario',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _senha,
                      obscureText: _obscure,
                      onSubmitted: (_) => _entrar(),
                      decoration: InputDecoration(
                        labelText: 'Senha',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EsqueciSenhaPage(),
                          ),
                        ),
                        child: const Text('Esqueci minha senha'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: _loading ? null : _entrar,
                      child: _loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Text('ENTRAR'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loading
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CadastroPage(
                                    redirectPartidaId: redirectId,
                                  ),
                                ),
                              ),
                      child: const Text('Criar conta'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _entrarComGoogle,
                    icon: const Icon(Icons.account_circle_outlined),
                    label: const Text('Continuar com Google'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
