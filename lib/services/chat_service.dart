import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/encryption_service.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/models/conversation_summary.dart';

/// Raw file size cap before encryption/base64 (~5MB). Kept in sync with
/// the backend's MAX_ATTACHMENT_BASE64_CHARS.
const int kMaxAttachmentBytes = 5 * 1024 * 1024;

class _CachedAttachment {
  _CachedAttachment({
    required this.bytes,
    this.fileName,
    this.mimeType,
    this.sizeBytes,
  });

  final Uint8List bytes;
  final String? fileName;
  final String? mimeType;
  final int? sizeBytes;
}

class ChatService {
  /// Decrypted content/attachments, cached by message id. Chat history is
  /// re-fetched in full on every 5-second poll, but a given message's
  /// content never changes once sent -- without this cache, every poll
  /// would re-decrypt every message and re-download every attachment
  /// from R2 from scratch, which both wastes bandwidth and, for images,
  /// visibly "flickers" the UI as a fresh byte array gets re-decoded into
  /// a new image every few seconds even though nothing changed.
  /// Text keeps the nonce it was decrypted from: an edit changes the nonce.
  static final Map<int, ({String? nonce, String text})> _decryptedContentCache = {};
  static final Map<int, _CachedAttachment> _decryptedAttachmentCache = {};

  static Future<List<User>> getActiveChats() async {
    final response = await ApiService.get('/api/chat/active');
    if (response is List) {
      return response.map((json) => User.fromJson(json)).toList();
    }
    return [];
  }

  /// Fetches conversation summaries with last-message ciphertext and
  /// unread counts. The caller must decrypt the preview text locally.
  static Future<List<ConversationSummary>> getConversations() async {
    final response = await ApiService.get('/api/chat/conversations');
    if (response is List) {
      return response
          .map((json) => ConversationSummary.fromJson(json))
          .toList();
    }
    return [];
  }

  /// Fetches a single user's current profile -- used to refresh a chat
  /// partner's online/last-seen status independently of message history.
  static Future<User?> getUserProfile(int userId) async {
    try {
      final response = await ApiService.get('/api/users/$userId');
      if (response is Map<String, dynamic>) {
        return User.fromJson(response);
      }
    } catch (e) {
      debugPrint('ChatService: failed to refresh profile for user $userId: $e');
    }
    return null;
  }

  /// Page size used for the initial load and "load earlier messages".
  /// Kept in sync with the backend's DEFAULT_HISTORY_PAGE_SIZE.
  static const int kHistoryPageSize = 30;

  /// Fetches chat history with [userId] and decrypts every message (and any
  /// attachment) in place before returning -- callers always receive
  /// plaintext, never ciphertext. Reuses cached results for messages
  /// already decrypted on a previous call.
  ///
  /// Exactly one of [beforeId]/[afterId] should be passed:
  /// - [afterId]: returns only messages newer than it (used by the polling
  ///   loop, so each poll fetches just what's new instead of the whole
  ///   conversation).
  /// - [beforeId]: returns up to [limit] messages older than it (used for
  ///   "load earlier messages" when the user scrolls to the top).
  /// - neither: returns the most recent [limit] messages (initial load).
  static Future<List<Message>> getChatHistory(
    int userId, {
    int? beforeId,
    int? afterId,
    int limit = kHistoryPageSize,
  }) async {
    // Attachments are left out of the response and fetched one by one by
    // loadAttachments, so opening a chat never waits on every photo in it.
    final params = <String, String>{'limit': '$limit', 'inlineAttachments': 'false'};
    if (afterId != null) params['afterId'] = '$afterId';
    if (beforeId != null) params['beforeId'] = '$beforeId';
    final query = params.entries.map((e) => '${e.key}=${e.value}').join('&');

    final response = await ApiService.get('/api/chat/history/$userId?$query');
    if (response is! List) return [];

    // Opening a conversation: the partner may have a new key since last time,
    // and anything encrypted with the old one would be unreadable to them.
    if (beforeId == null && afterId == null) {
      EncryptionService.forgetPartnerKey(userId);
    }

    final messages = response.map((json) => Message.fromJson(json)).toList();
    for (final message in messages) {
      final cached = _decryptedContentCache[message.id];
      if (cached != null && cached.nonce == message.nonce) {
        message.content = cached.text;
      } else if (message.content.isNotEmpty || message.nonce != null) {
        message.content = await EncryptionService.decryptFrom(
          userId,
          message.content,
          message.nonce,
        );
        // A failure is not cached, so the next load tries again.
        if (!EncryptionService.isPlaceholder(message.content)) {
          _decryptedContentCache[message.id] = (nonce: message.nonce, text: message.content);
        }
      }

      if (message.hasAttachment) {
        final cached = _decryptedAttachmentCache[message.id];
        if (cached != null) {
          message.attachmentBytes = cached.bytes;
          message.attachmentFileName = cached.fileName;
          message.attachmentMimeType = cached.mimeType;
          message.attachmentSizeBytes = cached.sizeBytes;
        } else if (message.attachmentData != null && message.attachmentData!.isNotEmpty) {
          // A server that ignores inlineAttachments still sends the bytes.
          await _decryptAttachment(message, userId);
          if (message.attachmentBytes != null) {
            _decryptedAttachmentCache[message.id] = _CachedAttachment(
              bytes: message.attachmentBytes!,
              fileName: message.attachmentFileName,
              mimeType: message.attachmentMimeType,
              sizeBytes: message.attachmentSizeBytes,
            );
          }
        } else {
          await _decryptAttachmentMeta(message, userId);
        }
      }
    }
    return messages;
  }

