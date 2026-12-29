import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/support/support_chat_repository.dart';
import '../../../domain/models/chat_message.dart';
import '../../../utils/command.dart';

class SupportChatViewModel extends ChangeNotifier {
  SupportChatViewModel({required this._repository, required this._accountId}) {
    send = Command1<void, String>((text) => _repository.send(_accountId, text.trim()));
    connect();
  }

  static const maxLength = 1000; // same limit as firebase/firestore.rules

  final SupportChatRepository _repository;
  final String _accountId;
  StreamSubscription<List<ChatMessage>>? _subscription;

  late final Command1<void, String> send;

  /// Newest first; null while the first snapshot is loading.
  List<ChatMessage>? messages;
  Exception? error;

  void connect() {
    _subscription?.cancel();
    error = null;
    _subscription = _repository.watch(_accountId).listen(
      (value) {
        messages = value;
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

  @override
  void dispose() {
    _subscription?.cancel();
    send.dispose();
    super.dispose();
  }
}
