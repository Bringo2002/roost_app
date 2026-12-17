import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/cloudinary_service.dart';
import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

/// What [CloudinaryService] sends to crash reporting. A failed Cloudinary
/// upload falls back to the backend, so the user may never see it. These
/// reports are the only trace.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    ApiErrorReporting.reset();
  });

  http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body), status,
      headers: {'content-type': 'application/json'});

  Future<String?> upload(
    Future<http.Response> Function(http.Request request) handler,
  ) async {
    final url = await http.runWithClient(
      () => CloudinaryService.uploadImage(Uint8List.fromList([1, 2, 3])),
      () => MockClient(handler),
    );
    await Future<void>.delayed(Duration.zero);
    return url;
  }

  bool toCloudinary(http.Request r) => r.url.host == 'api.cloudinary.com';

  test('a good Cloudinary upload is not reported', () async {
    final url = await upload((r) async => json({'secure_url': 'https://cdn/x.jpg'}));

    expect(url, 'https://cdn/x.jpg');
    expect(fake.errors, isEmpty);
  });

  test('a Cloudinary refusal is reported even though the backend saves the day',
      () async {
    final url = await upload((r) async => toCloudinary(r)
        ? json({}, 400)
        : json({'url': 'https://cdn/backend.jpg'}));

    expect(url, 'https://cdn/backend.jpg');
    expect(fake.errors.single.error.toString(),
        'ApiFailure: POST /cloudinary/upload (HTTP 400)');
  });

  test('being offline leaves breadcrumbs and no report', () async {
    final url = await upload((r) async => throw const SocketException('offline'));

    expect(url, isNull);
    expect(fake.errors, isEmpty);
    expect(fake.logs.toSet(), {
      'API offline: POST /cloudinary/upload',
      'API offline: POST /api/upload',
    });
  });

  test('both uploads failing on the server is reported for each', () async {
    final url = await upload((r) async => json({}, 503));

    expect(url, isNull);
    expect(
      fake.errors.map((e) => e.error.toString()).toSet(),
      {
        'ApiFailure: POST /cloudinary/upload (HTTP 503)',
        'ApiFailure: POST /api/upload (HTTP 503)',
      },
    );
  });

  test('a backend 4xx, such as a file that is too large, is not reported',
      () async {
    final url = await upload(
        (r) async => toCloudinary(r) ? json({}, 400) : json({}, 413));

    expect(url, isNull);
    // Only the Cloudinary refusal: a 413 is about the file, not a failure.
    expect(
      fake.errors.map((e) => e.error.toString()),
      ['ApiFailure: POST /cloudinary/upload (HTTP 400)'],
    );
  });
}
