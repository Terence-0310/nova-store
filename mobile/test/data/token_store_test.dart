import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_mobile/data/services/api/model/auth_api_models.dart';
import 'package:nova_mobile/data/services/storage/token_store.dart';

import '../testing/fakes.dart';

void main() {
  const old = AuthTokens(accessToken: 'a1', refreshToken: 'r1');
  late _Storage storage;

  setUp(() => storage = _Storage());

  test('tokens and profile survive an app restart; clear removes everything', () async {
    final store = SecureTokenStore(storage);
    await store.save(old);
    await store.saveUser(sampleUser(verified: true));

    final restarted = SecureTokenStore(storage);
    expect((await restarted.read())!.refreshToken, 'r1');
    expect(await restarted.readUser(), sampleUser(verified: true));

    await restarted.clear();
    expect(storage.values, isEmpty);
  });

  test('an app killed while saving keeps the new refresh token', () async {
    await SecureTokenStore(storage).save(old);
    storage.writesLeft = 1;

    await expectLater(SecureTokenStore(storage).save(const AuthTokens(accessToken: 'a2', refreshToken: 'r2')),
        throwsStateError);

    expect((await SecureTokenStore(storage).read())!.refreshToken, 'r2');
  });

  test('an unreadable saved profile is ignored', () async {
    storage.values['nova.user'] = '{"id":1}';
    expect(await SecureTokenStore(storage).readUser(), isNull);
    storage.values['nova.user'] = 'not json';
    expect(await SecureTokenStore(storage).readUser(), isNull);
  });
}

/// Secure storage in memory. Fails after [writesLeft] writes, like an app that gets killed.
class _Storage extends Fake implements FlutterSecureStorage {
  final Map<String, String> values = {};
  int writesLeft = 100;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>.value(values[key]);
      case #write:
        if (writesLeft-- == 0) return Future<void>.error(StateError('killed'));
        values[key!] = invocation.namedArguments[#value] as String;
        return Future<void>.value();
      case #delete:
        values.remove(key);
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}
