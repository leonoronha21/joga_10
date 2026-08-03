import 'package:flutter/material.dart';

import 'package:joga_10/app.dart';
import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/model/Usuario.dart';
import 'package:joga_10/pages/assinatura_page.dart';
import 'package:joga_10/pages/cartoes_page.dart';
import 'package:joga_10/pages/dados_cadastrais_page.dart';
import 'package:joga_10/pages/verificacao_identidade_page.dart';
import 'package:joga_10/pages/goleiro_perfil_page.dart';
import 'package:joga_10/pages/goleiros_page.dart';
import 'package:joga_10/pages/minha_jornada_page.dart';
import 'package:joga_10/pages/privacidade_page.dart';
import 'package:joga_10/pages/sobre_page.dart';
import 'package:joga_10/theme/app_colors.dart';
import 'package:joga_10/widgets/common.dart';

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  late AppDependencies _dependencies;
  bool _dependenciesReady = false;
  Usuario? get _usuario => _dependencies.sessao.atual;
  String? _fotoUrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_dependenciesReady) return;
    _dependencies = AppDependenciesScope.of(context);
    _dependenciesReady = true;
    _carregarFoto();
  }

  Future<void> _carregarFoto() async {
    final id = _usuario?.id;
    if (id == null) return;
    try {
      final url = await _dependencies.usuarios.buscarFotoUrl(id);
      if (mounted) setState(() => _fotoUrl = url);
    } catch (error) {
      debugPrint('profile_photo_read_failed type=${error.runtimeType}');
    }
  }

  Future<void> _alterarFoto() async {
    final id = _usuario?.id;
    if (id == null) return;
    final midia = AppDependenciesScope.of(context).midia;
    if (!midia.uploadsHabilitados) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(midia.mensagemIndisponivel)),
      );
      return;
    }
    final mudou = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VerificacaoIdentidadePage(
          usuarioId: id,
          midia: midia,
        ),
      ),
    );
    if (mudou == true) _carregarFoto();
  }

  Future<void> _sair() async {
    final dependencies = _dependencies;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sair'),
        content: const Text('Deseja encerrar a sessão?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (dependencies.backend.isFirebase) {
        await dependencies.autenticacaoFirebase.sair();
      }
      await dependencies.sessao.sair();
    } catch (error) {
      debugPrint('logout_failed type=${error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nao foi possivel encerrar a sessao.')),
        );
      }
      return;
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = _usuario;
    final dependencies = _dependencies;
    final fotosHabilitadas = dependencies.midia.uploadsHabilitados;
    final isAdmin = dependencies.backend.isDemo && u?.isAdmin == true;
    final firebaseAutenticado = dependencies.backend.isFirebase &&
        dependencies.autenticacaoFirebase.autenticado;
    return Column(
      children: [
        GradientHeader(
          titulo: u?.nomeCompleto ?? 'Meu perfil',
          subtitulo: u?.email,
          trailing: GestureDetector(
            onTap: _alterarFoto,
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.white,
                  backgroundImage:
                      _fotoUrl != null ? NetworkImage(_fotoUrl!) : null,
                  child: _fotoUrl == null
                      ? Text(
                          (u?.primeiroNome.isNotEmpty ?? false)
                              ? u!.primeiroNome[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 22),
                        )
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_camera,
                        size: 12, color: Colors.white),
                  ),
                ),
                if (!fotosHabilitadas)
                  const Positioned(
                    right: 0,
                    top: 0,
                    child: Icon(
                      Icons.cloud_off_outlined,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              if (isAdmin || firebaseAutenticado)
                _item(
                  icon: firebaseAutenticado
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  titulo: firebaseAutenticado
                      ? 'Firebase conectado'
                      : 'Sessao demonstrativa local',
                  subtitulo: firebaseAutenticado
                      ? (fotosHabilitadas
                          ? 'Conta pronta para os recursos habilitados'
                          : 'Uploads de imagens indisponiveis neste ambiente')
                      : 'Dados locais habilitados somente em debug',
                  onTap: () {},
                ),
              _item(
                icon: Icons.person_outline,
                titulo: 'Dados cadastrais',
                subtitulo: 'Edite suas informações',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const DadosCadastraisPage()),
                ).then((_) => setState(() {})),
              ),
              _item(
                icon: Icons.credit_card,
                titulo: 'Meus cartões',
                subtitulo: 'Formas de pagamento',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CartoesPage()),
                ),
              ),
              _item(
                icon: Icons.emoji_events_outlined,
                titulo: 'Minha jornada',
                subtitulo: 'Pontos, nivel e confiabilidade',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MinhaJornadaPage()),
                ),
              ),
              _item(
                icon: Icons.workspace_premium_outlined,
                titulo: 'Joga10 Pro',
                subtitulo: 'Recursos e assinatura',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AssinaturaPage()),
                ),
              ),
              _item(
                icon: Icons.sports_handball_outlined,
                titulo: 'Contratar goleiro',
                subtitulo: 'Encontre goleiros para seus jogos',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GoleirosPage()),
                ),
              ),
              _item(
                icon: Icons.sports,
                titulo: 'Sou goleiro',
                subtitulo: 'Disponibilize-se e veja solicitações',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GoleiroPerfilPage()),
                ),
              ),
              _item(
                icon: Icons.info_outline,
                titulo: 'Sobre o Joga 10',
                subtitulo: 'Versão do app e proposta do MVP',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SobrePage()),
                ),
              ),
              _item(
                icon: Icons.privacy_tip_outlined,
                titulo: 'Privacidade',
                subtitulo: 'Dados, permissões e exclusão de conta',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrivacidadePage()),
                ),
              ),
              // "Torne-se parceiro" oculto por ora — será habilitado em uma
              // próxima fase do MVP.
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _sair,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.danger),
                ),
                icon: const Icon(Icons.logout),
                label: const Text('Sair da conta'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _item({
    required IconData icon,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(subtitulo,
                      style: const TextStyle(
                          color: AppColors.inkMuted, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}
