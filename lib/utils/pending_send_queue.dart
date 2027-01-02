import 'package:flutter/foundation.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/services/encryption_service.dart';

/// Where an unconfirmed outgoing message currently stands.
enum PendingStatus { sending, failed }

/// A text message the user has sent that the server has not confirmed yet.
class PendingMessage {
  PendingMessage({
    required this.localId,
    required this.text,
    this.replyToMessageId,
  });

  /// Identifies this item locally; never sent to the server.
  final int localId;

  /// The text exactly as the user typed it (trimmed).
  final String text;

  /// The message being replied to, if any.
  final int? replyToMessageId;

  /// The same on every attempt, which is how the server recognises a retry.
  final List<int> nonce = EncryptionService.newNonce();

  PendingStatus status = PendingStatus.sending;

  /// Why the last attempt failed. Only set while [status] is failed.
  String? error;
}

/// Delivers outgoing text messages one at a time, in the order they were
/// added, and keeps the ones that fail so the user can retry or discard them.
///
/// A failed message stays in [items] with its text intact, so a bad
/// connection never costs the user what they typed.
class PendingSendQueue extends ChangeNotifier {
  /// [send] performs one delivery; it throws, or returns null, on failure.
  /// [errorText] turns a thrown error into the text shown to the user.
  PendingSendQueue({
    required Future<Message?> Function(PendingMessage) send,
    this.onSent,
    required String Function(Object) errorText,
  })  : _send = send,
        _errorText = errorText;

  static const String _notConfirmed = 'The message was not sent. Please try again.';

  final Future<Message?> Function(PendingMessage) _send;
  final String Function(Object) _errorText;

  /// Receives each message the server confirmed. Set by the screen showing
  /// the conversation, and null while none is.
  void Function(Message)? onSent;

  final List<PendingMessage> _items = [];
  Future<void>? _tail;
  int _nextId = 1;
  bool _disposed = false;

  /// The unconfirmed messages, oldest first.
  List<PendingMessage> get items => List.unmodifiable(_items);

  /// Queues [text] for delivery and returns the pending item.
  PendingMessage add(String text, {int? replyToMessageId}) {
    final item = PendingMessage(
      localId: _nextId++,
      text: text,
      replyToMessageId: replyToMessageId,
    );
    _items.add(item);
    _enqueue(item);
    notifyListeners();
    return item;
  }

  /// Tries a failed message again. Does nothing for any other item.
  void retry(int localId) {
    final item = _find(localId);
    if (item == null || item.status != PendingStatus.failed) return;
    item.status = PendingStatus.sending;
    item.error = null;
    _enqueue(item);
    notifyListeners();
  }

  /// Removes a message from the queue. A message that is still being
  /// delivered cannot be discarded.
  void discard(int localId) {
    final item = _find(localId);
    if (item == null || item.status == PendingStatus.sending) return;
    _items.remove(item);
    notifyListeners();
  }

  PendingMessage? _find(int localId) {
    for (final item in _items) {
      if (item.localId == localId) return item;
    }
    return null;
  }

  void _enqueue(PendingMessage item) {
    _tail = (_tail ?? Future<void>.value()).then((_) => _deliver(item));
  }

  Future<void> _deliver(PendingMessage item) async {
    // A disposed queue belongs to an account that has signed out.
    if (_disposed) return;
    Message? sent;
    String? failure;
    try {
      sent = await _send(item);
      if (sent == null) failure = _notConfirmed;
    } catch (e) {
      failure = _errorText(e);
    }
    if (_disposed) return;
    if (sent != null) {
      _items.remove(item);
      onSent?.call(sent);
    } else {
      item.status = PendingStatus.failed;
      item.error = failure;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
