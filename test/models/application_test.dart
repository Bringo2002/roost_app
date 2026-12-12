import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/application.dart';

void main() {
  group('Application.fromJson', () {
    test('reads the response without any applicant', () {
      final a = Application.fromJson({
        'id': 5,
        'property': {
          'id': 9,
          'title': 'Sunny flat',
          'description': 'Nice',
          'location': 'Nairobi',
          'price': 500.0,
          'bedrooms': 2,
          'type': 'APARTMENT',
          'landlordPhone': '',
          'available': true,
        },
        'fullName': 'Ada Lovelace',
        'nationalId': '123',
        'employmentStatus': 'EMPLOYED',
        'monthlyIncome': 1000,
        'status': 'PENDING',
        'createdAt': '2026-12-01T10:00:00',
      });

      expect(a.id, 5);
      expect(a.fullName, 'Ada Lovelace');
      expect(a.property.title, 'Sunny flat');
      expect(a.monthlyIncome, 1000.0);
    });
  });
}
