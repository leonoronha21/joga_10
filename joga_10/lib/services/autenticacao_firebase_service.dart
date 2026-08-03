import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:joga_10/domain/contracts/autenticacao_firebase_contract.dart';

class AutenticacaoFirebaseService implements AutenticacaoFirebaseContract {
  final firebase_auth.FirebaseAuth? _authConfigurado;
  final GoogleSignIn? _googleSignInConfigurado;

  AutenticacaoFirebaseService({
    firebase_auth.FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
  })  : _authConfigurado = auth,
        _googleSignInConfigurado = googleSignIn;

  firebase_auth.FirebaseAuth get _auth =>
      _authConfigurado ?? firebase_auth.FirebaseAuth.instance;

  GoogleSignIn get _googleSignIn => _googleSignInConfigurado ?? GoogleSignIn();

  @override
  bool get autenticado => _auth.currentUser != null;

  @override
  String? get usuarioUid => _auth.currentUser?.uid;

  @override
  Stream<String?> get mudancasUsuarioUid =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  @override
  Future<ResultadoIdentidadeFirebase> entrarComGoogle() async {
    try {
      final firebase_auth.UserCredential credencial;
      if (kIsWeb) {
        credencial = await _auth.signInWithPopup(
          firebase_auth.GoogleAuthProvider(),
        );
      } else {
        final contaGoogle = await _googleSignIn.signIn();
        if (contaGoogle == null) {
          return const ResultadoIdentidadeFirebase.falha(
            TipoFalhaAutenticacao.cancelada,
          );
        }

        final autenticacaoGoogle = await contaGoogle.authentication;
        final credencialGoogle = firebase_auth.GoogleAuthProvider.credential(
          accessToken: autenticacaoGoogle.accessToken,
          idToken: autenticacaoGoogle.idToken,
        );
        credencial = await _auth.signInWithCredential(credencialGoogle);
      }

      final user = credencial.user;
      if (user == null) {
        return const ResultadoIdentidadeFirebase.falha(
          TipoFalhaAutenticacao.desconhecida,
        );
      }
      return ResultadoIdentidadeFirebase.sucesso(
        IdentidadeFirebase(
          uid: user.uid,
          email: user.email ?? '',
          nomeExibicao: user.displayName ?? '',
          fotoUrl: user.photoURL,
        ),
      );
    } on firebase_auth.FirebaseAuthException catch (error) {
      debugPrint('firebase_auth_sign_in_failed code=${error.code}');
      return ResultadoIdentidadeFirebase.falha(_mapFirebaseCode(error.code));
    } on PlatformException catch (error) {
      debugPrint('google_sign_in_failed code=${error.code}');
      return ResultadoIdentidadeFirebase.falha(_mapFirebaseCode(error.code));
    }
  }

  TipoFalhaAutenticacao _mapFirebaseCode(String code) {
    return switch (code) {
      'permission-denied' => TipoFalhaAutenticacao.permissaoNegada,
      'network-request-failed' || 'network_error' => TipoFalhaAutenticacao.rede,
      'popup-closed-by-user' ||
      'sign_in_canceled' =>
        TipoFalhaAutenticacao.cancelada,
      'sign_in_failed' || '10' => TipoFalhaAutenticacao.indisponivel,
      _ => TipoFalhaAutenticacao.desconhecida,
    };
  }

  @override
  Future<void> sair() async {
    await _auth.signOut();
    if (!kIsWeb) await _googleSignIn.signOut();
  }
}
