import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/application_request.dart';

void main() {
  group('ApplicationRequest.toJson', () {
    test('sends only the required fields when the optional ones are unset', () {
      const request = ApplicationRequest(propertyId: 12, fullName: 'Jane Doe');

      expect(request.toJson(), {'propertyId': 12, 'fullName': 'Jane Doe'});
    });

    test('sends every field that was given, with the backend field names', () {
      const request = ApplicationRequest(
        propertyId: 12,
        fullName: 'Jane Doe',
        nationalId: '12345678',
        employmentStatus: 'Employed',
        monthlyIncome: 85000,
      );

      expect(request.toJson(), {
        'propertyId': 12,
        'fullName': 'Jane Doe',
        'nationalId': '12345678',
        'employmentStatus': 'Employed',
        'monthlyIncome': 85000.0,
      });
    });

    test('keeps a zero income: it was given, so it is not left out', () {
      const request = ApplicationRequest(
        propertyId: 12,
        fullName: 'Jane Doe',
        monthlyIncome: 0,
      );

      expect(request.toJson()['monthlyIncome'], 0.0);
    });

    test('the text limit matches what the backend accepts', () {
      expect(ApplicationRequest.maxTextLength, 255);
    });
  });
}
