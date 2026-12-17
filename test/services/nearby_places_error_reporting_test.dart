import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/crash_reporter.dart';
import 'package:roost_app/services/nearby_places_service.dart';
import '../helpers/fake_crash_reporter.dart';

/// What [NearbyPlacesService] sends to crash reporting when Google Places
/// fails. The API key travels in the request URL, so these tests also check
/// that it never reaches a report.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    NearbyPlacesService.apiKeyOverride = 'test-key';
    NearbyPlacesService.clearCache();
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    NearbyPlacesService.apiKeyOverride = null;
    NearbyPlacesService.client = http.Client();
    NearbyPlacesService.clearCache();
    ApiErrorReporting.reset();
  });

  void googleAnswers(Future<http.Response> Function(http.Request) handler) {
    NearbyPlacesService.client = MockClient(handler);
  }

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json'});

  Future<void> fetch() async {
    await NearbyPlacesService.fetch(latitude: -1.286389, longitude: 36.817223);
    await Future<void>.delayed(Duration.zero);
  }

  const endpoint = 'GET /maps/places/nearby-search';

  test('REQUEST_DENIED is reported once, not once per place type', () async {
    googleAnswers((_) async => json({'status': 'REQUEST_DENIED'}));

    await fetch();

    expect(fake.errors.single.error.toString(),
        'ApiFailure: $endpoint (REQUEST_DENIED)');
    expect(fake.errors.single.error.toString(), isNot(contains('test-key')));
  });

  test('ZERO_RESULTS is a normal answer and is not reported', () async {
    googleAnswers((_) async => json({'status': 'ZERO_RESULTS', 'results': []}));

    await fetch();

    expect(fake.errors, isEmpty);
  });

  test('an HTTP error from Google is reported with its status', () async {
    googleAnswers((_) async => json({}, 403));

    await fetch();

    expect(fake.errors.single.error.toString(), 'ApiFailure: $endpoint (HTTP 403)');
  });

  test('a status that is not one of Google\'s codes is not copied', () async {
    googleAnswers((_) async => json({'status': 'oops ada@example.com'}));

    await fetch();

    expect(fake.errors.single.error.toString(),
        'ApiFailure: $endpoint (UNREADABLE)');
  });

  test('a good answer is not reported and still returns facilities', () async {
    googleAnswers((_) async => json({
          'status': 'OK',
          'results': [
            {
              'name': 'Test Mart',
              'geometry': {
                'location': {'lat': -1.286389, 'lng': 36.817223},
              },
            },
          ],
        }));

    final facilities = await NearbyPlacesService.fetch(
        latitude: -1.286389, longitude: 36.817223);

    expect(facilities, isNotEmpty);
    expect(fake.errors, isEmpty);
  });

  test('being offline leaves breadcrumbs and no report', () async {
    googleAnswers((_) async => throw const SocketException('offline'));

    await fetch();

    expect(fake.errors, isEmpty);
    expect(fake.logs.toSet(), {'API offline: $endpoint'});
  });

  test('an answer that cannot be read is reported by exception type', () async {
    googleAnswers((_) async => http.Response('not json', 200));

    await fetch();

    expect(fake.errors.single.error.toString(),
        'ApiFailure: $endpoint (FormatException)');
  });

  test('a build without the key is reported, and Google is never called',
      () async {
    NearbyPlacesService.apiKeyOverride = '';
    var called = false;
    googleAnswers((_) async {
      called = true;
      return json({});
    });

    await fetch();

    expect(called, isFalse);
    expect(fake.errors.single.error.toString(),
        'ApiFailure: $endpoint (NO_API_KEY)');
  });
}
