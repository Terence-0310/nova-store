import 'package:flutter/foundation.dart';

import '../../../data/repositories/address/address_repository.dart';
import '../../../domain/models/address.dart';
import '../../../utils/command.dart';

class AddressesViewModel extends ChangeNotifier {
  AddressesViewModel({required this._repository}) {
    _repository.addListener(notifyListeners);
    load = Command0<void>(_repository.load)..addListener(notifyListeners);
    makeDefault = Command1<void, int>(_repository.makeDefault);
    delete = Command1<void, int>(_repository.delete);
  }

  final AddressRepository _repository;

  late final Command0<void> load;
  late final Command1<void, int> makeDefault;
  late final Command1<void, int> delete;

  List<Address> get addresses => _repository.addresses;

  bool get offline => _repository.offline;

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    load.dispose();
    makeDefault.dispose();
    delete.dispose();
    super.dispose();
  }
}
