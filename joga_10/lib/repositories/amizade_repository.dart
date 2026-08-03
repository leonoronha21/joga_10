// 'Type' colide entre cloud_firestore e postgres; escondemos o do Firestore.
import 'package:cloud_firestore/cloud_firestore.dart' hide Type;
import 'package:postgres/postgres.dart';

import 'package:joga_10/db/app_database.dart';
import 'package:joga_10/domain/contracts/database_provider.dart';
import 'package:joga_10/model/Amizade.dart';
import 'package:joga_10/model/Usuario.dart';
import 'package:joga_10/services/firestore_compat_ids.dart';
import 'package:joga_10/services/local_demo_data.dart';

class AmizadeRepository {
  final DatabaseProvider _database;
  final FirebaseFirestore? _firestoreConfigurado;

  AmizadeRepository({
    DatabaseProvider? database,
    FirebaseFirestore? firestore,
  })  : _database = database ?? AppDatabase.instance,
        _firestoreConfigurado = firestore;

  Future<Pool> get _conn => _database.connection;
  FirebaseFirestore get _firestore =>
      _firestoreConfigurado ?? FirebaseFirestore.instance;

  static const String _nomeSql =
      "trim(u.primeiro_nome || ' ' || coalesce(u.segundo_nome, ''))";

  Future<List<Usuario>> listarAmigos(int meuId) async {
    if (FirestoreCompatIds.habilitado) {
      final uid = FirestoreCompatIds.usuarioUid;
      if (uid == null) return const [];
      final docs = await _firestore
          .collection('amizades')
          .where('usuarios', arrayContains: uid)
          .where('status', isEqualTo: 'ACEITO')
          .get();
      final amigos = <Usuario>[];
      for (final d in docs.docs) {
        final m = d.data();
        final outro = _outroUid(m, uid);
        if (outro == null) continue;
        final u =
            await _firestore.collection('usuariosPublicos').doc(outro).get();
        if (u.exists) amigos.add(_usuarioDeDoc(u));
      }
      amigos.sort((a, b) => a.primeiroNome.compareTo(b.primeiroNome));
      return amigos;
    }
    if (meuId == LocalDemoData.adminId) {
      return List.unmodifiable(LocalDemoData.instance.amigos);
    }
    final conn = await _conn;
    final r = await conn.execute(
      Sql.named('''
        SELECT u.* FROM usuario u
        JOIN amizade a
          ON ((a.solicitante_id = u.id AND a.destinatario_id = @me)
           OR (a.destinatario_id = u.id AND a.solicitante_id = @me))
        WHERE a.status = 'ACEITO'
        ORDER BY u.primeiro_nome
      '''),
      parameters: {'me': meuId},
    );
    return r.map((e) => Usuario.fromRow(e.toColumnMap())).toList();
  }

  /// IDs (compat) dos amigos — usado para montar o feed.
  Future<List<int>> idsAmigos(int meuId) async {
    if (FirestoreCompatIds.habilitado) {
      final uids = await uidsAmigos();
      return uids
          .map((u) => FirestoreCompatIds.registrar('usuarios', u))
          .toList();
    }
    if (meuId == LocalDemoData.adminId) {
      return LocalDemoData.instance.amigos.map((u) => u.id).toList();
    }
    final conn = await _conn;
    final r = await conn.execute(
      Sql.named('''
        SELECT CASE WHEN a.solicitante_id = @me THEN a.destinatario_id
                    ELSE a.solicitante_id END AS amigo_id
        FROM amizade a
        WHERE a.status = 'ACEITO'
          AND (a.solicitante_id = @me OR a.destinatario_id = @me)
      '''),
      parameters: {'me': meuId},
    );
    return r.map((e) => e.toColumnMap()['amigo_id'] as int).toList();
  }

  /// UIDs (Firebase) dos amigos aceitos do usuário logado.
  Future<List<String>> uidsAmigos() async {
    final uid = FirestoreCompatIds.usuarioUid;
    if (uid == null) return const [];
    final docs = await _firestore
        .collection('amizades')
        .where('usuarios', arrayContains: uid)
        .where('status', isEqualTo: 'ACEITO')
        .get();
    return docs.docs
        .map((d) => _outroUid(d.data(), uid))
        .whereType<String>()
        .toList();
  }

