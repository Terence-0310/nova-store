import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../domain/models/user.dart';
import '../api/model/auth_api_models.dart';

/// Where the session lives between app launches: the tokens and the profile they belong to.
abstract interface class TokenStore {
  /// Current tokens, or null when signed out. Cached in memory after the first read.
  Future<AuthTokens?> read();

  Future<void> save(AuthTokens tokens);

  /// Last known profile of the signed-in account, so the app can open without a network connection.
  Future<User?> readUser();

  Future<void> saveUser(User user);

  /// Removes the tokens and the profile.
  Future<void> clear();
}

/// Tokens in the platform's secure storage: Android Keystore-backed encrypted storage,
/// iOS Keychain, WebCrypto on the web. Never plain SharedPreferences.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'nova.accessToken';
  static const _refreshKey = 'nova.refreshToken';
  static const _userKey = 'nova.user';

  final FlutterSecureStorage _storage;
  AuthTokens? _cache;
  bool _loaded = false;

  @override
  Future<AuthTokens?> read() async {
    if (_loaded) return _cache;
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    _cache = (access != null && refresh != null) ? AuthTokens(accessToken: access, refreshToken: refresh) : null;
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> save(AuthTokens tokens) async {
    _cache = tokens;
    _loaded = true;
    // The refresh token first: if the app is killed between the two writes, an old access token is
    // simply refreshed, while an old refresh token would look stolen to the backend.
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
    await _storage.write(key: _accessKey, value: tokens.accessToken);
  }

  @override
  Future<User?> readUser() async {
    final json = await _storage.read(key: _userKey);
    if (json == null) return null;
    try {
      return User.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } on FormatException catch (e) {
      debugPrint('Ignoring an unreadable saved profile: $e');
      return null;
    }
  }

  @override
  Future<void> saveUser(User user) => _storage.write(key: _userKey, value: jsonEncode(user.toJson()));

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _userKey);
  }
}
