import '../../../domain/models/user.dart';
import '../../../utils/result.dart';
import '../../services/api/api_client.dart';
import '../../services/api/auth_api_service.dart';
import '../../services/api/model/auth_api_models.dart';
import '../../services/storage/token_store.dart';
import 'auth_repository.dart';

/// [AuthRepository] backed by the Nova backend and the device's secure storage.
class AuthRepositoryRemote extends AuthRepository {
  AuthRepositoryRemote({required ApiClient apiClient, required AuthApiService authApi, required TokenStore tokenStore})
      : _api = authApi,
        _tokens = tokenStore {
    apiClient.addSessionExpiredListener(_onSessionExpired);
  }

  final AuthApiService _api;
  final TokenStore _tokens;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  SignOutReason _signOutReason = SignOutReason.none;
  DateTime? _codeSentAt;

  @override
  AuthStatus get status => _status;

  @override
  User? get currentUser => _user;

  @override
  SignOutReason get signOutReason => _signOutReason;

  @override
  DateTime? get verificationCodeSentAt => _codeSentAt;

  @override
  Future<void> restoreSession() async {
    final tokens = await _tokens.read();
    if (tokens == null) {
      return _setSignedOut(SignOutReason.none);
    }
    // The saved profile opens the app at once, also without a network connection. The request below
    // then checks the session; the interceptor refreshes the tokens only if the server asks for it,
    // so a normal start does not rotate them.
    if (await _tokens.readUser() case final saved?) {
      _user = saved;
      _status = AuthStatus.authenticated;
      notifyListeners();
      await reloadUser();
      return;
    }
    // Signed in with version 1.1.0 or older, which did not save the profile.
    final result = await _api.me();
    if (_status != AuthStatus.unknown) return; // the session was rejected: _onSessionExpired ran
    switch (result) {
      case Ok(:final value):
        await _tokens.saveUser(value);
        _user = value;
        _status = AuthStatus.authenticated;
        notifyListeners();
      case Error():
        // Network failure: keep the stored tokens, the next start can still use them.
        _setSignedOut(SignOutReason.none);
    }
  }

  @override
  Future<Result<void>> login({required String email, required String password}) async {
    final result = await _api.login(email.trim(), password);
    return switch (result) {
      Ok(:final value) => _startSession(value).then((_) => const Result.ok(null)),
      Error(:final error) => Result.error(error),
    };
  }

  @override
  Future<Result<void>> register(RegisterRequest request) async {
    final result = await _api.register(request);
    return switch (result) {
      Ok(:final value) => _startSession(value, codeSent: true).then((_) => const Result.ok(null)),
      Error(:final error) => Result.error(error),
    };
  }

  @override
  Future<void> logout() async {
    final tokens = await _tokens.read();
    if (tokens != null) {
      await _api.logout(tokens.refreshToken); // best effort: signing out locally must always work
    }
    await _tokens.clear();
    _setSignedOut(SignOutReason.userRequested);
  }

  @override
  Future<Result<User>> reloadUser() async {
    final result = await _api.me();
    if (result case Ok(:final value)) {
      await _setUser(value);
    }
    return result;
  }

  @override
  Future<Result<CodeDispatch>> sendVerificationCode() async {
    final result = await _api.sendVerificationCode();
    if (result is Ok) {
      _codeSentAt = DateTime.now();
      notifyListeners();
    }
    return result;
  }

  @override
  Future<Result<User>> confirmEmail(String code) async {
    final result = await _api.confirmEmail(code.trim());
    if (result case Ok(:final value)) {
      await _setUser(value);
    }
    return result;
  }

  /// [codeSent]: registration — the backend has just emailed the first verification code.
  Future<void> _startSession(AuthResponse response, {bool codeSent = false}) async {
    await _tokens.save(response.tokens);
    await _tokens.saveUser(response.user);
    _user = response.user;
    _codeSentAt = codeSent ? DateTime.now() : null;
    _status = AuthStatus.authenticated;
    _signOutReason = SignOutReason.none;
    notifyListeners();
  }

  Future<void> _onSessionExpired() async {
    await _tokens.clear();
    _setSignedOut(SignOutReason.sessionExpired);
  }

  Future<void> _setUser(User user) async {
    if (_user?.id != user.id) return; // signed out (or switched account) while the request was running
    _user = user;
    notifyListeners();
    await _tokens.saveUser(user);
    if (_user == null) await _tokens.clear(); // signed out while writing
  }

  void _setSignedOut(SignOutReason reason) {
    _user = null;
    _codeSentAt = null;
    _status = AuthStatus.unauthenticated;
    _signOutReason = reason;
    notifyListeners();
  }
}
