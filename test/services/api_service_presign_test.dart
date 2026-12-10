import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// HTTP goes through [ApiService.client] and auth through
/// [AuthService.getTokenOverride]. Both are process-wide statics, so they are
/// reset in tearDown.
void main() {
  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
  });

  /// Stubs the client with a presign response and returns the decoded body of
  /// every request it receives.
  List<Map<String, dynamic>> stubPresign() {
    final bodies = <Map<String, dynamic>>[];
    ApiService.client = MockClient((request) async {
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode({
          'existing': false,
          'uploadUrl': 'https://bucket.example.test/put',
          'publicUrl': 'https://cdn.example.test/properties/a.mov',
          'key': 'properties/a.mov',
        }),
        200,
      );
    });
    return bodies;
  }

  group('requestPresignedUpload', () {
    test('tells the backend which content type the upload will carry', () async {
      final bodies = stubPresign();

      await ApiService.requestPresignedUpload(
        'video',
        sizeBytes: 2048,
        contentHash: 'abc',
        contentType: 'video/quicktime',
      );

      expect(bodies.single, {
        'type': 'video',
        'sizeBytes': '2048',
        'contentHash': 'abc',
        'contentType': 'video/quicktime',
      });
    });

    test('leaves the content type out when none is given, for the backend default', () async {
      final bodies = stubPresign();

      await ApiService.requestPresignedUpload('photo', sizeBytes: 512, contentHash: 'abc');

      expect(bodies.single, {'type': 'photo', 'sizeBytes': '512', 'contentHash': 'abc'});
    });

    test('sends the size as the exact byte count of the upload', () async {
      final bodies = stubPresign();

      await ApiService.requestPresignedUpload('photo', sizeBytes: 3891204);

      expect(bodies.single['sizeBytes'], '3891204');
    });

    test('surfaces the backend message when the file is over the limit', () async {
      ApiService.client = MockClient((_) async => http.Response(
            jsonEncode({'error': 'Video is too large (max 500 MB).'}),
            413,
          ));

      expect(
        () => ApiService.requestPresignedUpload('video', sizeBytes: 600 * 1024 * 1024),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Video is too large (max 500 MB).')
            .having((e) => e.statusCode, 'statusCode', 413)),
      );
    });

    test('parses the signed URL it gets back', () async {
      stubPresign();

      final presign = await ApiService.requestPresignedUpload('video', sizeBytes: 1, contentType: 'video/mp4');

      expect(presign.existing, isFalse);
      expect(presign.uploadUrl, 'https://bucket.example.test/put');
      expect(presign.key, 'properties/a.mov');
    });
  });
}
