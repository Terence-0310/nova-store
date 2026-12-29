import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:nova_mobile/data/repositories/address/address_repository.dart';
import 'package:nova_mobile/data/repositories/auth/auth_repository.dart';
import 'package:nova_mobile/data/repositories/shopping/shopping_list_repository.dart';
import 'package:nova_mobile/data/repositories/support/support_chat_repository.dart';
import 'package:nova_mobile/data/services/api/api_exception.dart';
import 'package:nova_mobile/data/services/api/model/auth_api_models.dart';
import 'package:nova_mobile/data/services/storage/token_store.dart';
import 'package:nova_mobile/domain/models/address.dart';
import 'package:nova_mobile/domain/models/chat_message.dart';
import 'package:nova_mobile/domain/models/shopping_item.dart';
import 'package:nova_mobile/domain/models/user.dart';
import 'package:nova_mobile/utils/result.dart';

// ------------------------------------------------------------------ sample data

Map<String, dynamic> userJson({bool verified = false, String email = 'an@example.com'}) => {
      'id': '01a23332-7414-7caa-ab95-f96827f7c442',
      'email': email,
      'fullName': 'Nguyễn Hoài An',
      'phone': null,
      'status': verified ? 'ACTIVE' : 'PENDING_VERIFICATION',
      'emailVerified': verified,
      'roles': ['CUSTOMER'],
      'createdAt': '2026-12-02T10:00:00Z',
    };

Map<String, dynamic> authJson({String access = 'access-1', String refresh = 'refresh-1', bool verified = false}) => {
      'tokenType': 'Bearer',
      'accessToken': access,
      'accessTokenExpiresAt': '2026-12-02T10:15:00Z',
      'refreshToken': refresh,
      'refreshTokenExpiresAt': '2027-01-01T10:00:00Z',
      'user': userJson(verified: verified),
    };

Map<String, dynamic> problemJson(int status, String code, String detail, [Map<String, dynamic> extra = const {}]) =>
    {'status': status, 'title': 'x', 'code': code, 'detail': detail, 'instance': '/x', 'timestamp': 'now', ...extra};

User sampleUser({bool verified = false}) => User.fromJson(userJson(verified: verified));

// ------------------------------------------------------------------ HTTP

/// A reply of the fake server.
class FakeReply {
  const FakeReply(this.status, [this.body]);

  /// Transport failure instead of an HTTP answer.
  const FakeReply.networkError()
      : status = -1,
        body = null;

  final int status;
  final Object? body;
}

/// In-memory HTTP server for Dio: lets tests exercise the real ApiClient, JSON parsing and
/// interceptors without a backend. Records every request.
class FakeHttpAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final Map<String, FutureOr<FakeReply> Function(RequestOptions request)> _routes = {};

  /// [method] + [path], e.g. `on('POST', '/api/v1/auth/login', (_) => FakeReply(200, {...}))`.
  void on(String method, String path, FutureOr<FakeReply> Function(RequestOptions request) handler) =>
      _routes['$method $path'] = handler;

  int count(String method, String path) => requests.where((r) => r.method == method && r.path == path).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final handler = _routes['${options.method} ${options.path}'];
    if (handler == null) {
      return ResponseBody.fromString('{"code":"NOT_FOUND","detail":"no route"}', 404, headers: _json);
    }
    final reply = await handler(options);
    if (reply.status == -1) {
      throw DioException.connectionError(requestOptions: options, reason: 'fake network error');
    }
    return ResponseBody.fromString(reply.body == null ? '' : jsonEncode(reply.body), reply.status,
        headers: reply.body == null ? {} : _json);
  }

  static const _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

// ------------------------------------------------------------------ storage

class InMemoryTokenStore implements TokenStore {
  InMemoryTokenStore([this.tokens, this.user]);

  AuthTokens? tokens;
  User? user;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens value) async => tokens = value;

  @override
  Future<User?> readUser() async => user;

  @override
  Future<void> saveUser(User value) async => user = value;

  @override
  Future<void> clear() async {
    tokens = null;
    user = null;
  }
}

// ------------------------------------------------------------------ repository

/// Fake [AuthRepository] for view-model and widget tests: outcomes are set by the test.
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({this._status = AuthStatus.unauthenticated, this._user});

  AuthStatus _status;
  User? _user;
  SignOutReason reason = SignOutReason.none;
  DateTime? codeSentAt;

  Result<void> loginResult = const Result.ok(null);
  Result<void> registerResult = const Result.ok(null);
  Result<CodeDispatch>? sendCodeResult;
  Result<User>? confirmResult;
  Completer<void>? loginGate; // when set, login waits for it (to observe "running")

  final List<String> calls = [];

  @override
  AuthStatus get status => _status;

  @override
  User? get currentUser => _user;

  @override
  SignOutReason get signOutReason => reason;

  @override
  DateTime? get verificationCodeSentAt => codeSentAt;

  void signIn(User user) {
    _user = user;
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  @override
  Future<void> restoreSession() async => calls.add('restore');

  @override
  Future<Result<void>> login({required String email, required String password}) async {
    calls.add('login:$email');
    await loginGate?.future;
    if (loginResult is Ok) signIn(sampleUser(verified: true));
    return loginResult;
  }

  @override
  Future<Result<void>> register(RegisterRequest request) async {
    calls.add('register:${request.email}');
    if (registerResult is Ok) {
      codeSentAt = DateTime.now(); // the backend emails the first code at registration
      signIn(sampleUser());
    }
    return registerResult;
  }

  @override
  Future<void> logout() async {
    calls.add('logout');
    _user = null;
    _status = AuthStatus.unauthenticated;
    reason = SignOutReason.userRequested;
    notifyListeners();
  }

  @override
  Future<Result<User>> reloadUser() async => Result.ok(_user!);

  @override
  Future<Result<CodeDispatch>> sendVerificationCode() async {
    calls.add('sendCode');
    if (sendCodeResult == null || sendCodeResult is Ok) codeSentAt = DateTime.now();
    return sendCodeResult ??
        Result.ok(CodeDispatch(
          sentTo: 'a***@example.com',
          expiresAt: DateTime.now().add(const Duration(minutes: 15)),
          resendAvailableAt: DateTime.now().add(const Duration(seconds: 60)),
        ));
  }

  @override
  Future<Result<User>> confirmEmail(String code) async {
    calls.add('confirm:$code');
    final result = confirmResult ?? Result.ok(_user!.copyWith(emailVerified: true, status: UserStatus.active));
    if (result case Ok(:final value)) {
      _user = value;
      notifyListeners();
    }
    return result;
  }
}

