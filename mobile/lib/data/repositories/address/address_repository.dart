import 'package:flutter/foundation.dart';

import '../../../domain/models/address.dart';
import '../../../utils/result.dart';
import '../../services/api/address_api_service.dart';
import '../../services/api/api_exception.dart';
import '../../services/local/address_cache.dart';
import '../auth/auth_repository.dart';

/// Single source of truth for the address book.
abstract class AddressRepository extends ChangeNotifier {
  List<Address> get addresses;

  /// True when [addresses] is the copy saved on the device because the server could not be reached.
  bool get offline;

  Future<Result<void>> load();

  /// Creates an address, or updates address [id].
  Future<Result<void>> save(AddressDraft draft, {int? id, bool makeDefault = false});

  Future<Result<void>> makeDefault(int id);

  Future<Result<void>> delete(int id);
}

/// REST API + SQLite. Reading shows the local copy at once, then the server's answer replaces it.
/// Writing always goes to the server first: it owns the rules (10 addresses, exactly one default).
class AddressRepositoryImpl extends AddressRepository {
  AddressRepositoryImpl({
    required AuthRepository authRepository,
    required this._api,
    required this._cache,
  })  : _auth = authRepository {
    _auth.addListener(_onAuthChanged);
  }

  final AuthRepository _auth;
  final AddressApiService _api;
  final AddressCache _cache;

  List<Address> _addresses = const [];
  bool _offline = false;
  String? _ownerId;

  @override
  List<Address> get addresses => _addresses;

  @override
  bool get offline => _offline;

  @override
  Future<Result<void>> load() async {
    final userId = _auth.currentUser?.id;
    if (userId == null) return const Result.ok(null);
    if (_ownerId != userId) {
      _ownerId = userId;
      _set(await _readCache(userId), offline: _offline, forUser: userId);
    }

    switch (await _api.list()) {
      case Ok(:final value):
        if (!_isCurrent(userId)) return const Result.ok(null);
        _set(value, offline: false, forUser: userId);
        await _writeCache(userId, value);
        // Signed out while writing: the copy must not outlive the session.
        if (!_isCurrent(userId)) await _clearCache();
        return const Result.ok(null);
      case Error(:final error):
        final unreachable = error is ApiException &&
            (error.code == ApiException.networkError || error.code == ApiException.timeout);
        if (unreachable && _addresses.isNotEmpty) {
          _set(_addresses, offline: true, forUser: userId);
          return const Result.ok(null);
        }
        return Result.error(error);
    }
  }

  @override
  Future<Result<void>> save(AddressDraft draft, {int? id, bool makeDefault = false}) async {
    if (id == null) return _thenReload(await _api.create(draft, isDefault: makeDefault));
    final updated = await _api.update(id, draft);
    if (updated is Error<Address> || !makeDefault) return _thenReload(updated);
    return _thenReload(await _api.makeDefault(id));
  }

  @override
  Future<Result<void>> makeDefault(int id) async => _thenReload(await _api.makeDefault(id));

  @override
  Future<Result<void>> delete(int id) async => _thenReload(await _api.delete(id));

  /// The change is stored once the server accepted it; a failing reload does not undo that.
  Future<Result<void>> _thenReload(Result<void> result) async {
    if (result case Error(:final error)) return Result.error(error);
    await load();
    return const Result.ok(null);
  }

  bool _isCurrent(String userId) => _auth.currentUser?.id == userId;

  void _set(List<Address> addresses, {required bool offline, required String forUser}) {
    if (!_isCurrent(forUser)) return;
    _addresses = List.unmodifiable(addresses);
    _offline = offline;
    notifyListeners();
  }

  void _onAuthChanged() {
    if (_auth.status != AuthStatus.unauthenticated) return;
    _ownerId = null;
    _addresses = const [];
    _offline = false;
    notifyListeners();
    // Names and phone numbers do not stay on the device after a real sign-out. A failed session
    // restore (no network at startup) is not one: SignOutReason.none keeps the copy.
    if (_auth.signOutReason != SignOutReason.none) _clearCache();
  }

  // The cache is an optimisation: a storage failure must never break the feature.

  Future<List<Address>> _readCache(String userId) async {
    try {
      return await _cache.read(userId);
    } on Exception catch (e) {
      debugPrint('Address cache read failed: $e');
      return const [];
    }
  }

  Future<void> _writeCache(String userId, List<Address> addresses) async {
    try {
      await _cache.replace(userId, addresses);
    } on Exception catch (e) {
      debugPrint('Address cache write failed: $e');
    }
  }

  Future<void> _clearCache() async {
    try {
      await _cache.clear();
    } on Exception catch (e) {
      debugPrint('Address cache clear failed: $e');
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
