import 'package:firebase_auth/firebase_auth.dart';

import '../../../utils/cloud_exception.dart';

/// Anonymous Firebase identity of this device; security rules only let it reach its own data.
///
/// The Nova account itself stays in the Nova backend (JWT). Data is stored per Firebase uid *and*
/// Nova account, so two people sharing a phone do not see each other's data in the app.
class FirebaseSession {
  FirebaseSession({required this._available});

  final bool _available;
  Future<String>? _pending;

  /// Signs in on first use. Concurrent callers share one sign-in, so only one account is created.
  Future<String> uid() => _pending ??= _signIn().whenComplete(() => _pending = null);

  Future<String> _signIn() async {
    if (!_available) throw const CloudException('Tính năng này chưa sẵn sàng trên thiết bị.');
    final auth = FirebaseAuth.instance;
    if (auth.currentUser case final user?) {
      try {
        await user.reload();
        return user.uid;
      } on FirebaseAuthException catch (e) {
        const gone = {'user-not-found', 'user-token-expired', 'invalid-user-token', 'user-disabled'};
        if (!gone.contains(e.code)) return user.uid; // e.g. offline: cached data is still readable
        await auth.signOut();
      }
    }
    return (await auth.signInAnonymously()).user!.uid;
  }
}

/// How long a write waits for the server. After that it stays queued on the device by the Firebase
/// SDK, which sends it when the connection is back.
const cloudWriteTimeout = Duration(seconds: 3);

CloudException cloudException(Object error) => switch (error) {
      CloudException() => error,
      FirebaseException(code: 'permission-denied') => const CloudException('Bạn không có quyền thực hiện thao tác này.'),
      FirebaseException(code: 'network-request-failed' || 'unavailable') =>
        const CloudException('Không kết nối được Firebase. Kiểm tra mạng và thử lại.'),
      _ => const CloudException('Đã có lỗi xảy ra, vui lòng thử lại.'),
    };
