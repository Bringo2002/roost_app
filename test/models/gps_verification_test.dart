import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/gps_verification.dart';

Map<String, dynamic> _flags() => {'verified': true, 'gpsVerified': true};

void main() {
  group('GpsVerification.fromJson', () {
    test('reads the two flags and ignores the rest of the property', () {
      final result = GpsVerification.fromJson({
        'id': 1,
        'title': 'Cozy Bedsitter',
        'verified': true,
        'gpsVerified': true,
        'communityVerified': false,
      });

      expect(result.verified, isTrue);
      expect(result.gpsVerified, isTrue);
    });

    test('keeps the flags independent of each other', () {
      final result = GpsVerification.fromJson({
        'verified': false,
        'gpsVerified': true,
      });

      expect(result.verified, isFalse);
      expect(result.gpsVerified, isTrue);
    });

    for (final key in ['verified', 'gpsVerified']) {
      test("throws, naming the field, when '$key' is missing", () {
        final json = _flags()..remove(key);

        expect(
          () => GpsVerification.fromJson(json),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains("'$key' must be a bool"),
            ),
          ),
        );
      });

      test("throws when '$key' is not a bool", () {
        final json = _flags()..[key] = 'true';

        expect(
          () => GpsVerification.fromJson(json),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('got String'),
            ),
          ),
        );
      });
    }
  });
}
