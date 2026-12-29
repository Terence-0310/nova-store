import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/shopping/shopping_list_repository.dart';
import '../../../domain/models/shopping_item.dart';
import '../../../utils/command.dart';

class ShoppingListViewModel extends ChangeNotifier {
  ShoppingListViewModel({required this._repository, required this._accountId}) {
    add = Command1<void, String>((name) => _repository.add(_accountId, name.trim()));
    toggle = Command1<void, ShoppingItem>((item) => _repository.setDone(_accountId, item.id, !item.done));
    remove = Command1<void, ShoppingItem>((item) => _repository.remove(_accountId, item.id));
    connect();
  }

  static const maxLength = 100; // same limit as firebase/database.rules.json

  final ShoppingListRepository _repository;
  final String _accountId;
  StreamSubscription<List<ShoppingItem>>? _subscription;

  late final Command1<void, String> add;
  late final Command1<void, ShoppingItem> toggle;
  late final Command1<void, ShoppingItem> remove;

  /// Null while the first snapshot is loading.
  List<ShoppingItem>? items;
  Exception? error;

  int get remaining => items?.where((item) => !item.done).length ?? 0;

  void connect() {
    _subscription?.cancel();
    error = null;
    _subscription = _repository.watch(_accountId).listen(
      (value) {
        items = value;
        error = null;
        notifyListeners();
      },
      onError: (Object e) {
        error = e is Exception ? e : Exception('$e');
        notifyListeners();
      },
    );
    notifyListeners();
  }

  /// Takes a deleted item off the screen without waiting for the next snapshot.
  void hide(ShoppingItem item) {
    items = [...?items?.where((other) => other.id != item.id)];
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    add.dispose();
    toggle.dispose();
    remove.dispose();
    super.dispose();
  }
}
