import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/review.dart';

void main() {
  Map<String, dynamic> body() => {
        'id': 1,
        'propertyId': 9,
        'reviewer': {'id': 4, 'name': 'cy', 'email': '', 'role': 'TENANT'},
        'rating': 5,
        'comment': 'great',
        'createdAt': '2026-12-01T10:00:00',
      };

  group('Review.fromJson', () {
    test('reads the reviewer from the contract shape', () {
      final r = Review.fromJson(body());
      expect(r.reviewer.name, 'cy');
      expect(r.rating, 5);
    });

    test('a missing reviewer is a contract break, not an "Unknown" user', () {
      final json = body()..remove('reviewer');
      expect(() => Review.fromJson(json), throwsA(isA<TypeError>()));
    });
  });
}
