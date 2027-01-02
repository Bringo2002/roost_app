import 'package:roost_app/services/chat_service.dart';
import 'package:roost_app/utils/chat_send_error.dart';
import 'package:roost_app/utils/pending_send_queue.dart';

/// Unsent messages, one queue per partner. It outlives the chat screen, so
/// leaving a conversation does not lose what has not been delivered. Held in
/// memory: closing the app still drops it.
class ChatOutbox {
  ChatOutbox._();

  static final Map<int, PendingSendQueue> _queues = {};

  /// The queue of messages to [partnerId].
  static PendingSendQueue forPartner(int partnerId) => _queues.putIfAbsent(
        partnerId,
        () => PendingSendQueue(
          send: (p) => ChatService.sendMessage(
            partnerId,
            p.text,
            replyToMessageId: p.replyToMessageId,
            nonce: p.nonce,
          ),
          errorText: chatSendErrorMessage,
        ),
      );

  /// Drops every unsent message, so none is shown or sent under the next
  /// account to sign in.
  static void clear() {
    for (final queue in _queues.values) {
      queue.dispose();
    }
    _queues.clear();
  }
}