  /// How many attachments are downloaded at the same time.
  static const int _attachmentFetchConcurrency = 3;

  /// Downloads in progress, by message id, so two callers asking for the same
  /// attachment share one request.
  static final Map<int, Future<void>> _attachmentFetches = {};

  /// Replaces the decryption step in tests, which have no real key pair.
  @visibleForTesting
  static Future<List<int>?> Function(int otherUserId, String content, String nonce)?
      decryptBytesOverride;

  /// Downloads and decrypts the attachment of every message in [messages]
  /// that does not have its bytes yet, newest first, a few at a time.
  /// [messages] is expected oldest first, like [getChatHistory] returns it.
  ///
  /// Each message is updated in place and [onChanged] is called after each
  /// one finishes, so the screen can show attachments as they arrive. A
  /// message that cannot be loaded gets [Message.attachmentLoadFailed] set.
  static Future<void> loadAttachments(
    List<Message> messages,
    int partnerId, {
    void Function()? onChanged,
  }) async {
    final pending = messages
        .where((m) => m.hasAttachment && m.attachmentBytes == null && !m.attachmentLoadFailed)
        .toList()
        .reversed
        .toList();
    if (pending.isEmpty) return;

    var next = 0;
    Future<void> worker() async {
      while (next < pending.length) {
        final message = pending[next++];
        await _loadAttachment(message, partnerId);
        onChanged?.call();
      }
    }

    await Future.wait(
      List.generate(min(_attachmentFetchConcurrency, pending.length), (_) => worker()),
    );
  }

  static Future<void> _loadAttachment(Message message, int partnerId) async {
    if (_applyCachedAttachment(message)) return;
    await (_attachmentFetches[message.id] ??= _fetchAttachment(message, partnerId).whenComplete(() {
      // A block body: returning remove()'s value, the future itself, would
      // make it wait on itself forever.
      _attachmentFetches.remove(message.id);
    }));
    // A second Message object for the same id (after a refresh) shared the
    // request but was not the one filled in.
    _applyCachedAttachment(message);
  }

  static bool _applyCachedAttachment(Message message) {
    final cached = _decryptedAttachmentCache[message.id];
    if (cached == null) return false;
    message.attachmentBytes = cached.bytes;
    message.attachmentFileName = cached.fileName;
    message.attachmentMimeType = cached.mimeType;
    message.attachmentSizeBytes = cached.sizeBytes;
    return true;
  }

  static Future<void> _fetchAttachment(Message message, int partnerId) async {
    try {
      final stored = await ApiService.getBytes('/api/chat/${message.id}/attachment');
      final decrypt = decryptBytesOverride ?? EncryptionService.decryptBytesFrom;
      final bytes = await decrypt(partnerId, base64Encode(stored), message.attachmentNonce!);
      if (bytes == null) {
        debugPrint('ChatService: could not decrypt the attachment of message ${message.id}');
        message.attachmentLoadFailed = true;
        return;
      }
      final plain = Uint8List.fromList(bytes);
      message.attachmentBytes = plain;
      _decryptedAttachmentCache[message.id] = _CachedAttachment(
        bytes: plain,
        fileName: message.attachmentFileName,
        mimeType: message.attachmentMimeType,
        sizeBytes: message.attachmentSizeBytes,
      );
    } catch (e) {
      debugPrint('ChatService: failed to load the attachment of message ${message.id}: $e');
      message.attachmentLoadFailed = true;
    }
  }

  /// Decrypts only the small description of an attachment (name, type and
  /// size), which is all a message needs before its bytes arrive.
  static Future<void> _decryptAttachmentMeta(Message message, int otherUserId) async {
    try {
      final metaJson = await EncryptionService.decryptFrom(
        otherUserId,
        message.attachmentMeta!,
        message.attachmentMetaNonce,
      );
      final meta = jsonDecode(metaJson) as Map<String, dynamic>;
      message.attachmentFileName = meta['name'] as String?;
      message.attachmentMimeType = meta['mimeType'] as String?;
      message.attachmentSizeBytes = (meta['size'] as num?)?.toInt();
    } catch (e) {
      debugPrint('ChatService: could not read the attachment details of message ${message.id}: $e');
      message.attachmentLoadFailed = true;
    }
  }

