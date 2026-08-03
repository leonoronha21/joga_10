import 'package:flutter/material.dart';

import 'package:joga_10/app.dart';
import 'package:joga_10/app/bootstrap/bootstrap_gate.dart';
import 'package:joga_10/config/build_config.dart';
import 'package:joga_10/core/app_dependencies.dart';
import 'package:joga_10/core/firebase/firebase_bootstrapper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final config = BackendConfig.fromEnvironment();
  runApp(
    BootstrapGate(
      bootstrapper: FirebaseBootstrapper(config),
      readyBuilder: (_) {
        final dependencies = AppDependencies.fromConfig(config);
        return AppDependenciesScope(
          dependencies: dependencies,
          child: JogaApp(dependencies: dependencies),
        );
      },
    ),
  );
}
