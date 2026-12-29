import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../../../domain/models/shopping_item.dart';
import '../../../utils/result.dart';
import '../../services/firebase/firebase_session.dart';

/// "Things to buy", synchronised in real time. [accountId] is the Nova user id.
abstract interface class ShoppingListRepository {
  /// Newest first. Emits again on every change; errors are CloudException.
  Stream<List<ShoppingItem>> watch(String accountId);

  Future<Result<void>> add(String accountId, String name);

  Future<Result<void>> setDone(String accountId, String itemId, bool done);

  Future<Result<void>> remove(String accountId, String itemId);
}

/// Firebase Realtime Database: `shopping_lists/{uid}/{accountId}/{itemId}`.
/// Access is limited by firebase/database.rules.json, not by this class.
class RealtimeShoppingListRepository implements ShoppingListRepository {
  RealtimeShoppingListRepository(this._session);

  final FirebaseSession _session;

  Future<DatabaseReference> _list(String accountId) async =>
      FirebaseDatabase.instance.ref('shopping_lists/${await _session.uid()}/$accountId');

  @override
  Stream<List<ShoppingItem>> watch(String accountId) async* {
    try {
      final list = await _list(accountId);
      yield* list.onValue
          .map((event) => _parse(event.snapshot))
          .handleError((Object e) => throw cloudException(e));
    } catch (e) {
      throw cloudException(e);
    }
  }

  /// push() creates a key that grows with time, so sorting by key sorts by creation.
  @override
  Future<Result<void>> add(String accountId, String name) =>
      _write(accountId, (list) => list.push().set({'name': name, 'done': false, 'createdAt': ServerValue.timestamp}));

  /// update() changes only the given fields; set() would replace the whole node.
  @override
  Future<Result<void>> setDone(String accountId, String itemId, bool done) =>
      _write(accountId, (list) => list.child(itemId).update({'done': done}));

  @override
  Future<Result<void>> remove(String accountId, String itemId) =>
      _write(accountId, (list) => list.child(itemId).remove());

  Future<Result<void>> _write(String accountId, Future<void> Function(DatabaseReference list) action) async {
    try {
      await action(await _list(accountId)).timeout(cloudWriteTimeout);
      return const Result.ok(null);
    } on TimeoutException {
      return const Result.ok(null); // queued by the SDK until the connection is back
    } catch (e) {
      return Result.error(cloudException(e));
    }
  }

  static List<ShoppingItem> _parse(DataSnapshot snapshot) => [
        for (final child in snapshot.children)
          if (child.value case {'name': final String name, 'done': final bool done})
            ShoppingItem(id: child.key!, name: name, done: done),
      ]..sort((a, b) => b.id.compareTo(a.id));
}
