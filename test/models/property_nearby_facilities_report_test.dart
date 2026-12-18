import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/crash_reporter.dart';
import 'package:roost_app/services/handled_error_reporting.dart';
import '../helpers/fake_crash_reporter.dart';

/// A nearby-facilities value the backend sends as text. If it cannot be
/// read, the property still loads, just without facilities, and the screen
/// shows nothing wrong. The report is the only sign.
void main() {
  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    HandledErrorReporting.reset();
  });

  Map<String, dynamic> listing([Object? nearbyFacilities]) => {
        'title': 'Modern 2BR',
        'description': 'Spacious unit',
        'location': 'Westlands, Nairobi',
        'price': 75000.0,
        'bedrooms': 2,
        'type': 'RENTAL',
        'landlordPhone': '+254712345678',
        'available': true,
        if (nearbyFacilities != null) 'nearbyFacilities': nearbyFacilities,
      };

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('text that is not JSON loads without facilities and is reported',
      () async {
    final property = Property.fromJson(listing('{not json: secret-4711'));
    await settle();

    expect(property.nearbyFacilities, isEmpty);
    expect(fake.errors.single.error.toString(),
        'HandledFailure: nearby facilities parse (FormatException)');
    expect(fake.errors.single.error.toString(), isNot(contains('secret-4711')));
  });

  test('a missing, empty or valid value is not reported', () async {
    Property.fromJson(listing());
    Property.fromJson(listing(''));
    Property.fromJson(listing('[]'));
    await settle();

    expect(fake.errors, isEmpty);
  });
}
