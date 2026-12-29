import 'package:flutter_test/flutter_test.dart';
import 'package:nova_mobile/data/repositories/address/address_repository.dart';
import 'package:nova_mobile/data/repositories/auth/auth_repository.dart';
import 'package:nova_mobile/data/services/api/address_api_service.dart';
import 'package:nova_mobile/data/services/api/api_client.dart';
import 'package:nova_mobile/data/services/api/api_exception.dart';
import 'package:nova_mobile/data/services/api/model/auth_api_models.dart';
import 'package:nova_mobile/data/services/local/address_cache.dart';
import 'package:nova_mobile/utils/result.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../testing/fakes.dart';

const _path = '/api/v1/users/me/addresses';

/// Real repository, API client and SQLite database (in memory); only the HTTP server is fake.
void main() {
  sqfliteFfiInit();

  late FakeHttpAdapter server;
  late FakeAuthRepository auth;
  late SqliteAddressCache cache;
  late AddressRepositoryImpl repository;
  final userId = sampleUser().id;

  AddressRepositoryImpl newRepository() => AddressRepositoryImpl(
        authRepository: auth,
        cache: cache,
        api: AddressApiService(ApiClient(
          baseUrl: 'http://api.test',
          tokenStore: InMemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r')),
          adapter: server,
        )),
      );

  setUp(() {
    server = FakeHttpAdapter();
    auth = FakeAuthRepository(status: AuthStatus.authenticated, user: sampleUser(verified: true));
    cache = SqliteAddressCache(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    repository = newRepository();
  });

  tearDown(() async {
    repository.dispose();
    await cache.close();
  });

  void serverReturns(List<Map<String, dynamic>> body) => server.on('GET', _path, (_) => FakeReply(200, body));

  test('load: shows the server list and stores it in SQLite in the same order', () async {
    serverReturns([addressJson(7, isDefault: true, label: 'Nhà'), addressJson(3)]);

    expect(await repository.load(), isA<Ok<void>>());

    expect(repository.addresses.map((a) => a.id), [7, 3]);
    final stored = await cache.read(userId);
    expect(stored.map((a) => a.id), [7, 3]);
    expect(stored.first.isDefault, isTrue);
    expect(stored.first.details.toJson(), repository.addresses.first.details.toJson());
  });

  test('offline: the stored copy is shown and flagged; back online the flag disappears', () async {
    await cache.replace(userId, [sampleAddress(1)]);
    server.on('GET', _path, (_) => const FakeReply.networkError());

    expect(await repository.load(), isA<Ok<void>>());
    expect(repository.addresses.single.id, 1);
    expect(repository.offline, isTrue);

    serverReturns([addressJson(1), addressJson(2)]);
    await repository.load();
    expect(repository.addresses, hasLength(2));
    expect(repository.offline, isFalse);
  });

  test('offline with nothing stored is an error', () async {
    server.on('GET', _path, (_) => const FakeReply.networkError());

    expect(await repository.load(), isA<Error<void>>());
  });

  test('another account on the same phone never sees the stored copy', () async {
    await cache.replace('someone-else', [sampleAddress(1)]);
    server.on('GET', _path, (_) => const FakeReply.networkError());

    expect(await repository.load(), isA<Error<void>>());
    expect(repository.addresses, isEmpty);
  });

  test('save: a new address is POSTed, then the list is reloaded', () async {
    server.on('POST', _path, (_) => FakeReply(201, addressJson(1)));
    serverReturns([addressJson(1, isDefault: true)]);

    await repository.save(sampleAddress(0).details, makeDefault: true);

    final body = server.requests.first.data as Map<String, dynamic>;
    expect(body['isDefault'], isTrue);
    expect(body['recipientName'], 'Nguyễn Hoài An');
    expect(repository.addresses.single.id, 1);
  });

  test('save: editing PUTs the content and changes the default separately', () async {
    server.on('PUT', '$_path/5', (_) => FakeReply(200, addressJson(5)));
    server.on('POST', '$_path/5/default', (_) => FakeReply(200, addressJson(5, isDefault: true)));
    serverReturns([addressJson(5, isDefault: true)]);

    expect(await repository.save(sampleAddress(5).details, id: 5, makeDefault: true), isA<Ok<void>>());

    expect(server.requests.map((r) => r.method), ['PUT', 'POST', 'GET']);
  });

  test('a rejected change is reported and leaves the list alone', () async {
    server.on('POST', _path, (_) => FakeReply(422, problemJson(422, 'ADDRESS_LIMIT_REACHED', 'Tối đa 10 địa chỉ')));

    final result = await repository.save(sampleAddress(0).details);

    expect(((result as Error).error as ApiException).code, 'ADDRESS_LIMIT_REACHED');
    expect(server.count('GET', _path), 0);
  });

  test('delete: 204 without a body is a success', () async {
    server.on('DELETE', '$_path/1', (_) => const FakeReply(204));
    serverReturns([]);

    expect(await repository.delete(1), isA<Ok<void>>());
  });

  test('logout erases the addresses from memory and from SQLite', () async {
    serverReturns([addressJson(1)]);
    await repository.load();

    await auth.logout();
    await pumpEventQueue();

    expect(repository.addresses, isEmpty);
    expect(await cache.read(userId), isEmpty);
  });

  test('a response arriving after logout is neither shown nor stored', () async {
    server.on('GET', _path, (_) async {
      await auth.logout();
      return FakeReply(200, [addressJson(1)]);
    });

    await repository.load();
    await pumpEventQueue();

    expect(repository.addresses, isEmpty);
    expect(await cache.read(userId), isEmpty);
  });
}