ApiException apiError(String code, {int status = 422, Map<String, Object?> properties = const {}}) =>
    ApiException(code: code, message: 'msg:$code', statusCode: status, properties: properties);

Map<String, dynamic> addressJson(int id, {String name = 'Nguyễn Hoài An', bool isDefault = false, String? label}) => {
      'id': id,
      'label': label,
      'recipientName': name,
      'recipientPhone': '0901234567',
      'province': 'TP. Hồ Chí Minh',
      'ward': 'Phường Thạnh Mỹ Tây',
      'addressLine': '475A Điện Biên Phủ',
      'isDefault': isDefault,
      'createdAt': '2026-12-02T10:00:00Z',
      'updatedAt': '2026-12-02T10:00:00Z',
    };

Address sampleAddress(int id, {bool isDefault = false}) => Address.fromJson(addressJson(id, isDefault: isDefault));

/// Address book kept in memory.
class FakeAddressRepository extends AddressRepository {
  FakeAddressRepository([List<Address> initial = const []]) : _addresses = List.of(initial);

  final List<Address> _addresses;
  Exception? failure;

  @override
  bool offline = false;

  @override
  List<Address> get addresses => List.unmodifiable(_addresses);

  Result<void> _done(void Function() change) {
    if (failure case final failure?) return Result.error(failure);
    change();
    notifyListeners();
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> load() async {
    await null; // like the real one, never notifies while the screen is being built
    return _done(() {});
  }

  @override
  Future<Result<void>> save(AddressDraft draft, {int? id, bool makeDefault = false}) async => _done(() {
        _addresses.removeWhere((a) => a.id == id);
        _addresses.add(Address(id: id ?? _addresses.length + 1, details: draft, isDefault: makeDefault));
      });

  @override
  Future<Result<void>> makeDefault(int id) async => _done(() {
        for (final (i, a) in _addresses.indexed.toList()) {
          _addresses[i] = Address(id: a.id, details: a.details, isDefault: a.id == id);
        }
      });

  @override
  Future<Result<void>> delete(int id) async => _done(() => _addresses.removeWhere((a) => a.id == id));
}

/// Realtime Database replacement: every write is pushed to the listeners.
class FakeShoppingListRepository implements ShoppingListRepository {
  final _changes = StreamController<List<ShoppingItem>>.broadcast();
  List<ShoppingItem> items = [];
  Exception? failure;

  Result<void> _write(List<ShoppingItem> value) {
    if (failure case final failure?) return Result.error(failure);
    _changes.add(items = value);
    return const Result.ok(null);
  }

  @override
  Stream<List<ShoppingItem>> watch(String accountId) async* {
    yield items;
    yield* _changes.stream;
  }

  @override
  Future<Result<void>> add(String accountId, String name) async =>
      _write([ShoppingItem(id: '${items.length}', name: name, done: false), ...items]);

  @override
  Future<Result<void>> setDone(String accountId, String itemId, bool done) async => _write([
        for (final i in items) i.id == itemId ? ShoppingItem(id: i.id, name: i.name, done: done) : i,
      ]);

  @override
  Future<Result<void>> remove(String accountId, String itemId) async =>
      _write(items.where((i) => i.id != itemId).toList());
}

/// Firestore replacement; [receive] simulates an answer from Nova Care.
class FakeSupportChatRepository implements SupportChatRepository {
  final _changes = StreamController<List<ChatMessage>>.broadcast();
  List<ChatMessage> messages = [];
  Exception? failure;
  Exception? watchFailure;

  void _push(String text, {required bool fromCustomer}) => _changes.add(messages = [
        ChatMessage(id: '${messages.length}', text: text, fromCustomer: fromCustomer, sentAt: DateTime(2026, 12, 29, 9)),
        ...messages,
      ]);

  void receive(String text) => _push(text, fromCustomer: false);

  @override
  Stream<List<ChatMessage>> watch(String accountId) async* {
    if (watchFailure case final failure?) throw failure;
    yield messages;
    yield* _changes.stream;
  }

  @override
  Future<Result<void>> send(String accountId, String text) async {
    if (failure case final failure?) return Result.error(failure);
    _push(text, fromCustomer: true);
    return const Result.ok(null);
  }
}