  static Future<void> _decryptAttachment(Message message, int otherUserId) async {
    try {
      final metaJson = await EncryptionService.decryptFrom(
        otherUserId,
        message.attachmentMeta!,
        message.attachmentMetaNonce,
      );
      final meta = jsonDecode(metaJson) as Map<String, dynamic>;
      message.attachmentFileName = meta['name'] as String?;
      message.attachmentMimeType = meta['mimeType'] as String?;
      message.attachmentSizeBytes = (meta['size'] as num?)?.toInt();

      final bytes = await EncryptionService.decryptBytesFrom(
        otherUserId,
        message.attachmentData!,
        message.attachmentNonce!,
      );
      if (bytes != null) {
        message.attachmentBytes = Uint8List.fromList(bytes);
      }
    } catch (e) {
      // Leave attachment fields null; the UI shows a "couldn't load
      // attachment" state when attachmentBytes is null but hasAttachment
      // is true.
      debugPrint('ChatService: could not decrypt the attachment of message ${message.id}: $e');
      message.attachmentLoadFailed = true;
    }
  }

  /// Encrypts [content] for [recipientId] end-to-end, sends it, and
  /// returns a [Message] with the original plaintext already attached
  /// (no need to round-trip a decrypt for a message we just wrote).
  ///
  /// Throws [RecipientKeyUnavailableException] if the recipient hasn't
  /// enabled secure messaging yet.
  ///
  /// [replyToMessageId] optionally references the ID of a message being
  /// replied to.
  ///
  /// A retry of a message passes the [nonce] of the first attempt, so that a
  /// server which already saved it returns that one instead of a second copy.
  static Future<Message?> sendMessage(
    int recipientId,
    String content, {
    int? replyToMessageId,
    List<int>? nonce,
  }) async {
    final encrypted = await EncryptionService.encryptFor(recipientId, content, nonce: nonce);
    final payload = <String, dynamic>{
      'recipientId': recipientId,
      'content': encrypted.content,
      'nonce': encrypted.nonce,
    };
    if (replyToMessageId != null) {
      payload['replyToMessageId'] = replyToMessageId;
    }

    final response = await ApiService.post('/api/chat', payload);
    if (response == null) return null;

    final message = Message.fromJson(response);
    message.content = content;
    _decryptedContentCache[message.id] = (nonce: message.nonce, text: content);
    return message;
  }

  /// Encrypts [fileBytes] (and an optional [caption]) for [recipientId],
  /// sends it as an attachment, and returns a Message with the plaintext
  /// caption and decrypted attachment fields already populated.
  ///
  /// Throws [RecipientKeyUnavailableException] if the recipient hasn't
  /// enabled secure messaging yet, or [ArgumentError] if the file exceeds
  /// [kMaxAttachmentBytes].
  static Future<Message?> sendAttachment(
    int recipientId, {
    required String fileName,
    required String mimeType,
    required Uint8List fileBytes,
    String? caption,
    int? replyToMessageId,
  }) async {
    if (fileBytes.length > kMaxAttachmentBytes) {
      throw ArgumentError('Attachment is too large (max ${kMaxAttachmentBytes ~/ (1024 * 1024)}MB)');
    }

    final payload = <String, dynamic>{'recipientId': recipientId};

    if (caption != null && caption.trim().isNotEmpty) {
      final encryptedCaption = await EncryptionService.encryptFor(recipientId, caption.trim());
      payload['content'] = encryptedCaption.content;
      payload['nonce'] = encryptedCaption.nonce;
    }
    if (replyToMessageId != null) {
      payload['replyToMessageId'] = replyToMessageId;
    }

    final encryptedFile = await EncryptionService.encryptBytesFor(recipientId, fileBytes);
    payload['attachmentData'] = encryptedFile.content;
    payload['attachmentNonce'] = encryptedFile.nonce;

    final meta = jsonEncode({
      'name': fileName,
      'mimeType': mimeType,
      'size': fileBytes.length,
    });
    final encryptedMeta = await EncryptionService.encryptFor(recipientId, meta);
    payload['attachmentMeta'] = encryptedMeta.content;
    payload['attachmentMetaNonce'] = encryptedMeta.nonce;

    final response = await ApiService.post('/api/chat', payload);
    if (response == null) return null;

    final message = Message.fromJson(response);
    final resolvedCaption = caption?.trim() ?? '';
    message.content = resolvedCaption;
    message.attachmentBytes = fileBytes;
    message.attachmentFileName = fileName;
    message.attachmentMimeType = mimeType;
    message.attachmentSizeBytes = fileBytes.length;

    _decryptedContentCache[message.id] = (nonce: message.nonce, text: resolvedCaption);
    _decryptedAttachmentCache[message.id] = _CachedAttachment(
      bytes: fileBytes,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: fileBytes.length,
    );
    return message;
  }

