import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/services/crash_reporter.dart';
import 'package:roost_app/services/handled_error_reporting.dart';
import '../helpers/fake_crash_reporter.dart';

void main() {
  late FakeCrashReporter fake;
  late DateTime clock;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    clock = DateTime(2026, 12, 18, 12);
    HandledErrorReporting.now = () => clock;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    HandledErrorReporting.reset();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('reports the area and the exception type, not the message', () async {
    HandledErrorReporting.report('video player start',
        const FormatException('secret-4711'), StackTrace.current);
    await settle();

    final recorded = fake.errors.single;
    expect(recorded.error.toString(),
        'HandledFailure: video player start (FormatException)');
    expect(recorded.error.toString(), isNot(contains('secret-4711')));
    expect(recorded.reason, 'Handled error');
    expect(recorded.fatal, isFalse);
  });

  test('a repeat stays quiet for ten minutes, then reports again', () async {
    void report() => HandledErrorReporting.report(
        'saved notifications read', StateError('x'), StackTrace.current);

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

  test('a different area or exception type is reported separately', () async {
    HandledErrorReporting.report('area one', StateError('x'), StackTrace.current);
    HandledErrorReporting.report('area two', StateError('x'), StackTrace.current);
    HandledErrorReporting.report(
        'area one', const FormatException('x'), StackTrace.current);
    await settle();

    expect(fake.errors, hasLength(3));
  });
}
