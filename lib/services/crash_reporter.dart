import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// What the app needs from crash reporting, so the rest of the code never
/// touches Firebase directly.
///
/// [FirebaseCrashReporter] is the real implementation. [NoopCrashReporter]
/// is the default, so unit tests and code that runs before Firebase has
/// started need no setup.
///
/// Never pass personal data: no emails, phone numbers, names, tokens,
/// request bodies or message text.
abstract class CrashReporter {
  const CrashReporter();

  /// Records [error]. Set [fatal] only for errors that end the app.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  });

  /// Adds a note that is attached to the next crash or recorded error.
  Future<void> log(String message);

  /// Attaches a key and value to every later report. [value] must be an
  /// int, double, String or bool.
  Future<void> setKey(String key, Object value);

  /// Ties later reports to an account, so a crash can be traced to who hit
  /// it. Pass `null` at sign-out. Use only the opaque account id, never an
  /// email, phone number or name.
  Future<void> setUserId(String? id);
}

/// Sends reports to Firebase Crashlytics.
class FirebaseCrashReporter extends CrashReporter {
  const FirebaseCrashReporter();

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) =>
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: reason,
        fatal: fatal,
      );

  @override
  Future<void> log(String message) => FirebaseCrashlytics.instance.log(message);

  @override
  Future<void> setKey(String key, Object value) =>
      FirebaseCrashlytics.instance.setCustomKey(key, value);

  // Crashlytics takes a non-null identifier; an empty one stands for "no user".
  @override
  Future<void> setUserId(String? id) =>
      FirebaseCrashlytics.instance.setUserIdentifier(id ?? '');
}

/// Does nothing. The default until Firebase is ready.
class NoopCrashReporter extends CrashReporter {
  const NoopCrashReporter();

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {}

  @override
  Future<void> log(String message) async {}

  @override
  Future<void> setKey(String key, Object value) async {}

  @override
  Future<void> setUserId(String? id) async {}
}

/// The app's single entry point to crash reporting.
///
/// Every call is safe: a failure inside the reporter is printed and
/// swallowed, because reporting a problem must never cause one.
class CrashReporting {
  CrashReporting._();

  /// Replaced by [FirebaseCrashReporter] in `main()` once Firebase is ready.
  /// Tests install a fake and must put a [NoopCrashReporter] back afterwards.
  static CrashReporter instance = const NoopCrashReporter();

  static Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) =>
      _guard(
        'recordError',
        () => instance.recordError(error, stack, reason: reason, fatal: fatal),
      );

  static Future<void> log(String message) =>
      _guard('log', () => instance.log(message));

  static Future<void> setKey(String key, Object value) =>
      _guard('setKey', () => instance.setKey(key, value));

  static Future<void> setUserId(String? id) =>
      _guard('setUserId', () => instance.setUserId(id));

  static Future<void> _guard(String what, Future<void> Function() call) async {
    try {
      await call();
    } catch (e) {
      debugPrint('CrashReporting.$what failed: $e');
    }
  }
}
