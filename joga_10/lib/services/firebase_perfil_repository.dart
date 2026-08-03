import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';
import 'package:joga_10/domain/contracts/perfil_firebase_contract.dart';
import 'package:joga_10/model/Usuario.dart';
import 'package:joga_10/services/firestore_compat_ids.dart';
import 'package:joga_10/util/convite_privado.dart';

class FirebasePerfilRepository implements PerfilFirebaseContract {
  final FirebaseFirestore _firestore;

  FirebasePerfilRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<Usuario> sincronizar(IdentidadeFirebase identidade) async {
    try {
      final privateRef = _firestore.collection('usuarios').doc(identidade.uid);
      final publicRef =
          _firestore.collection('usuariosPublicos').doc(identidade.uid);
      final existente =
          await privateRef.get(const GetOptions(source: Source.server));
      final contatoExistente = existente.data()?['contato'] as String?;
      final names = _names(identidade);
      final batch = _firestore.batch();
      batch.set(
        privateRef,
        {
          'firebaseUid': identidade.uid,
          'primeiroNome': names.$1,
          'segundoNome': names.$2,
          'nomeCompleto': names.$3,
          'email': identidade.email,
          'fotoUrlGoogle': identidade.fotoUrl,
          'provedor': 'GOOGLE',
          'ativo': true,
          if (chaveContatoConvite(contatoExistente) != null)
            'conviteContatoKey': chaveContatoConvite(contatoExistente),
          'atualizadoEm': FieldValue.serverTimestamp(),
          if (!existente.exists) 'criadoEm': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      batch.set(
        publicRef,
        {
          'primeiroNome': names.$1,
          'segundoNome': names.$2,
          'nomeCompleto': names.$3,
          'fotoUrl': identidade.fotoUrl,
          'ativo': true,
          'atualizadoEm': FieldValue.serverTimestamp(),
          if (!existente.exists) 'criadoEm': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      await batch.commit();

      final confirmed = await Future.wait([
        privateRef.get(const GetOptions(source: Source.server)),
        publicRef.get(const GetOptions(source: Source.server)),
      ]);
      final privateData = confirmed[0].data();
      if (!confirmed[0].exists ||
          !confirmed[1].exists ||
          privateData?['firebaseUid'] != identidade.uid) {
        throw const FalhaPerfilFirebase(
          TipoFalhaPerfil.inconsistente,
          'O perfil nao foi confirmado no servidor.',
        );
      }
      return _fromData(identidade.uid, privateData!);
    } on FirebaseException catch (error) {
      debugPrint('profile_sync_failed code=${error.code}');
      throw _mapFirebaseFailure(error);
    }
  }

  @override
  Future<Usuario> carregar(String uid) async {
    try {
      final snapshot = await _firestore
          .collection('usuarios')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['firebaseUid'] != uid) {
        throw const FalhaPerfilFirebase(
          TipoFalhaPerfil.inconsistente,
          'O perfil da conta nao esta disponivel.',
        );
      }
      return _fromData(uid, data);
    } on FirebaseException catch (error) {
      debugPrint('profile_read_failed code=${error.code}');
      throw _mapFirebaseFailure(error);
    }
  }

  FalhaPerfilFirebase _mapFirebaseFailure(FirebaseException error) {
    final type = switch (error.code) {
      'permission-denied' => TipoFalhaPerfil.permissaoNegada,
      'deadline-exceeded' => TipoFalhaPerfil.timeout,
      'unavailable' || 'network-request-failed' => TipoFalhaPerfil.rede,
      _ => TipoFalhaPerfil.desconhecida,
    };
    final message = switch (type) {
      TipoFalhaPerfil.permissaoNegada =>
        'Sem permissao para sincronizar o perfil.',
      TipoFalhaPerfil.timeout => 'A sincronizacao do perfil expirou.',
      TipoFalhaPerfil.rede =>
        'Nao foi possivel confirmar o perfil no servidor.',
      _ => 'Nao foi possivel sincronizar o perfil.',
    };
    return FalhaPerfilFirebase(type, message);
  }

  (String, String?, String) _names(IdentidadeFirebase identity) {
    final name = identity.nomeExibicao.trim();
    final parts = name.isEmpty ? <String>[] : name.split(RegExp(r'\s+'));
    final emailPrefix = identity.email.split('@').first.trim();
    final first = parts.isEmpty
        ? (emailPrefix.isEmpty ? 'Jogador' : emailPrefix)
        : parts.first;
    final second = parts.length > 1 ? parts.skip(1).join(' ') : null;
    return (first, second, [first, second].whereType<String>().join(' '));
  }

  Usuario _fromData(String uid, Map<String, dynamic> data) {
    return Usuario(
      // Adaptador legado: novas superficies mantem o UID textual acima.
      id: FirestoreCompatIds.registrar('usuarios', uid),
      primeiroNome: (data['primeiroNome'] as String?) ?? '',
      segundoNome: data['segundoNome'] as String?,
      email: (data['email'] as String?) ?? '',
      cep: data['cep'] as String?,
      cidade: data['cidade'] as String?,
      bairro: data['bairro'] as String?,
      rua: data['rua'] as String?,
      numero: data['numero'] as String?,
      complemento: data['complemento'] as String?,
      contato: data['contato'] as String?,
      role: (data['role'] as String?) ?? 'USER',
    );
  }
}
