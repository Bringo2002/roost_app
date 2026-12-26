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

/// [CloudinaryService.uploadImageOrThrow] is for screens that must tell the
/// user when a file did not upload. A null result is easy to ignore, so a
/// failed upload has to throw instead.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    CrashReporting.instance = FakeCrashReporter();
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    ApiErrorReporting.reset();
  });

  http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body), status,
      headers: {'content-type': 'application/json'});

  Future<String> upload(
    Future<http.Response> Function(http.Request request) handler,
  ) {
    return http.runWithClient(
      () => CloudinaryService.uploadImageOrThrow(Uint8List.fromList([1, 2, 3])),
      () => MockClient(handler),
    );
  }

  test('a stored file returns its address', () async {
    final url =
        await upload((r) async => json({'secure_url': 'https://cdn/x.jpg'}));

    expect(url, 'https://cdn/x.jpg');
  });

  test('both uploads being refused throws instead of returning nothing',
      () async {
    await expectLater(
      upload((r) async => json({}, 503)),
      throwsA(isA<ImageUploadException>()),
    );
  });

  test('being offline throws instead of returning nothing', () async {
    await expectLater(
      upload((r) async => throw const SocketException('offline')),
      throwsA(isA<ImageUploadException>()),
    );
  });
}
