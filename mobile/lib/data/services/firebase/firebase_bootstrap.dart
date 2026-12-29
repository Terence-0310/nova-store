import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../../../firebase_options.dart';

/// Starts Firebase before the first frame: the real project, or the local emulators. Ports must match mobile/firebase.json
/// (Firestore is not on its usual 8080: that is the Nova backend).
abstract final class FirebaseBootstrap {
  static const authPort = 9099;
  static const firestorePort = 8085;
  static const databasePort = 9000;

  /// `demo-` ids never reach the cloud, so a test cannot write to the real project by mistake.
  static const _emulatorOptions = FirebaseOptions(
    apiKey: 'demo-key',
    appId: '1:1:android:1',
    messagingSenderId: '1',
    projectId: 'demo-nova',
    databaseURL: 'https://demo-nova-default-rtdb.firebaseio.com',
  );

  /// Returns false when Firebase cannot start; the rest of the app works without it.
  static Future<bool> initialize({required String emulatorHost}) async {
    try {
      final useEmulators = emulatorHost.isNotEmpty;
      await Firebase.initializeApp(
          options: useEmulators ? _emulatorOptions : DefaultFirebaseOptions.currentPlatform);
      if (useEmulators) {
        await FirebaseAuth.instance.useAuthEmulator(emulatorHost, authPort);
        FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, firestorePort);
        FirebaseDatabase.instance.useDatabaseEmulator(emulatorHost, databasePort);
      }
      return true;
    } catch (e) {
      // Plugins report failures as exceptions or errors depending on the platform.
      debugPrint('Firebase is not available: $e');
      return false;
    }
  }
}
