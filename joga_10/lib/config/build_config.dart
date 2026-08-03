import 'package:flutter/foundation.dart';

enum BackendMode { firebase, firebaseEmulator, demo }

class BackendConfig {
  final BackendMode mode;
  final String emulatorHost;
  final int authEmulatorPort;
  final int firestoreEmulatorPort;

  const BackendConfig._({
    required this.mode,
    this.emulatorHost = 'localhost',
    this.authEmulatorPort = 9099,
    this.firestoreEmulatorPort = 8080,
  });

  const BackendConfig.firebase() : this._(mode: BackendMode.firebase);

  const BackendConfig.firebaseEmulator({
    required String host,
    int authPort = 9099,
    int firestorePort = 8080,
  }) : this._(
          mode: BackendMode.firebaseEmulator,
          emulatorHost: host,
          authEmulatorPort: authPort,
          firestoreEmulatorPort: firestorePort,
        );

  const BackendConfig.demo() : this._(mode: BackendMode.demo);

  factory BackendConfig.fromEnvironment() {
    const requested = String.fromEnvironment(
      'JOGA10_BACKEND',
      defaultValue: 'firebase',
    );

    // Um artefato release nunca pode habilitar dados locais por dart-define.
    if (kReleaseMode) return const BackendConfig.firebase();

    if (requested == 'demo') return const BackendConfig.demo();
    if (requested == 'emulator') {
      const configuredHost = String.fromEnvironment(
        'FIREBASE_EMULATOR_HOST',
        defaultValue: '',
      );
      final fallbackHost =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? '10.0.2.2'
              : 'localhost';
      return BackendConfig.firebaseEmulator(
        host: configuredHost.isEmpty ? fallbackHost : configuredHost,
        authPort: const int.fromEnvironment(
          'FIREBASE_AUTH_EMULATOR_PORT',
          defaultValue: 9099,
        ),
        firestorePort: const int.fromEnvironment(
          'FIRESTORE_EMULATOR_PORT',
          defaultValue: 8080,
        ),
      );
    }
    return const BackendConfig.firebase();
  }

  bool get isFirebase => mode != BackendMode.demo;
  bool get isEmulator => mode == BackendMode.firebaseEmulator;
  bool get isDemo => mode == BackendMode.demo;
}

/// Compatibilidade temporaria para superficies ainda nao migradas nesta fatia.
/// Novos fluxos devem consumir [BackendConfig] por injecao.
class BuildConfig {
  BuildConfig._();

  static final BackendConfig backend = BackendConfig.fromEnvironment();
  static const bool _isRelease = bool.fromEnvironment('dart.vm.product');
  static const String _requestedBackend = String.fromEnvironment(
    'JOGA10_BACKEND',
    defaultValue: 'firebase',
  );

  static const bool localAuthEnabled =
      !_isRelease && _requestedBackend == 'demo';
  static const bool demoPaymentsEnabled = localAuthEnabled;
  static const bool manualCardsEnabled = localAuthEnabled;
}
