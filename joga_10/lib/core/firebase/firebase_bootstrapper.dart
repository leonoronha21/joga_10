import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:joga_10/app/bootstrap/bootstrap_controller.dart';
import 'package:joga_10/config/build_config.dart';
import 'package:joga_10/firebase_options.dart';

class FirebaseBootstrapper implements AppBootstrapper {
  final BackendConfig config;
  bool _configured = false;

  FirebaseBootstrapper(this.config);

  @override
  Future<void> initialize() async {
    if (config.isDemo) {
      await initializeDateFormatting('pt_BR', null);
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
      throw UnsupportedError('firebase_platform_not_configured');
    }

    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    if (!_configured) {
      await _configureFirebase();
      _configured = true;
    }
    await initializeDateFormatting('pt_BR', null);
  }

  Future<void> _configureFirebase() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    }

    if (config.isEmulator) {
      await FirebaseAuth.instance.useAuthEmulator(
        config.emulatorHost,
        config.authEmulatorPort,
      );
      FirebaseFirestore.instance.useFirestoreEmulator(
        config.emulatorHost,
        config.firestoreEmulatorPort,
      );
      return;
    }

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    }
  }
}