  Future<List<PedidoAmizade>> listarPedidosRecebidos(int meuId) async {
    if (FirestoreCompatIds.habilitado) {
      final uid = FirestoreCompatIds.usuarioUid;
      if (uid == null) return const [];
      final docs = await _firestore
          .collection('amizades')
          .where('destinatarioId', isEqualTo: uid)
          .where('status', isEqualTo: 'PENDENTE')
          .get();
      final pedidos = <PedidoAmizade>[];
      for (final d in docs.docs) {
        final m = d.data();
        final solicitante = m['solicitanteId'] as String?;
        if (solicitante == null) continue;
        final u = await _firestore
            .collection('usuariosPublicos')
            .doc(solicitante)
            .get();
        final dados = u.data() ?? const {};
        pedidos.add(PedidoAmizade(
          amizadeId: FirestoreCompatIds.registrar('amizades', d.id),
          usuarioId: FirestoreCompatIds.registrar('usuarios', solicitante),
          nome: (dados['nomeCompleto'] as String?) ?? 'Usuário',
          email: '',
        ));
      }
      return pedidos;
    }
    if (meuId == LocalDemoData.adminId) {
      return List.unmodifiable(LocalDemoData.instance.pedidos);
    }
    final conn = await _conn;
    final r = await conn.execute(
      Sql.named('''
        SELECT a.id AS amizade_id, u.id AS usuario_id,
               $_nomeSql AS nome, u.email
        FROM amizade a
        JOIN usuario u ON u.id = a.solicitante_id
        WHERE a.destinatario_id = @me AND a.status = 'PENDENTE'
        ORDER BY a.criado_em DESC
      '''),
      parameters: {'me': meuId},
    );
    return r.map((e) => PedidoAmizade.fromRow(e.toColumnMap())).toList();
  }

  Future<List<UsuarioBusca>> buscarUsuarios(int meuId, String termo) async {
    if (FirestoreCompatIds.habilitado) {
      final uid = FirestoreCompatIds.usuarioUid;
      if (uid == null) return const [];
      final relDocs = await _firestore
          .collection('amizades')
          .where('usuarios', arrayContains: uid)
          .get();
      final relacoes = <String, _Relacao>{};
      for (final d in relDocs.docs) {
        final m = d.data();
        final outro = _outroUid(m, uid);
        if (outro == null) continue;
        relacoes[outro] = _Relacao(
          status: (m['status'] as String?) ?? '',
          docId: d.id,
          solicitante: (m['solicitanteId'] as String?) ?? '',
        );
      }
      final termoBusca = termo.trim();
      if (termoBusca.isEmpty) return const [];
      final termoLower = termoBusca.toLowerCase();
      final usuarios = await _firestore
          .collection('usuariosPublicos')
          .where('nomeCompleto', isGreaterThanOrEqualTo: termoBusca)
          .where('nomeCompleto', isLessThanOrEqualTo: '$termoBusca\uf8ff')
          .limit(20)
          .get();
      final resultados = <UsuarioBusca>[];
      for (final u in usuarios.docs) {
        if (u.id == uid) continue;
        final m = u.data();
        final nome = (m['nomeCompleto'] as String?) ?? '';
        if (termoLower.isNotEmpty && !nome.toLowerCase().contains(termoLower)) {
          continue;
        }
        final rel = relacoes[u.id];
        final StatusAmizade status;
        if (rel == null) {
          status = StatusAmizade.nenhuma;
        } else if (rel.status == 'ACEITO') {
          status = StatusAmizade.amigos;
        } else if (rel.status == 'PENDENTE') {
          status = rel.solicitante == uid
              ? StatusAmizade.pendenteEnviado
              : StatusAmizade.pendenteRecebido;
        } else {
          status = StatusAmizade.nenhuma;
        }
        resultados.add(UsuarioBusca(
          id: FirestoreCompatIds.registrar('usuarios', u.id),
          nome: nome.isEmpty ? 'Usuário' : nome,
          email: '',
          status: status,
          amizadeId: rel == null
              ? null
              : FirestoreCompatIds.registrar('amizades', rel.docId),
        ));
      }
      resultados.sort((a, b) => a.nome.compareTo(b.nome));
      return resultados;
    }
    if (meuId == LocalDemoData.adminId) {
      return LocalDemoData.instance.buscarUsuarios(termo);
    }
    final conn = await _conn;
    final r = await conn.execute(
      Sql.named('''
        SELECT u.id, $_nomeSql AS nome, u.email,
               a.id AS amizade_id, a.status AS a_status, a.solicitante_id
        FROM usuario u
        LEFT JOIN amizade a
          ON ((a.solicitante_id = u.id AND a.destinatario_id = @me)
           OR (a.destinatario_id = u.id AND a.solicitante_id = @me))
        WHERE u.id <> @me
          AND (u.primeiro_nome ILIKE @q OR u.email ILIKE @q
               OR coalesce(u.segundo_nome, '') ILIKE @q)
        ORDER BY nome
      '''),
      parameters: {'me': meuId, 'q': '%$termo%'},
    );
    return r.map((e) {
      final m = e.toColumnMap();
      final aStatus = m['a_status'] as String?;
      StatusAmizade status;
      if (aStatus == 'ACEITO') {
        status = StatusAmizade.amigos;
      } else if (aStatus == 'PENDENTE') {
        status = (m['solicitante_id'] as int?) == meuId
            ? StatusAmizade.pendenteEnviado
            : StatusAmizade.pendenteRecebido;
      } else {
        status = StatusAmizade.nenhuma;
      }
      return UsuarioBusca(
        id: m['id'] as int,
        nome: (m['nome'] as String?) ?? 'Usuário',
        email: (m['email'] as String?) ?? '',
        status: status,
        amizadeId: m['amizade_id'] == null ? null : m['amizade_id'] as int,
      );
    }).toList();
  }

