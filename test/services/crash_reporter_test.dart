import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

/// Fails asynchronously on every call.
class _AsyncFailingReporter extends CrashReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async =>
      throw StateError('reporter down');

  @override
  Future<void> log(String message) async => throw StateError('reporter down');

  @override
  Future<void> setKey(String key, Object value) async =>
      throw StateError('reporter down');

  @override
  Future<void> setUserId(String? id) async => throw StateError('reporter down');
}

/// Fails synchronously, before it returns a Future.
class _SyncFailingReporter extends CrashReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) =>
      throw StateError('reporter down');

  @override
  Future<void> log(String message) => throw StateError('reporter down');

  @override
  Future<void> setKey(String key, Object value) =>
      throw StateError('reporter down');

  @override
  Future<void> setUserId(String? id) => throw StateError('reporter down');
}

void main() {
  tearDown(() => CrashReporting.instance = const NoopCrashReporter());

  test('does nothing, and does not throw, until a reporter is installed',
      () async {
    await CrashReporting.recordError(StateError('boom'), StackTrace.current);
    await CrashReporting.log('note');
    await CrashReporting.setKey('screen', 'detail');
    await CrashReporting.setUserId('42');
  });

  test('forwards errors, logs and keys to the installed reporter', () async {
    final fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    final error = StateError('boom');
    final stack = StackTrace.current;

    await CrashReporting.recordError(
      error,
      stack,
      reason: 'loading the feed',
      fatal: true,
    );
    await CrashReporting.log('opened detail');
    await CrashReporting.setKey('screen', 'detail');
    await CrashReporting.setUserId('42');

    expect(fake.errors, hasLength(1));
    expect(fake.errors.single.error, same(error));
    expect(fake.errors.single.stack, same(stack));
    expect(fake.errors.single.reason, 'loading the feed');
    expect(fake.errors.single.fatal, isTrue);
    expect(fake.logs, ['opened detail']);
    expect(fake.keys, {'screen': 'detail'});
    expect(fake.userId, '42');
  });

  test('a null user id clears the account', () async {
    final fake = FakeCrashReporter();
    CrashReporting.instance = fake;

    await CrashReporting.setUserId('42');
    await CrashReporting.setUserId(null);

    expect(fake.userId, isNull);
  });

  test('errors are non-fatal unless the caller says otherwise', () async {
    final fake = FakeCrashReporter();
    CrashReporting.instance = fake;

    await CrashReporting.recordError(StateError('handled'), null);

    expect(fake.errors.single.fatal, isFalse);
  });

  test('a reporter that fails later never breaks the caller', () async {
    CrashReporting.instance = _AsyncFailingReporter();

    await CrashReporting.recordError(StateError('boom'), StackTrace.current);
    await CrashReporting.log('note');
    await CrashReporting.setKey('k', 1);
    await CrashReporting.setUserId('42');
  });

  test('a reporter that throws immediately never breaks the caller', () async {
    CrashReporting.instance = _SyncFailingReporter();

    await CrashReporting.recordError(StateError('boom'), StackTrace.current);
    await CrashReporting.log('note');
    await CrashReporting.setKey('k', 1);
    await CrashReporting.setUserId('42');
  });
}
