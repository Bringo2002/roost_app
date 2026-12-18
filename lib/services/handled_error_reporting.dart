import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:roost_app/services/crash_reporter.dart';

/// An error the code caught and recovered from, as crash reporting sees it.
///
/// It holds only a fixed description of the area and the exception's type.
/// It never holds the exception's message, which can contain personal data
/// or message content.
class HandledFailure implements Exception {
  const HandledFailure(this.area, this.type);

  /// For example `secure messaging key storage`.
  final String area;

  /// For example `PlatformException`.
  final String type;

  @override
  String toString() => 'HandledFailure: $area ($type)';
}

/// Reports an error that the code catches and recovers from, in places where
/// the screen looks fine but something broke underneath. Use it only where
/// nothing else would show the failure. A catch around a network call is
/// already covered by `ApiErrorReporting`.
class HandledErrorReporting {
  HandledErrorReporting._();

  /// How long a repeat of the same failure stays quiet.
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

  /// [area] must be a fixed description, never built from user data.
  static void report(String area, Object error, StackTrace stack) {
    final type = error.runtimeType.toString();
    final key = '$area|$type';
    final current = now();
    final last = _lastReported[key];
    if (last != null && current.difference(last) < quietPeriod) return;
    _lastReported[key] = current;
    CrashReporting.recordError(
      HandledFailure(area, type),
      stack,
      reason: 'Handled error',
    );
  }
}
