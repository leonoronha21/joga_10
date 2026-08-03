import 'package:flutter_test/flutter_test.dart';

import 'package:joga_10/config/build_config.dart';
import 'package:joga_10/services/firestore_compat_ids.dart';

void main() {
  tearDown(() {
    FirestoreCompatIds.configurar(
      backend: const BackendConfig.firebase(),
      usuarioUidProvider: () => null,
    );
  });

  test('Firebase sem UID permanece no caminho Firebase fail-closed', () {
    FirestoreCompatIds.configurar(
      backend: const BackendConfig.firebase(),
      usuarioUidProvider: () => null,
    );

    expect(FirestoreCompatIds.habilitado, isTrue);
    expect(FirestoreCompatIds.usuarioUid, isNull);
  });

  test('falha ao ler UID nao seleciona o legado no backend Firebase', () {
    FirestoreCompatIds.configurar(
      backend: const BackendConfig.firebase(),
      usuarioUidProvider: () => throw StateError('auth indisponivel'),
    );

    expect(FirestoreCompatIds.habilitado, isTrue);
    expect(FirestoreCompatIds.usuarioUid, isNull);
  });

  test('somente backend demo habilita adaptadores locais', () {
    FirestoreCompatIds.configurar(
      backend: const BackendConfig.demo(),
      usuarioUidProvider: () => 'uid-ignorado',
    );

    expect(FirestoreCompatIds.habilitado, isFalse);
    expect(FirestoreCompatIds.usuarioUid, isNull);
  });
}
