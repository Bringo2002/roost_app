import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

void main() {
  late FakeCrashReporter fake;
  late DateTime clock;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    clock = DateTime(2026, 12, 12, 12);
    ApiErrorReporting.now = () => clock;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    ApiErrorReporting.reset();
  });

  group('label', () {
    test('keeps route words and drops ids and the query string', () {
      expect(
        ApiErrorReporting.label('get', '/api/properties/123?sort=price'),
        'GET /api/properties/:id',
      );
      expect(
        ApiErrorReporting.label('PUT', '/api/properties/5/rent-estimate'),
        'PUT /api/properties/:id/rent-estimate',
      );
      expect(
        ApiErrorReporting.label('GET', '/api/chat/history/42?page=0'),
        'GET /api/chat/history/:id',
      );
    });

    test('hides uuids, emails and tokens', () {
      expect(
        ApiErrorReporting.label(
            'GET', '/api/x/123e4567-e89b-12d3-a456-426614174000'),
        'GET /api/x/:id',
      );
      expect(
        ApiErrorReporting.label('GET', '/api/users/jane.doe@example.com'),
        'GET /api/users/:id',
      );
      // The segment after "endorse" is a secret, even if it looks like a word.
      expect(
        ApiErrorReporting.label('GET', '/api/properties/endorse/abcdef'),
        'GET /api/properties/endorse/:token',
      );
    });

    test('keeps a version segment', () {
      expect(
        ApiErrorReporting.label('GET', '/api/v2/properties'),
        'GET /api/v2/properties',
      );
    });
  });

  group('reportServerError', () {
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('reports a 5xx with only the endpoint pattern and the status',
        () async {
      ApiErrorReporting.reportServerError(
          'GET', '/api/properties/7', 503, StackTrace.current);
      await settle();

      final recorded = fake.errors.single;
      expect(recorded.error, isA<ApiFailure>());
      expect(recorded.error.toString(),
          'ApiFailure: GET /api/properties/:id (HTTP 503)');
      expect(recorded.reason, 'API server error');
      expect(recorded.fatal, isFalse);
    });

    test('reports every kind of 5xx', () async {
      for (final status in [500, 502, 503, 504]) {
        ApiErrorReporting.reportServerError(
            'GET', '/api/s$status', status, StackTrace.current);
      }
      await settle();

      expect(fake.errors, hasLength(4));
    });

    test('ignores 4xx answers and a missing status', () async {
      for (final status in [400, 401, 403, 404, 409, 429, null]) {
        ApiErrorReporting.reportServerError(
            'GET', '/api/x', status, StackTrace.current);
      }
      await settle();

      expect(fake.errors, isEmpty);
    });

    test('a repeat stays quiet for ten minutes, then reports again', () async {
      void report() => ApiErrorReporting.reportServerError(
          'GET', '/api/x', 503, StackTrace.current);

      report();
      clock = clock.add(const Duration(minutes: 9, seconds: 59));
      report();
      await settle();
      expect(fake.errors, hasLength(1));

      clock = clock.add(const Duration(seconds: 1));
      report();
      await settle();
      expect(fake.errors, hasLength(2));
    });

    test('a different endpoint or status is reported separately', () async {
      ApiErrorReporting.reportServerError(
          'GET', '/api/x', 503, StackTrace.current);
      ApiErrorReporting.reportServerError(
          'GET', '/api/y', 503, StackTrace.current);
      ApiErrorReporting.reportServerError(
          'GET', '/api/x', 500, StackTrace.current);
      await settle();

      expect(fake.errors, hasLength(3));
    });
  });

  group('reportUnexpected', () {
    test('keeps the exception type but never its message', () async {
      ApiErrorReporting.reportUnexpected(
        'GET',
        '/api/users/9',
        const FormatException('secret-body-4711'),
        StackTrace.current,
      );
      await Future<void>.delayed(Duration.zero);

      final recorded = fake.errors.single;
      expect(recorded.error.toString(),
          'ApiFailure: GET /api/users/:id (FormatException)');
      expect(recorded.error.toString(), isNot(contains('secret-body-4711')));
      expect(recorded.reason, 'API call failed unexpectedly');
    });
  });

  group('noteConnectivityProblem', () {
    test('leaves a breadcrumb and records no error', () async {
      ApiErrorReporting.noteConnectivityProblem(
          'GET', '/api/properties/3', 'offline');
      await Future<void>.delayed(Duration.zero);

      expect(fake.logs, ['API offline: GET /api/properties/:id']);
      expect(fake.errors, isEmpty);
    });
  });

  group('reportExternalStatus', () {
    test('reports the service status under a fixed endpoint name', () async {
      ApiErrorReporting.reportExternalStatus(
          'PUT', '/r2/photo-upload', 'HTTP 403', StackTrace.current);
      await Future<void>.delayed(Duration.zero);

      final recorded = fake.errors.single;
      expect(recorded.error.toString(),
          'ApiFailure: PUT /r2/photo-upload (HTTP 403)');
      expect(recorded.reason, 'External service failed');
      expect(recorded.fatal, isFalse);
    });

    test('a repeat of the same status stays quiet, a new status does not',
        () async {
      void report(String status) => ApiErrorReporting.reportExternalStatus(
          'GET', '/maps/places/nearby-search', status, StackTrace.current);

      report('REQUEST_DENIED');
      report('REQUEST_DENIED');
      report('OVER_QUERY_LIMIT');
      await Future<void>.delayed(Duration.zero);

      expect(fake.errors, hasLength(2));
    });
  });

  group('reportCaught', () {
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('a timeout is a breadcrumb, not a report', () async {
      ApiErrorReporting.reportCaught(
          'POST', '/api/auth/login', TimeoutException('slow'), StackTrace.current);
      await settle();

      expect(fake.logs, ['API timeout: POST /api/auth/login']);
      expect(fake.errors, isEmpty);
    });

    test('being offline is a breadcrumb, not a report', () async {
      ApiErrorReporting.reportCaught('POST', '/api/auth/login',
          const SocketException('offline'), StackTrace.current);
      await settle();

      expect(fake.logs, ['API offline: POST /api/auth/login']);
      expect(fake.errors, isEmpty);
    });

    test('a dropped connection is a breadcrumb, not a report', () async {
      ApiErrorReporting.reportCaught('POST', '/api/auth/login',
          http.ClientException('reset'), StackTrace.current);
      await settle();

      expect(fake.logs, ['API connection error: POST /api/auth/login']);
      expect(fake.errors, isEmpty);
    });

    test('anything else is reported by exception type', () async {
      ApiErrorReporting.reportCaught('POST', '/api/auth/login',
          const FormatException('secret-4711'), StackTrace.current);
      await settle();

      expect(fake.errors.single.error.toString(),
          'ApiFailure: POST /api/auth/login (FormatException)');
      expect(fake.errors.single.error.toString(), isNot(contains('secret-4711')));
    });
  });
}
