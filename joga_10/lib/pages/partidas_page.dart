import 'package:flutter/material.dart';

import 'package:joga_10/domain/services/buscar_partidas_com_vagas.dart';
import 'package:joga_10/model/Partida.dart';
import 'package:joga_10/pages/criar_partida_page.dart';
import 'package:joga_10/pages/partida_detalhe_page.dart';
import 'package:joga_10/repositories/partida_repository.dart';
import 'package:joga_10/services/sessao.dart';
import 'package:joga_10/theme/app_colors.dart';
import 'package:joga_10/util/format.dart';
import 'package:joga_10/widgets/common.dart';

class PartidasPage extends StatefulWidget {
  const PartidasPage({super.key});

  @override
  State<PartidasPage> createState() => _PartidasPageState();
}

class _PartidasPageState extends State<PartidasPage> {
  final _repo = PartidaRepository();
  String _filtro = 'publicas';
  String _buscaLocal = '';
  String? _modalidade;
  late Future<List<Partida>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
  }

  Future<List<Partida>> _carregar() async {
    final id = await Sessao.instance.usuarioId;
    if (id == null) return const [];
    switch (_filtro) {
      case 'publicas':
        return _repo.listarPublicas();
      case 'historico':
        return (await _repo.listarPorUsuario(id))
            .where(
              (partida) =>
                  partida.status == PartidaStatus.finalizada ||
                  partida.status == PartidaStatus.cancelada,
            )
            .toList();
      default:
        return (await _repo.listarPorUsuario(id))
            .where(
              (partida) =>
                  partida.status == PartidaStatus.agendada ||
                  partida.status == PartidaStatus.emAndamento,
            )
            .toList();
    }
  }

  void _recarregar() => setState(() {
        _futuro = _carregar();
      });

  void _selecionarFiltro(String filtro) {
    if (_filtro == filtro) return;
    setState(() {
      _filtro = filtro;
      _futuro = _carregar();
    });
  }

  Future<void> _abrirCriar() async {
    final partidaId = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const CriarPartidaPage()),
    );
    if (!mounted || partidaId == null) return;
    await _abrirDetalhe(partidaId, voltarParaMinhas: true);
  }

  Future<void> _abrirDetalhe(
    int partidaId, {
    bool voltarParaMinhas = false,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => PartidaDetalhePage(partidaId: partidaId),
      ),
    );
    if (!mounted) return;
    if (voltarParaMinhas) _filtro = 'minhas';
    _recarregar();
  }

  String get _msgVazio {
    switch (_filtro) {
      case 'minhas':
        return 'Você ainda não participa de nenhuma partida aberta.';
      case 'publicas':
        return _buscaLocal.trim().isNotEmpty || _modalidade != null
            ? 'Nenhuma partida com vaga para esse filtro. Tente outro local ou esporte.'
            : 'Nenhuma partida pública futura com vaga no momento.';
      case 'historico':
        return 'Nenhuma partida no histórico ainda.';
      default:
        return 'Crie sua primeira partida.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            titulo: 'Partidas',
            subtitulo: 'Organize seus jogos ou encontre partidas públicas',
            trailing: Image.asset(
              'lib/assets/img/Joga_transparente.png',
              height: 44,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _filtroBtn('Encontrar partidas', 'publicas'),
                _filtroBtn('Minhas', 'minhas'),
                _filtroBtn('Histórico', 'historico'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _abrirCriar,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Preciso de jogadores'),
              ),
            ),
          ),
          if (_filtro == 'publicas')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: _buscaLocal,
                      onChanged: (texto) => setState(() => _buscaLocal = texto),
                      decoration: const InputDecoration(
                        labelText: 'Buscar local ou quadra',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: _modalidade ?? 'TODAS',
                    onChanged: (valor) => setState(
                      () => _modalidade = valor == 'TODAS' ? null : valor,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'TODAS',
                        child: Text('Todos'),
                      ),
                      for (final modalidade in ModalidadePartida.valores)
                        DropdownMenuItem(
                          value: modalidade,
                          child: Text(ModalidadePartida.label(modalidade)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => _recarregar(),
              child: FutureBuilder<List<Partida>>(
                future: _futuro,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LoadingView();
                  }
                  if (snapshot.hasError) return _erro();
                  final todas = snapshot.data ?? [];
                  final partidas = _filtro == 'publicas'
                      ? buscarPartidasComVagas(
                          todas,
                          agora: DateTime.now(),
                          local: _buscaLocal,
                          modalidade: _modalidade,
                        )
                      : todas;
                  if (partidas.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 80),
                        EmptyState(
                          icone: _filtro == 'publicas'
                              ? Icons.public
                              : Icons.sports,
                          titulo: 'Nenhuma partida',
                          mensagem: _msgVazio,
                          acao: _filtro == 'minhas'
                              ? ElevatedButton(
                                  onPressed: _abrirCriar,
                                  child: const Text('Criar partida'),
                                )
                              : null,
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                    itemCount: partidas.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) => _PartidaCard(
                      partida: partidas[index],
                      mostrarVagas: _filtro == 'publicas',
                      onTap: () => _abrirDetalhe(partidas[index].id),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _erro() => ListView(
        children: const [
          SizedBox(height: 80),
          EmptyState(
            icone: Icons.cloud_off,
            titulo: 'Erro ao carregar',
            mensagem: 'Não foi possível carregar as partidas.',
          ),
        ],
      );

  Widget _filtroBtn(String label, String value) => ChoiceChip(
        label: Text(label),
        selected: _filtro == value,
        onSelected: (_) => _selecionarFiltro(value),
      );
}

class _PartidaCard extends StatelessWidget {
  final Partida partida;
  final VoidCallback onTap;
  final bool mostrarVagas;

  const _PartidaCard({
    required this.partida,
    required this.onTap,
    required this.mostrarVagas,
  });

  @override
  Widget build(BuildContext context) {
    final cor = partida.isVolei ? const Color(0xFF2563EB) : AppColors.primary;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: partida.isVolei
                    ? Image.asset(
                        'lib/assets/img/voleibol.png',
                        width: 24,
                        height: 24,
                        errorBuilder: (_, __, ___) =>
                            Icon(Icons.sports_volleyball, color: cor),
                      )
                    : Image.asset(
                        'lib/assets/img/futebol.png',
                        width: 24,
                        height: 24,
                        errorBuilder: (_, __, ___) =>
                            Icon(Icons.sports_soccer, color: cor),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partida.estabelecimentoNome ??
                          partida.quadraNome ??
                          'Partida #${partida.id}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${ModalidadePartida.label(partida.modalidade)} · ${partida.formato}',
                      style: TextStyle(
                        color: cor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if ((partida.organizadorNome ?? '').isNotEmpty)
                      Text(
                        'Dono: ${partida.organizadorNome}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.inkMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              StatusBadge(partida.status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                partida.publica ? Icons.public : Icons.lock_outline,
                size: 16,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 5),
              Text(
                VisibilidadePartida.label(partida.visibilidade),
                style: const TextStyle(
                  color: AppColors.inkMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.event, size: 18, color: AppColors.inkMuted),
              const SizedBox(width: 6),
              Text(
                formatarDataHora(partida.dataHora),
                style: const TextStyle(color: AppColors.inkMuted),
              ),
              const Spacer(),
              if (partida.temPlacar)
                Text(
                  '${partida.placarTime1} x ${partida.placarTime2}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                )
              else ...[
                const Icon(Icons.group, size: 18, color: AppColors.inkMuted),
                const SizedBox(width: 6),
                Text(
                  mostrarVagas
                      ? (partida.vagasAbertas == 1
                          ? '1 vaga'
                          : '${partida.vagasAbertas} vagas')
                      : '${partida.membros.length}',
                  style: const TextStyle(color: AppColors.inkMuted),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