  Future<void> enviarPedido(int meuId, int outroId) async {
    if (meuId == outroId) {
      throw StateError('Voce nao pode adicionar seu proprio perfil.');
    }
    if (FirestoreCompatIds.habilitado) {
      final uid = FirestoreCompatIds.usuarioUid;
      if (uid == null) {
        throw StateError('Entre na sua conta para adicionar amigos.');
      }
      final outroUid = await _uidUsuario(outroId);
      if (outroUid == null || outroUid == uid) {
        throw StateError('Perfil nao encontrado.');
      }
      final ref = _firestore.collection('amizades').doc(_pairId(uid, outroUid));
      await _firestore.runTransaction((transaction) async {
        final existente = await transaction.get(ref);
        final dadosExistentes = existente.data();
        final statusAtual = dadosExistentes?['status'] as String?;
        // Idempotência: um pedido pendente ou já aceito nunca é sobrescrito.
        if (statusAtual == 'PENDENTE' || statusAtual == 'ACEITO') return;
        final dados = {
          'solicitanteId': uid,
          'destinatarioId': outroUid,
          'usuarios': _usuariosAmizade(dadosExistentes, uid, outroUid),
          'status': 'PENDENTE',
          'criadoEm': FieldValue.serverTimestamp(),
          'atualizadoEm': FieldValue.serverTimestamp(),
        };
        if (existente.exists) {
          transaction.update(ref, dados);
        } else {
          transaction.set(ref, dados);
        }
      });
      final persistido = await ref.get();
      final statusPersistido = persistido.data()?['status'] as String?;
      if (!persistido.exists ||
          (statusPersistido != 'PENDENTE' && statusPersistido != 'ACEITO')) {
        throw StateError('Não foi possível confirmar o pedido de amizade.');
      }
      return;
    }
    if (meuId == LocalDemoData.adminId) {
      LocalDemoData.instance.enviarPedidoAmizade(outroId);
      return;
    }
    final conn = await _conn;
    await conn.execute(
      Sql.named('''
        WITH existente AS (
          SELECT id, status
          FROM amizade
          WHERE (solicitante_id = @me AND destinatario_id = @outro)
             OR (solicitante_id = @outro AND destinatario_id = @me)
          ORDER BY CASE WHEN solicitante_id = @me THEN 0 ELSE 1 END
          LIMIT 1
        ), atualizada AS (
          UPDATE amizade
          SET solicitante_id = @me,
              destinatario_id = @outro,
              status = 'PENDENTE',
              criado_em = now()
          WHERE id IN (
            SELECT id FROM existente WHERE status <> 'ACEITO'
          )
          RETURNING id
        )
        INSERT INTO amizade (solicitante_id, destinatario_id, status)
        SELECT @me, @outro, 'PENDENTE'
        WHERE NOT EXISTS (SELECT 1 FROM existente)
        ON CONFLICT (solicitante_id, destinatario_id)
        DO UPDATE SET status = CASE
          WHEN amizade.status = 'ACEITO' THEN amizade.status
          ELSE 'PENDENTE'
        END,
        criado_em = CASE
          WHEN amizade.status = 'ACEITO' THEN amizade.criado_em
          ELSE now()
        END
      '''),
      parameters: {'me': meuId, 'outro': outroId},
    );
  }

