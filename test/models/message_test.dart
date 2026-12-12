import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/message.dart';

void main() {
  Map<String, dynamic> user(int id, String name) =>
      {'id': id, 'name': name, 'email': '$name@example.com', 'role': 'TENANT'};

  Map<String, dynamic> body() => {
        'id': 7,
        'sender': user(1, 'ada'),
        'recipient': user(2, 'bo'),
        'content': 'hi',
        'timestamp': '2026-12-01T10:00:00',
        'reactions': [
          {'id': 3, 'user': user(2, 'bo'), 'emoji': '👍'},
        ],
      };

  group('Message.fromJson', () {
    test('reads sender, recipient and reactions from the contract shape', () {
      final m = Message.fromJson(body());

      expect(m.id, 7);
      expect(m.sender.name, 'ada');
      expect(m.recipient.name, 'bo');
      expect(m.reactions.single.user.name, 'bo');
      expect(m.reactions.single.emoji, '👍');
    });

    test('a missing sender is a contract break, not an "Unknown" user', () {
      final json = body()..remove('sender');
      expect(() => Message.fromJson(json), throwsA(isA<TypeError>()));
    });

    test('a missing recipient is a contract break', () {
      final json = body()..remove('recipient');
      expect(() => Message.fromJson(json), throwsA(isA<TypeError>()));
    });

    test('a reaction without a user is a contract break', () {
      final json = body()..['reactions'] = [{'id': 3, 'emoji': '👍'}];
      expect(() => Message.fromJson(json), throwsA(isA<TypeError>()));
    });
  });
}
