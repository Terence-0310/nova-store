import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nova_mobile/data/repositories/auth/auth_repository.dart';
import 'package:nova_mobile/data/repositories/auth/auth_repository_remote.dart';
import 'package:nova_mobile/data/services/api/api_client.dart';
import 'package:nova_mobile/data/services/api/api_exception.dart';
import 'package:nova_mobile/data/services/api/auth_api_service.dart';
import 'package:nova_mobile/data/services/api/model/auth_api_models.dart';
import 'package:nova_mobile/domain/models/user.dart';
import 'package:nova_mobile/utils/result.dart';

import '../testing/fakes.dart';

void main() {
  late FakeHttpAdapter server;
  late InMemoryTokenStore tokens;
  late AuthRepositoryRemote repository;
  late int notifications;

  void build([AuthTokens? stored, User? user]) {
    server = FakeHttpAdapter();
    tokens = InMemoryTokenStore(stored, user);
    final client = ApiClient(baseUrl: 'http://api.test', tokenStore: tokens, adapter: server);
    repository = AuthRepositoryRemote(apiClient: client, authApi: AuthApiService(client), tokenStore: tokens);
    notifications = 0;
    repository.addListener(() => notifications++);
  }

  /// The access token has expired and the server refuses to renew the session.
  void rejectSession() {
    server.on('GET', '/api/v1/users/me', (_) => FakeReply(401, problemJson(401, 'UNAUTHORIZED', 'x')));
    server.on('POST', '/api/v1/auth/refresh',
        (_) => FakeReply(401, problemJson(401, 'INVALID_REFRESH_TOKEN', 'Phiên không hợp lệ')));
  }

  const stored = AuthTokens(accessToken: 'old-access', refreshToken: 'old-refresh');

  group('restoreSession', () {
    test('without saved tokens the user is signed out', () async {
      build();
      await repository.restoreSession();

      expect(repository.status, AuthStatus.unauthenticated);
      expect(server.requests, isEmpty);
    });

    test('opens with the saved profile and does not rotate the tokens', () async {
      build(stored, sampleUser());
      server.on('GET', '/api/v1/users/me', (_) => FakeReply(200, userJson(verified: true)));

      final restoring = repository.restoreSession();
      await pumpEventQueue(times: 3);
      expect(repository.isAuthenticated, isTrue);
      await restoring;

      expect(repository.currentUser!.emailVerified, isTrue, reason: 'updated from the server');
      expect(tokens.user!.emailVerified, isTrue);
      expect(server.count('POST', '/api/v1/auth/refresh'), 0);
      expect(tokens.tokens, same(stored));
    });

    test('no network at startup: signed in with the saved profile', () async {
      build(stored, sampleUser(verified: true));
      server.on('GET', '/api/v1/users/me', (_) => const FakeReply.networkError());

      await repository.restoreSession();

      expect(repository.status, AuthStatus.authenticated);
      expect(repository.currentUser, sampleUser(verified: true));
      expect(tokens.tokens, isNotNull);
    });

    test('an expired access token is refreshed', () async {
      build(stored, sampleUser());
      server.on('GET', '/api/v1/users/me', (request) => request.headers['Authorization'] == 'Bearer a2'
          ? FakeReply(200, userJson(verified: true))
          : FakeReply(401, problemJson(401, 'UNAUTHORIZED', 'x')));
      server.on('POST', '/api/v1/auth/refresh', (_) => FakeReply(200, authJson(access: 'a2', refresh: 'r2')));

      await repository.restoreSession();

      expect(repository.status, AuthStatus.authenticated);
      expect(tokens.tokens!.refreshToken, 'r2');
      expect(server.count('POST', '/api/v1/auth/refresh'), 1);
    });

    test('a revoked session is wiped and the reason is shown', () async {
      build(stored, sampleUser());
      rejectSession();

      await repository.restoreSession();

      expect(repository.status, AuthStatus.unauthenticated);
      expect(repository.signOutReason, SignOutReason.sessionExpired);
      expect(tokens.tokens, isNull);
      expect(tokens.user, isNull);
    });

    test('after an update from 1.1.0 (no saved profile) the profile is loaded and saved', () async {
      build(stored);
      server.on('GET', '/api/v1/users/me', (_) => FakeReply(200, userJson(verified: true)));

      await repository.restoreSession();

      expect(repository.status, AuthStatus.authenticated);
      expect(tokens.user, sampleUser(verified: true));
      expect(notifications, 1);
    });

    test('no saved profile and no network: signed out for now, but the tokens are kept', () async {
      build(stored);
      server.on('GET', '/api/v1/users/me', (_) => const FakeReply.networkError());

      await repository.restoreSession();

      expect(repository.status, AuthStatus.unauthenticated);
      expect(tokens.tokens, isNotNull);
    });

    test('no saved profile and a revoked session: wiped, with the reason', () async {
      build(stored);
      rejectSession();

      await repository.restoreSession();

      expect(repository.signOutReason, SignOutReason.sessionExpired);
      expect(tokens.tokens, isNull);
    });

    test('signing out while the profile is loading stays signed out', () async {
      build(stored, sampleUser());
      final reply = Completer<FakeReply>();
      server.on('GET', '/api/v1/users/me', (_) => reply.future);
      server.on('POST', '/api/v1/auth/logout', (_) => const FakeReply(204));

      final restoring = repository.restoreSession();
      await pumpEventQueue();
      await repository.logout();
      reply.complete(FakeReply(200, userJson()));
      await restoring;

      expect(repository.status, AuthStatus.unauthenticated);
      expect(repository.currentUser, isNull);
      expect(tokens.user, isNull);
    });
  });

  group('login / register / logout', () {
    test('login stores the tokens and exposes the user', () async {
      build();
      server.on('POST', '/api/v1/auth/login', (_) => FakeReply(200, authJson(verified: true)));

      final result = await repository.login(email: '  an@example.com ', password: 'Secret123');

      expect(result, isA<Ok>());
      expect(repository.isAuthenticated, isTrue);
      expect(repository.currentUser!.email, 'an@example.com');
      expect(tokens.tokens!.accessToken, 'access-1');
      expect(server.requests.single.data, containsPair('email', 'an@example.com'));
    });

    test('a failed login keeps the user signed out and returns the server error', () async {
      build();
      server.on('POST', '/api/v1/auth/login',
          (_) => FakeReply(401, problemJson(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu không đúng')));

      final result = await repository.login(email: 'an@example.com', password: 'wrong');

      expect(((result as Error).error as ApiException).code, 'INVALID_CREDENTIALS');
      expect(repository.isAuthenticated, isFalse);
      expect(tokens.tokens, isNull);
    });

    test('register signs the new, unverified user in', () async {
      build();
      server.on('POST', '/api/v1/auth/register', (_) => FakeReply(201, authJson()));

      await repository.register(const RegisterRequest(email: 'an@example.com', password: 'Secret123', fullName: 'An'));

      expect(repository.isAuthenticated, isTrue);
      expect(repository.currentUser!.emailVerified, isFalse);
      expect(server.requests.single.data, isNot(contains('phone')));
    });

    test('logout revokes the session on the server and wipes the device', () async {
      build(stored);
      server.on('POST', '/api/v1/auth/logout', (_) => const FakeReply(204));

      await repository.logout();

      expect(server.requests.single.data, {'refreshToken': 'old-refresh'});
      expect(tokens.tokens, isNull);
      expect(repository.status, AuthStatus.unauthenticated);
      expect(repository.signOutReason, SignOutReason.userRequested);
    });

    test('logout still signs out locally when the server is unreachable', () async {
      build(stored);
      server.on('POST', '/api/v1/auth/logout', (_) => const FakeReply.networkError());

      await repository.logout();

      expect(tokens.tokens, isNull);
      expect(repository.status, AuthStatus.unauthenticated);
    });
  });

  test('registration records that a verification code was emailed; a plain login does not', () async {
    build();
    server.on('POST', '/api/v1/auth/register', (_) => FakeReply(201, authJson()));
    server.on('POST', '/api/v1/auth/login', (_) => FakeReply(200, authJson()));
    server.on('POST', '/api/v1/auth/logout', (_) => const FakeReply(204));

    await repository.register(const RegisterRequest(email: 'an@example.com', password: 'Secret123', fullName: 'An'));
    expect(repository.verificationCodeSentAt, isNotNull);

    await repository.logout();
    expect(repository.verificationCodeSentAt, isNull);

    await repository.login(email: 'an@example.com', password: 'Secret123');
    expect(repository.verificationCodeSentAt, isNull);
  });

  test('confirmEmail replaces the user with the verified one', () async {
    build(stored);
    server.on('GET', '/api/v1/users/me', (_) => FakeReply(200, userJson()));
    server.on('POST', '/api/v1/users/me/email-verification/confirm', (_) => FakeReply(200, userJson(verified: true)));
    await repository.restoreSession();

    await repository.confirmEmail(' 123456 ');

    expect(repository.currentUser!.emailVerified, isTrue);
    expect(server.requests.last.data, {'code': '123456'});
  });

  test('when the interceptor reports an expired session the user is signed out with the reason', () async {
    build();
    server.on('POST', '/api/v1/auth/login', (_) => FakeReply(200, authJson()));
    await repository.login(email: 'an@example.com', password: 'Secret123');
    rejectSession();

    await repository.reloadUser();

    expect(repository.status, AuthStatus.unauthenticated);
    expect(repository.signOutReason, SignOutReason.sessionExpired);
    expect(tokens.tokens, isNull);
  });
}
