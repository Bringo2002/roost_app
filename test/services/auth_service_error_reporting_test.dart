import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

/// What [AuthService] sends to crash reporting when an auth call fails.
///
/// The Google and Apple sign-in calls go through each platform's SDK first, so
/// they are not covered here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    AuthService.saveTokenOverride = (_) async {};
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    AuthService.saveTokenOverride = null;
    AuthService.getTokenOverride = null;
    ApiErrorReporting.reset();
  });

  Future<T> withServer<T>(
    Future<T> Function() call,
    Future<http.Response> Function(http.Request) handler,
  ) =>
      http.runWithClient(call, () => MockClient(handler));

  http.Response answer(int status, [Map<String, dynamic> body = const {}]) =>
      http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json'});

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a server error on login is reported by endpoint and status', () async {
    final result = await withServer(
      () => AuthService.login('ada@example.com', 'secret123'),
      (_) async => answer(503, {'error': 'down for ada@example.com'}),
    );
    await settle();

    expect(result.success, isFalse);
    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /api/auth/login (HTTP 503)');
    expect(fake.errors.single.error.toString(), isNot(contains('ada@')));
  });

  test('a wrong password or taken email is not reported', () async {
    for (final status in [400, 401, 409, 429]) {
      await withServer(
        () => AuthService.login('ada@example.com', 'wrong'),
        (_) async => answer(status, {'error': 'no'}),
      );
    }
    await settle();

    expect(fake.errors, isEmpty);
  });

  test('a login answer that cannot be read is reported by exception type',
      () async {
    final result = await withServer(
      () => AuthService.login('ada@example.com', 'secret123'),
      (_) async => http.Response('not json: secret-4711', 200),
    );
    await settle();

    expect(result.success, isFalse);
    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /api/auth/login (FormatException)');
    expect(fake.errors.single.error.toString(), isNot(contains('secret-4711')));
  });

  test('being offline during login leaves a breadcrumb and no report',
      () async {
    final result = await withServer(
      () => AuthService.login('ada@example.com', 'secret123'),
      (_) async => throw const SocketException('offline'),
    );
    await settle();

    expect(result.error, 'Cannot reach server. Check your internet connection.');
    expect(fake.logs, ['API offline: POST /api/auth/login']);
    expect(fake.errors, isEmpty);
  });

  test('a login timeout leaves a breadcrumb and no report', () async {
    final result = await withServer(
      () => AuthService.login('ada@example.com', 'secret123'),
      (_) async => throw TimeoutException('slow'),
    );
    await settle();

    expect(result.error, 'Request timed out. Please try again.');
    expect(fake.logs, ['API timeout: POST /api/auth/login']);
    expect(fake.errors, isEmpty);
  });

  test('a server error on signup names the signup endpoint', () async {
    await withServer(
      () => AuthService.signup('Ada', 'ada@example.com', 'secret123'),
      (_) async => answer(500),
    );
    await settle();

    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /api/auth/signup (HTTP 500)');
  });

  test('a server error on change password names that endpoint', () async {
    await withServer(
      () => AuthService.changePassword('old-secret', 'new-secret'),
      (_) async => answer(502),
    );
    await settle();

    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /api/auth/change-password (HTTP 502)');
  });

  test('a server error while refreshing the token is reported', () async {
    final refreshed = await withServer(
      () => AuthService.refreshToken(),
      (_) async => answer(503),
    );
    await settle();

    expect(refreshed, isFalse);
    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /api/auth/refresh (HTTP 503)');
  });

  test('a backend outage is reported once per endpoint, not once per attempt',
      () async {
    for (var i = 0; i < 4; i++) {
      await withServer(
        () => AuthService.login('ada@example.com', 'secret123'),
        (_) async => answer(503),
      );
    }
    await settle();

    expect(fake.errors, hasLength(1));
  });
}
