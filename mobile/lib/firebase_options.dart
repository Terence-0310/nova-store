import 'package:firebase_core/firebase_core.dart';

/// Firebase project of the app.
///
/// `demo-nova` is not a real project: ids starting with `demo-` only work with the local Firebase
/// Emulator Suite, so the app can be developed and tested without a Google account or any cost.
/// To use a real project run, in mobile/:
///
///     flutterfire configure --project=<project id>
///
/// which regenerates this file; the app then talks to the cloud (see FirebaseBootstrap).
abstract final class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: 'demo-key',
    appId: '1:1:android:1',
    messagingSenderId: '1',
    projectId: 'demo-nova',
    databaseURL: 'https://demo-nova-default-rtdb.firebaseio.com',
  );
}
