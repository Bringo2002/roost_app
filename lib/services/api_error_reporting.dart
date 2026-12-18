import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:roost_app/services/crash_reporter.dart';

/// A failed API call as crash reporting sees it.
///
/// It holds only the endpoint pattern and a short detail, such as
/// `HTTP 503` or `FormatException`. It never holds a message from the
/// server, a response body or a request body, because those can contain
/// personal data.
class ApiFailure implements Exception {
  const ApiFailure(this.label, this.detail);

  /// For example `GET /api/properties/:id`.
  final String label;

  /// For example `HTTP 503` or `FormatException`.
  final String detail;

  @override
  String toString() => 'ApiFailure: $label ($detail)';
}

/// Decides which failed API calls reach crash reporting, and what is said
/// about them.
///
/// Reported: server errors (HTTP 5xx) and unexpected exceptions, such as a
/// success response that cannot be read. Not reported: 4xx answers, which
/// are the backend refusing a request on purpose, and being offline or
/// timing out, which are the user's network. Those two are only noted as
/// breadcrumbs that appear alongside a later report.
class ApiErrorReporting {
  ApiErrorReporting._();

  /// How long a repeat of the same failure stays quiet, so a backend outage
  /// produces one report per endpoint, not one per request.
  static const Duration quietPeriod = Duration(minutes: 10);

  /// The clock. Tests replace it.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  static final Map<String, DateTime> _lastReported = {};

  /// Forgets what was reported and restores the clock. For tests.
  @visibleForTesting
  static void reset() {
    _lastReported.clear();
    now = DateTime.now;
  }

  // A path segment that reads as a word (`rent-estimate`) or a version (`v2`)
  // is part of the route. Anything else is an id, token or other value.
  static final RegExp _routeWord = RegExp(r'^(v\d+|[a-z]+(-[a-z]+)*)$');

  /// The endpoint with every variable part removed, for example
  /// `GET /api/properties/:id`. The query string is dropped, and so is any
  /// path segment that is not a plain route word, so ids, emails and tokens
  /// never leave the device.
  static String label(String method, String endpoint) {
    final path = endpoint.split('?').first.split('#').first;
    final kept = <String>[];
    var previous = '';
    for (final segment in path.split('/')) {
      if (segment.isEmpty) {
        kept.add('');
      } else if (previous == 'endorse') {
        kept.add(':token');
      } else if (segment.length <= 24 && _routeWord.hasMatch(segment)) {
        kept.add(segment);
      } else {
        kept.add(':id');
      }
      previous = segment;
    }
    return '${method.toUpperCase()} ${kept.join('/')}';
  }

  /// Reports a response with an HTTP status of 500 or more. Anything else,
  /// including a missing status, is ignored.
  static void reportServerError(
    String method,
    String endpoint,
    int? statusCode,
    StackTrace stack,
  ) {
    if (statusCode == null || statusCode < 500) return;
    final callLabel = label(method, endpoint);
    _report(
      '$callLabel|$statusCode',
      ApiFailure(callLabel, 'HTTP $statusCode'),
      stack,
      'API server error',
    );
  }

  /// Reports an exception nobody expected while making or reading a call.
  /// Only the exception's type is kept, never its message.
  static void reportUnexpected(
    String method,
    String endpoint,
    Object error,
    StackTrace stack,
  ) {
    final callLabel = label(method, endpoint);
    final type = error.runtimeType.toString();
    _report(
      '$callLabel|$type',
      ApiFailure(callLabel, type),
      stack,
      'API call failed unexpectedly',
    );
  }

  /// Notes that a call failed because the device was offline or the request
  /// timed out. A breadcrumb only: it is attached to a later report.
  static void noteConnectivityProblem(
    String method,
    String endpoint,
    String what,
  ) {
    CrashReporting.log('API $what: ${label(method, endpoint)}');
  }

  /// Reports a failure of a service other than our backend, such as Google
  /// Places or file storage. [status] is what the service said, for example
  /// `REQUEST_DENIED` or `HTTP 403`.
  ///
  /// [endpoint] must be a fixed description such as `/r2/photo-upload`, never
  /// the real URL: those URLs can carry API keys or upload signatures. Because
  /// it is fixed, it is used as written. [label] is for our own routes and
  /// would turn the `r2` in that name into `:id`.
  static void reportExternalStatus(
    String method,
    String endpoint,
    String status,
    StackTrace stack,
  ) {
    final callLabel = '${method.toUpperCase()} $endpoint';
    _report(
      '$callLabel|$status',
      ApiFailure(callLabel, status),
      stack,
      'External service failed',
    );
  }

  /// For code that catches errors itself instead of going through
  /// `ApiService`. Sorts [error] the way `ApiService` does: a timeout, being
  /// offline or a dropped connection is only a breadcrumb, and anything else
  /// is an unexpected failure that is reported.
  static void reportCaught(
    String method,
    String endpoint,
    Object error,
    StackTrace stack,
  ) {
    if (error is TimeoutException) {
      noteConnectivityProblem(method, endpoint, 'timeout');
    } else if (error is SocketException) {
      noteConnectivityProblem(method, endpoint, 'offline');
    } else if (error is http.ClientException) {
      noteConnectivityProblem(method, endpoint, 'connection error');
    } else {
      reportUnexpected(method, endpoint, error, stack);
    }
  }

  static void _report(
    String key,
    ApiFailure failure,
    StackTrace stack,
    String reason,
  ) {
    final current = now();
    final last = _lastReported[key];
    if (last != null && current.difference(last) < quietPeriod) return;
    _lastReported[key] = current;
    CrashReporting.recordError(failure, stack, reason: reason);
  }
}