  Future<void> responder(int amizadeId, bool aceitar) async {
    final status = aceitar ? 'ACEITO' : 'RECUSADO';
    if (FirestoreCompatIds.habilitado) {
      final doc = await _amizadeDoc(amizadeId);
      if (doc == null) throw StateError('Pedido de amizade não encontrado.');
      await _firestore.runTransaction((transaction) async {
        final atual = await transaction.get(doc.reference);
        final dados = atual.data();
        if (!atual.exists || dados == null) {
          throw StateError('Pedido de amizade não encontrado.');
        }
        final statusAtual = dados['status'] as String?;
        if (statusAtual == status) return;
        if (statusAtual != 'PENDENTE') {
          throw StateError('Este pedido de amizade já foi respondido.');
        }
        transaction.update(doc.reference, {
          'status': status,
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      });
      final persistido = await doc.reference.get();
      if (persistido.data()?['status'] != status) {
        throw StateError('Não foi possível confirmar a resposta do pedido.');
      }
      return;
    }
    if (amizadeId < 0) {
      LocalDemoData.instance.responderPedidoAmizade(amizadeId, aceitar);
      return;
    }
    final conn = await _conn;
    await conn.execute(
      Sql.named('UPDATE amizade SET status = @s WHERE id = @id'),
      parameters: {'id': amizadeId, 's': status},
    );
  }

  // ---- Helpers Firestore ----
  String? _outroUid(Map<String, dynamic> amizade, String meuUid) {
    final solicitante = amizade['solicitanteId'] as String?;
    final destinatario = amizade['destinatarioId'] as String?;
    if (solicitante == meuUid) return destinatario;
    if (destinatario == meuUid) return solicitante;
    return null;
  }

  String _pairId(String a, String b) =>
      a.compareTo(b) <= 0 ? '${a}_$b' : '${b}_$a';

  List<String> _usuariosAmizade(
    Map<String, dynamic>? dadosExistentes,
    String uid,
    String outroUid,
  ) {
    final usuariosAtuais = (dadosExistentes?['usuarios'] as List?)
        ?.whereType<String>()
        .toList(growable: false);
    if (usuariosAtuais != null &&
        usuariosAtuais.contains(uid) &&
        usuariosAtuais.contains(outroUid)) {
      return usuariosAtuais;
    }
    return [uid, outroUid];
  }

  Usuario _usuarioDeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? const {};
    final nomeCompleto = (m['nomeCompleto'] as String?) ?? '';
    final primeiro = (m['primeiroNome'] as String?) ??
        (nomeCompleto.isEmpty ? 'Usuário' : nomeCompleto.split(' ').first);
    return Usuario(
      id: FirestoreCompatIds.registrar('usuarios', doc.id),
      primeiroNome: primeiro,
      segundoNome: m['segundoNome'] as String?,
      email: '',
      cidade: m['cidade'] as String?,
      role: (m['role'] as String?) ?? 'USER',
    );
  }

  Future<String?> _uidUsuario(int id) async {
    return FirestoreCompatIds.documento('usuarios', id);
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _amizadeDoc(int id) async {
    final conhecido = FirestoreCompatIds.documento('amizades', id);
    final ref = _firestore.collection('amizades');
    if (conhecido != null) {
      final d = await ref.doc(conhecido).get();
      if (d.exists) return d;
    }
    return null;
  }
}

class _Relacao {
  final String status;
  final String docId;
  final String solicitante;
  _Relacao({
    required this.status,
    required this.docId,
    required this.solicitante,
  });
}
