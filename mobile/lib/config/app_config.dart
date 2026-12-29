import 'package:flutter/foundation.dart';

/// Build-time configuration (`--dart-define`), never hard-coded per developer machine.
///
/// ```
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080
/// ```
class AppConfig {
  const AppConfig({required this.apiBaseUrl, this.firebaseEmulatorHost = 'localhost'});

  final String apiBaseUrl;

  /// Where the Firebase Emulator Suite runs; only used with a `demo-` project (firebase_options.dart).
  final String firebaseEmulatorHost;

  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _firebaseEmulatorHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');

  /// Default backend address for local development: the Android emulator reaches the host
  /// machine at 10.0.2.2; web, desktop and the iOS simulator use localhost.
  factory AppConfig.fromEnvironment() {
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final devHost = isAndroid ? '10.0.2.2' : 'localhost';
    return AppConfig(
      apiBaseUrl: _apiBaseUrl.isNotEmpty ? _apiBaseUrl : 'http://$devHost:8080',
      firebaseEmulatorHost: _firebaseEmulatorHost.isNotEmpty ? _firebaseEmulatorHost : devHost,
    );
  }
}
