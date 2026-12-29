import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../domain/models/chat_message.dart';
import '../../../utils/result.dart';
import '../../services/firebase/firebase_session.dart';

/// Real-time support chat (Nova Care). [accountId] is the Nova user id.
abstract interface class SupportChatRepository {
  /// Newest first. Emits again on every change; errors are CloudException.
  Stream<List<ChatMessage>> watch(String accountId);

  Future<Result<void>> send(String accountId, String text);
}

/// Cloud Firestore: `support_chats/{uid}_{accountId}/messages/{messageId}`.
/// Access is limited by firebase/firestore.rules, not by this class.
class FirestoreSupportChatRepository implements SupportChatRepository {
  FirestoreSupportChatRepository(this._session);

  static const _pageSize = 100;

  final FirebaseSession _session;

  Future<CollectionReference<Map<String, dynamic>>> _messages(String accountId) async {
    final uid = await _session.uid();
    return FirebaseFirestore.instance.collection('support_chats').doc('${uid}_$accountId').collection('messages');
  }

  @override
  Stream<List<ChatMessage>> watch(String accountId) async* {
    try {
      final messages = await _messages(accountId);
      yield* messages
          .orderBy('sentAt', descending: true)
          .limit(_pageSize)
          .snapshots(includeMetadataChanges: true)
          .map((snapshot) => snapshot.docs.map(_fromDocument).toList())
          .handleError((Object e) => throw cloudException(e));
    } catch (e) {
      throw cloudException(e);
    }
  }

  @override
  Future<Result<void>> send(String accountId, String text) async {
    try {
      final messages = await _messages(accountId);
      await messages.add({
        'text': text,
        'sender': 'customer',
        'sentAt': FieldValue.serverTimestamp(), // the server's clock: the phone's may be wrong
      }).timeout(cloudWriteTimeout);
      return const Result.ok(null);
    } on TimeoutException {
      return const Result.ok(null); // queued; the message is shown as pending
    } catch (e) {
      return Result.error(cloudException(e));
    }
  }

  static ChatMessage _fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    return ChatMessage(
      id: document.id,
      text: data['text'] as String,
      fromCustomer: data['sender'] == 'customer',
      // Null until the server has set it.
      sentAt: (data['sentAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      pending: document.metadata.hasPendingWrites,
    );
  }
}
