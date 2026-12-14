import 'package:roost_app/services/crash_reporter.dart';

/// One call to [CrashReporter.recordError], as the fake saw it.
class RecordedError {
  const RecordedError(this.error, this.stack, this.reason, this.fatal);

  final Object error;
  final StackTrace? stack;
  final String? reason;
  final bool fatal;
}

/// A [CrashReporter] that remembers what it was asked to report.
///
/// Install it with `CrashReporting.instance = FakeCrashReporter();` and put
/// a `NoopCrashReporter` back in `tearDown`.
class FakeCrashReporter extends CrashReporter {
  final List<RecordedError> errors = [];
  final List<String> logs = [];
  final Map<String, Object> keys = {};

  /// The id passed to the latest [setUserId] call, or null after sign-out.
  String? userId;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    errors.add(RecordedError(error, stack, reason, fatal));
  }

  @override
  Future<void> log(String message) async {
    logs.add(message);
  }

  @override
  Future<void> setKey(String key, Object value) async {
    keys[key] = value;
  }

  @override
  Future<void> setUserId(String? id) async {
    userId = id;
  }
}
