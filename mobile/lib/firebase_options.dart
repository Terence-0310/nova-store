import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase project `nova-store-hutech` (Singapore). Same shape as the file `flutterfire configure`
/// generates; values come from `firebase apps:sdkconfig`.
///
/// These values identify the project and are visible in every published app; they are not secrets.
/// Access is decided by the security rules in mobile/firebase/.
abstract final class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      _ => throw UnsupportedError('Firebase is not configured for $defaultTargetPlatform'),
    };
  }

  static const _projectId = 'nova-store-hutech';
  static const _senderId = '455625905132';
  static const _databaseUrl = 'https://nova-store-hutech-default-rtdb.asia-southeast1.firebasedatabase.app';
  static const _storageBucket = 'nova-store-hutech.firebasestorage.app';

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyDW16BBn54p_nDg7fM-HdJ5QJGSRoubxPY',
    appId: '1:455625905132:android:de452e846524bc004ae6c9',
    messagingSenderId: _senderId,
    projectId: _projectId,
    databaseURL: _databaseUrl,
    storageBucket: _storageBucket,
  );

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyBmuIRIniAR9fd4LndewxhmYIjO99gCkXA',
    appId: '1:455625905132:ios:a4b7415bca098f134ae6c9',
    messagingSenderId: _senderId,
    projectId: _projectId,
    databaseURL: _databaseUrl,
    storageBucket: _storageBucket,
    iosBundleId: 'com.nova.novaMobile',
  );

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyCT1mrSuLmghxwM7lx0PUCWHSQ6gYIOe7w',
    appId: '1:455625905132:web:655bd00043c320c44ae6c9',
    messagingSenderId: _senderId,
    projectId: _projectId,
    authDomain: 'nova-store-hutech.firebaseapp.com',
    databaseURL: _databaseUrl,
    storageBucket: _storageBucket,
  );
}
