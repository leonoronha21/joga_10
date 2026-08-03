import 'package:joga_10/config/build_config.dart';

/// Adaptador temporario entre IDs textuais Firebase e modelos legados `int`.
///
/// A selecao do backend e explicita e independente da presenca momentanea de
/// um usuario. No modo Firebase, [habilitado] permanece `true` mesmo sem UID:
/// assim repositorios hibridos falham fechados em vez de cair no legado.
class FirestoreCompatIds {
  FirestoreCompatIds._();

  static final Map<String, Map<int, String>> _documentos = {};
  static BackendConfig _backend = const BackendConfig.firebase();
  static String? Function() _usuarioUidProvider = () => null;

  static void configurar({
    required BackendConfig backend,
    required String? Function() usuarioUidProvider,
  }) {
    _backend = backend;
    _usuarioUidProvider = usuarioUidProvider;
    _documentos.clear();
  }

  static bool get habilitado => _backend.isFirebase;

  static String? get usuarioUid {
    if (!_backend.isFirebase) return null;
    try {
      return _usuarioUidProvider();
    } catch (_) {
      return null;
    }
  }

  static int registrar(String colecao, String documentId) {
    final documentos = _documentos.putIfAbsent(colecao, () => {});
    var id = _hash('$colecao/$documentId');
    while (documentos[id] != null && documentos[id] != documentId) {
      id = id == 0x7fffffff ? 1 : id + 1;
    }
    documentos[id] = documentId;
    return id;
  }

  static String? documento(String colecao, int id) => _documentos[colecao]?[id];

  static int _hash(String valor) {
    var hash = 0x811c9dc5;
    for (final unidade in valor.codeUnits) {
      hash ^= unidade;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
