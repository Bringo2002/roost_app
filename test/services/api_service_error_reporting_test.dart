import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

/// What [ApiService] sends to crash reporting when a call fails.
///
/// HTTP goes through [ApiService.client] and auth through
/// [AuthService.getTokenOverride]; crash reporting goes to a fake. All three
/// are process-wide statics, so they are reset in tearDown.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCrashReporter fake;

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    CrashReporting.instance = const NoopCrashReporter();
    ApiErrorReporting.reset();
  });

  void respondWith(int status, [String body = '']) {
    ApiService.client = MockClient((_) async => http.Response(body, status));
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a 503 is reported with the endpoint pattern, not the id', () async {
    respondWith(503, '{"error":"down for jane@example.com"}');

    await expectLater(
      ApiService.get('/api/properties/77?sort=price'),
      throwsA(isA<ApiException>()),
    );
    await settle();

    final recorded = fake.errors.single;
    expect(recorded.error.toString(),
        'ApiFailure: GET /api/properties/:id (HTTP 503)');
    expect(recorded.error.toString(), isNot(contains('jane@example.com')));
  });

  test('a 4xx answer is not reported', () async {
    for (final status in [400, 403, 404, 409, 429]) {
      respondWith(status, '{"error":"no"}');
      await expectLater(
          ApiService.get('/api/x'), throwsA(isA<ApiException>()));
    }
    await settle();

    expect(fake.errors, isEmpty);
  });

  test('a success body that cannot be read is reported by exception type',
      () async {
    respondWith(200, 'not json: secret-4711');

    await expectLater(
      ApiService.get('/api/users/5'),
      throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', 'Something went wrong. Please try again.')),
    );
    await settle();

    final recorded = fake.errors.single;
    expect(recorded.error.toString(),
        'ApiFailure: GET /api/users/:id (FormatException)');
    expect(recorded.error.toString(), isNot(contains('secret-4711')));
  });

  test('being offline leaves a breadcrumb and no report', () async {
    ApiService.client =
        MockClient((_) async => throw const SocketException('offline'));

    await expectLater(ApiService.get('/api/ping'), throwsA(isA<ApiException>()));
    await settle();

    expect(fake.errors, isEmpty);
    expect(fake.logs, ['API offline: GET /api/ping']);
  });

  test('a timeout leaves a breadcrumb and no report', () async {
    ApiService.client =
        MockClient((_) async => throw TimeoutException('slow'));

    await expectLater(ApiService.get('/api/ping'), throwsA(isA<ApiException>()));
    await settle();

    expect(fake.errors, isEmpty);
    expect(fake.logs, ['API timeout: GET /api/ping']);
  });

  test('a backend outage is reported once per endpoint, not once per request',
      () async {
    respondWith(503);

    for (var i = 0; i < 5; i++) {
      await expectLater(
          ApiService.get('/api/x'), throwsA(isA<ApiException>()));
    }
    await settle();

    expect(fake.errors, hasLength(1));
  });

  group('every method names itself in the report', () {
    final calls = <String, Future<dynamic> Function()>{
      'GET': () => ApiService.get('/api/m'),
      'POST': () => ApiService.post('/api/m', {'a': 1}),
      'PUT': () => ApiService.put('/api/m', {'a': 1}),
      'PATCH': () => ApiService.patch('/api/m', {'a': 1}),
      'DELETE': () => ApiService.delete('/api/m'),
      'GET (bytes)': () => ApiService.getBytes('/api/m'),
    };

    calls.forEach((name, call) {
      test(name, () async {
        respondWith(500);

        await expectLater(call(), throwsA(isA<ApiException>()));
        await settle();

        final verb = name.split(' ').first;
        expect(fake.errors.single.error.toString(),
            'ApiFailure: $verb /api/m (HTTP 500)');
      });
    });
  });
}
