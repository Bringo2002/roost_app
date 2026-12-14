import 'dart:typed_data';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/utils/server_time.dart';

/// A single reaction on a message (emoji + who reacted).
class MessageReaction {
  final int id;
  final User user;
  final String emoji;

  MessageReaction({required this.id, required this.user, required this.emoji});

  factory MessageReaction.fromJson(Map<String, dynamic> json) {
    return MessageReaction(
      id: (json['id'] as num?)?.toInt() ?? 0,
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      emoji: json['emoji'] ?? '',
    );
  }
}

class Message {
  final int id;
  final User sender;
  final User recipient;

  /// Holds ciphertext as received from the wire until [ChatService]
  /// decrypts it in place; from then on holds plaintext. Deliberately
  /// mutable so the network layer can decrypt without re-parsing. Empty
  /// for attachment-only messages with no caption.
  String content;

  /// Base64-encoded nonce used to encrypt [content]. Null for legacy
  /// plaintext messages sent before end-to-end encryption shipped, or for
  /// attachment-only messages.
  final String? nonce;

  final DateTime timestamp;

  /// True once the recipient has opened this conversation and it's been
  /// marked read server-side. Drives the sent/read receipt ticks.
  final bool read;

  /// ID of the message this is a reply to. Null if not a reply.
  final int? replyToMessageId;

  /// True if this message has been edited after sending.
  final bool edited;

  /// Timestamp of the last edit. Null if never edited.
  final DateTime? editedAt;

  /// Reactions on this message (emoji + user). Populated from the server
  /// response; empty list if no reactions.
  final List<MessageReaction> reactions;

  // --- Encrypted attachment, as received from the wire ---
  final String? attachmentData;
  final String? attachmentNonce;
  final String? attachmentMeta;
  final String? attachmentMetaNonce;

  // --- Populated by ChatService after decryption ---
  Uint8List? attachmentBytes;
  String? attachmentFileName;
  String? attachmentMimeType;
  int? attachmentSizeBytes;

  /// True when the server says this message has a stored attachment, even if
  /// its bytes were not included in the history response. The attachment is
  /// then fetched separately; see [ChatService.loadAttachments].
  final bool attachmentStored;

  /// Set when fetching or decrypting the attachment failed, so the bubble can
  /// tell "couldn't load" apart from "still loading".
  bool attachmentLoadFailed = false;

  bool get hasAttachment =>
      attachmentStored || (attachmentData != null && attachmentData!.isNotEmpty);

  Message({
    required this.id,
    required this.sender,
    required this.recipient,
    required this.content,
    this.nonce,
    required this.timestamp,
    this.read = false,
    this.replyToMessageId,
    this.edited = false,
    this.editedAt,
    this.reactions = const [],
    this.attachmentData,
    this.attachmentNonce,
    this.attachmentMeta,
    this.attachmentMetaNonce,
    this.attachmentStored = false,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: (json['id'] as num?)?.toInt() ?? 0,
      sender: User.fromJson(json['sender'] as Map<String, dynamic>),
      recipient: User.fromJson(json['recipient'] as Map<String, dynamic>),
      content: json['content'] ?? '',
      nonce: json['nonce'],
      timestamp: json['timestamp'] != null
          ? (parseServerDateTime(json['timestamp'] as String) ?? DateTime.now())
          : DateTime.now(),
      read: json['read'] == true,
      replyToMessageId: (json['replyToMessageId'] as num?)?.toInt(),
      edited: json['edited'] == true,
      editedAt: parseServerDateTime(json['editedAt'] as String?),
      reactions: json['reactions'] != null
          ? (json['reactions'] as List).map((r) => MessageReaction.fromJson(r)).toList()
          : [],
      attachmentData: json['attachmentData'],
      attachmentNonce: json['attachmentNonce'],
      attachmentMeta: json['attachmentMeta'],
      attachmentMetaNonce: json['attachmentMetaNonce'],
      attachmentStored: json['hasAttachment'] == true,
    );
  }
}
