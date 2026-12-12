import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/user.dart';

void main() {
  group('User.updatedFromProfile', () {
    final seen = DateTime(2026, 12, 1, 10);

    test('keeps the phone and email a public profile does not carry', () {
      final partner = User(
        id: 2,
        name: 'Bo',
        email: 'bo@example.com',
        role: 'HOST',
        phone: '+254700000000',
        responseTime: '2 hours',
      );
      final profile = User.fromJson({
        'id': 2,
        'name': 'Bo',
        'role': 'HOST',
        'lastActiveAt': seen.toIso8601String(),
      });

      final updated = partner.updatedFromProfile(profile);

      expect(updated.phone, '+254700000000');
      expect(updated.email, 'bo@example.com');
      expect(updated.responseTime, '2 hours');
    });

    test('takes the fresh name, avatar and last-active time', () {
      final partner = User(id: 2, name: 'Bo', email: '', role: 'HOST');
      final profile = User(
        id: 2,
        name: 'Bo Smith',
        email: '',
        role: 'HOST',
        avatarUrl: 'https://example.com/a.jpg',
        lastActiveAt: seen,
      );

      final updated = partner.updatedFromProfile(profile);

      expect(updated.id, 2);
      expect(updated.name, 'Bo Smith');
      expect(updated.avatarUrl, 'https://example.com/a.jpg');
      expect(updated.lastActiveAt, seen);
    });
  });
}
