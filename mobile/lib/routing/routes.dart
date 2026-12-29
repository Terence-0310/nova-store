/// Route paths, in one place so screens never hard-code strings.
abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const home = '/';
  static const addresses = '/addresses';
  static const addressForm = '/addresses/form';
  static const shopping = '/shopping';
  static const support = '/support';

  /// Reachable without a session.
  static const public = {login, register};
}
