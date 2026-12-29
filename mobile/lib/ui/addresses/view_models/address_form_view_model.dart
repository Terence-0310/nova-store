import 'package:flutter/foundation.dart';

import '../../../data/repositories/address/address_repository.dart';
import '../../../data/services/api/api_exception.dart';
import '../../../domain/models/address.dart';
import '../../../utils/command.dart';

/// Creates an address, or edits [original].
class AddressFormViewModel extends ChangeNotifier {
  AddressFormViewModel({required AddressRepository repository, this.original}) {
    save = Command1<void, ({AddressDraft draft, bool makeDefault})>(
      (input) => repository.save(input.draft, id: original?.id, makeDefault: input.makeDefault),
    )..addListener(notifyListeners);
  }

  final Address? original;

  late final Command1<void, ({AddressDraft draft, bool makeDefault})> save;

  bool get isNew => original == null;

  /// Server-side validation message of one field, if any.
  String? fieldError(String field) => switch (save.exception) {
        ApiException(:final fieldErrors) => fieldErrors[field],
        _ => null,
      };

  @override
  void dispose() {
    save.dispose();
    super.dispose();
  }
}
