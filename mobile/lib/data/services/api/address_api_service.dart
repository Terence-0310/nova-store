import '../../../domain/models/address.dart';
import '../../../utils/result.dart';
import 'api_client.dart';

/// REST calls of the address book: /api/v1/users/me/addresses (CRUD ↔ POST, GET, PUT, DELETE).
class AddressApiService {
  AddressApiService(this._client);

  static const _path = '/api/v1/users/me/addresses';

  final ApiClient _client;

  Future<Result<List<Address>>> list() => _client.get(
        _path,
        (data) => [for (final item in data as List<dynamic>) Address.fromJson(item as Map<String, dynamic>)],
      );

  Future<Result<Address>> create(AddressDraft draft, {required bool isDefault}) =>
      _client.post(_path, _parse, body: {...draft.toJson(), 'isDefault': isDefault});

  Future<Result<Address>> update(int id, AddressDraft draft) =>
      _client.put('$_path/$id', _parse, body: draft.toJson());

  Future<Result<Address>> makeDefault(int id) => _client.post('$_path/$id/default', _parse);

  Future<Result<void>> delete(int id) => _client.delete('$_path/$id');

  static Address _parse(dynamic data) => Address.fromJson(data as Map<String, dynamic>);
}
