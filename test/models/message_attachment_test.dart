import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/message.dart';

void main() {
  Map<String, dynamic> user(int id, String name) =>
      {'id': id, 'name': name, 'email': '$name@example.com', 'role': 'TENANT'};

  Map<String, dynamic> body() => {
        'id': 7,
        'sender': user(1, 'ada'),
        'recipient': user(2, 'bo'),
        'content': '',
        'timestamp': '2026-12-01T10:00:00',
      };

  group('Message.hasAttachment', () {
    test('is true when the server flags an attachment without sending its bytes', () {
      final m = Message.fromJson(body()..['hasAttachment'] = true);

      expect(m.hasAttachment, isTrue);
      expect(m.attachmentData, isNull);
    });

    test('is true when the bytes are inlined, as older servers send them', () {
      final m = Message.fromJson(body()..['attachmentData'] = 'AAAA');

      expect(m.hasAttachment, isTrue);
    });

    test('is false for a plain message', () {
      final m = Message.fromJson(body()..['hasAttachment'] = false);

      expect(m.hasAttachment, isFalse);
    });
  });
}
