import 'package:flutter/foundation.dart';

/// One message of the Nova Care support chat.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.fromCustomer,
    required this.sentAt,
    this.pending = false,
  });

  final String id;
  final String text;
  final bool fromCustomer;
  final DateTime sentAt;

  /// Written on this device but not confirmed by the server yet (e.g. offline).
  final bool pending;
}
