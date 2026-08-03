import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/domain/contracts/sessao_contract.dart';
import 'package:joga_10/model/Usuario.dart';

enum TipoFalhaEntradaGoogle {
  cancelada,
  permissaoNegada,
  timeout,
  sincronizacao,
  indisponivel,
  rede,
  desconhecida,
}

class ResultadoEntradaGoogle {
  final Usuario? usuario;
  final TipoFalhaEntradaGoogle? falha;

  const ResultadoEntradaGoogle.sucesso(this.usuario) : falha = null;
  const ResultadoEntradaGoogle.falha(this.falha) : usuario = null;

  bool get sucesso => usuario != null;
}

class EntrarComGoogle {
  final AutenticacaoFirebaseContract autenticacao;
  final PerfilFirebaseContract perfis;
  final SessaoContract sessao;
  final Duration timeout;

  const EntrarComGoogle({
    required this.autenticacao,
    required this.perfis,
    required this.sessao,
    this.timeout = const Duration(seconds: 15),
  });

  Future<ResultadoEntradaGoogle> execute() async {
    final ResultadoIdentidadeFirebase identityResult;
    try {
      identityResult = await autenticacao.entrarComGoogle().timeout(timeout);
    } on TimeoutException {
      await _rollback();
      return const ResultadoEntradaGoogle.falha(
        TipoFalhaEntradaGoogle.timeout,
      );
    } catch (error) {
      debugPrint('google_identity_flow_failed type=${error.runtimeType}');
      await _rollback();
      return const ResultadoEntradaGoogle.falha(
        TipoFalhaEntradaGoogle.desconhecida,
      );
    }
    if (!identityResult.sucesso) {
      return ResultadoEntradaGoogle.falha(_mapAuth(identityResult.falha!));
    }

    try {
      final user =
          await perfis.sincronizar(identityResult.identidade!).timeout(timeout);
      await sessao.salvar(user);
      return ResultadoEntradaGoogle.sucesso(user);
    } on TimeoutException {
      await _rollback();
      return const ResultadoEntradaGoogle.falha(
        TipoFalhaEntradaGoogle.timeout,
      );
    } on FalhaPerfilFirebase catch (error) {
      await _rollback();
      final type = error.tipo == TipoFalhaPerfil.permissaoNegada
          ? TipoFalhaEntradaGoogle.permissaoNegada
          : TipoFalhaEntradaGoogle.sincronizacao;
      return ResultadoEntradaGoogle.falha(type);
    } catch (error) {
      debugPrint('google_profile_flow_failed type=${error.runtimeType}');
      await _rollback();
      return const ResultadoEntradaGoogle.falha(
        TipoFalhaEntradaGoogle.desconhecida,
      );
    }
  }

  Future<void> _rollback() async {
    try {
      await autenticacao.sair();
    } finally {
      await sessao.sair();
    }
  }

  TipoFalhaEntradaGoogle _mapAuth(TipoFalhaAutenticacao type) {
    return switch (type) {
      TipoFalhaAutenticacao.cancelada => TipoFalhaEntradaGoogle.cancelada,
      TipoFalhaAutenticacao.permissaoNegada =>
        TipoFalhaEntradaGoogle.permissaoNegada,
      TipoFalhaAutenticacao.timeout => TipoFalhaEntradaGoogle.timeout,
      TipoFalhaAutenticacao.indisponivel => TipoFalhaEntradaGoogle.indisponivel,
      TipoFalhaAutenticacao.rede => TipoFalhaEntradaGoogle.rede,
      TipoFalhaAutenticacao.desconhecida => TipoFalhaEntradaGoogle.desconhecida,
    };
  }
}
