import 'package:flutter/foundation.dart';

/// One line of the customer's shopping list.
@immutable
class ShoppingItem {
  const ShoppingItem({required this.id, required this.name, required this.done});

  final String id;
  final String name;
  final bool done;
}