  // ─── Editing ───────────────────────────────────────────────────────

  /// Re-encrypts [newContent] and sends a PUT to update the message.
  /// Returns the updated [Message] with plaintext already set, or null
  /// on failure. Invalidates the content cache for this message.
  static Future<Message?> editMessage(
    int messageId,
    int recipientId,
    String newContent,
  ) async {
    final encrypted = await EncryptionService.encryptFor(recipientId, newContent);
    final response = await ApiService.put('/api/chat/$messageId', {
      'content': encrypted.content,
      'nonce': encrypted.nonce,
    });
    if (response == null) return null;

    final message = Message.fromJson(response);
    message.content = newContent;
    _decryptedContentCache[messageId] = (nonce: message.nonce, text: newContent);
    return message;
  }

  // ─── Deletion ──────────────────────────────────────────────────────

  /// Deletes a message for everyone. Removes it from caches.
  static Future<bool> deleteMessage(int messageId) async {
    try {
      await ApiService.delete('/api/chat/$messageId');
      _decryptedContentCache.remove(messageId);
      _decryptedAttachmentCache.remove(messageId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Clears all messages in this conversation from the current user's
  /// view only -- [partnerId] keeps their full history. Any messages
  /// sent after this point still show up normally.
  static Future<bool> clearChat(int partnerId) async {
    try {
      await ApiService.post('/api/chat/$partnerId/clear');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Removes this conversation from the current user's chat list only.
  /// Reappears automatically the moment [partnerId] sends a new message
  /// -- there's no separate "undelete" action.
  static Future<bool> deleteChat(int partnerId) async {
    try {
      await ApiService.post('/api/chat/$partnerId/delete-chat');
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─── Reactions ─────────────────────────────────────────────────────

  /// Toggles a reaction on a message. The backend adds it if absent, or
  /// removes it if the user already reacted with the same emoji.
  static Future<String?> toggleReaction(int messageId, String emoji) async {
    try {
      final response = await ApiService.post('/api/chat/react/$messageId', {
        'emoji': emoji,
      });
      if (response is Map<String, dynamic>) {
        return response['action'] as String?;
      }
    } catch (e) {
      debugPrint('ChatService: failed to toggle reaction on message $messageId: $e');
    }
    return null;
  }

  // ─── Typing indicator ─────────────────────────────────────────────

  /// Notifies the server that the current user is typing to [recipientId].
  /// Fire-and-forget — failures are logged but never surfaced to the UI,
  /// since a missed typing ping isn't worth interrupting the user over.
  static Future<void> sendTyping(int recipientId) async {
    try {
      await ApiService.post('/api/chat/typing/$recipientId', {});
    } catch (e) {
      debugPrint('ChatService: failed to send typing ping to $recipientId: $e');
    }
  }

  /// Returns whether [partnerId] is currently typing to the current user.
  static Future<bool> getTypingStatus(int partnerId) async {
    try {
      final response = await ApiService.get('/api/chat/typing-status/$partnerId');
      if (response is Map<String, dynamic>) {
        return response['typing'] == true;
      }
    } catch (e) {
      debugPrint('ChatService: failed to poll typing status for $partnerId: $e');
    }
    return false;
  }

  // ─── Forwarding ────────────────────────────────────────────────────

  /// Forwards a text message to another user. The message is decrypted
  /// from the source conversation's shared secret and re-encrypted with
  /// the destination user's shared secret — the server never sees
  /// plaintext at any point.
  static Future<Message?> forwardTextMessage(
    int destinationUserId,
    String plaintext,
  ) async {
    return sendMessage(destinationUserId, plaintext);
  }

  /// Forwards an attachment message to another user. Decrypted bytes are
  /// re-encrypted for the destination's shared secret.
  static Future<Message?> forwardAttachmentMessage(
    int destinationUserId, {
    required Uint8List fileBytes,
    required String fileName,
    required String mimeType,
    String? caption,
  }) async {
    return sendAttachment(
      destinationUserId,
      fileName: fileName,
      mimeType: mimeType,
      fileBytes: fileBytes,
      caption: caption,
    );
  }

  static Future<void> markAsRead(int userId) async {
    try {
      await ApiService.post('/api/chat/mark-read/$userId', {});
    } catch (e) {
      debugPrint('ChatService: failed to mark conversation with $userId as read: $e');
    }
  }
}
