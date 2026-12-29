import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'config/dependencies.dart';
import 'data/repositories/auth/auth_repository.dart';
import 'data/repositories/settings/settings_repository.dart';
import 'data/services/firebase/firebase_bootstrap.dart';
import 'routing/router.dart';
import 'ui/core/themes/nova_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized(); // plugins are used before runApp
  runApp(await buildApp(AppConfig.fromEnvironment()));
}

/// The whole app with its real dependencies (also the entry point of the integration test).
Future<Widget> buildApp(AppConfig config) async {
  final preferences = await SharedPreferences.getInstance();
  final firebaseAvailable = await FirebaseBootstrap.initialize(emulatorHost: config.firebaseEmulatorHost);
  return MultiProvider(
    providers: providers(config, preferences: preferences, firebaseAvailable: firebaseAvailable),
    child: const NovaApp(),
  );
}

class NovaApp extends StatefulWidget {
  const NovaApp({super.key});

  @override
  State<NovaApp> createState() => _NovaAppState();
}

class _NovaAppState extends State<NovaApp> {
  /// Created once: rebuilding the app must not reset navigation.
  late final GoRouter _router = buildRouter(context.read<AuthRepository>());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Nova',
      debugShowCheckedModeBanner: false,
      theme: NovaTheme.light(),
      darkTheme: NovaTheme.dark(),
      themeMode: context.watch<SettingsRepository>().themeMode,
      routerConfig: _router,
    );
  }
}
