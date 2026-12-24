import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// [ApiService.postMultipart] sends one file with form fields, with the same
/// auth and error handling as the JSON calls.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x01, 0x02]);

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
  });

  Future<dynamic> send() => ApiService.postMultipart(
        '/api/upload',
        fileField: 'file',
        bytes: bytes,
        fileName: 'deed.jpg',
        fields: {'docType': 'TITLE_DEED'},
      );

  test('is a multipart POST to the base URL carrying the bearer token',
      () async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      return http.Response('{"id": 7}', 201);
    });

    await send();

    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url.toString(), '${AppConfig.baseUrl}/api/upload');
    expect(request.headers['Authorization'], 'Bearer test-token');
    expect(request.headers['content-type'], startsWith('multipart/form-data'));
  });

  test('the body holds the form field and the file with its name', () async {
    late http.Request seen;
    ApiService.client = MockClient((request) async {
      seen = request;
      return http.Response('{"id": 7}', 201);
    });

    await send();

    final body = latin1.decode(seen.bodyBytes);
    expect(body, contains('name="docType"'));
    expect(body, contains('TITLE_DEED'));
    expect(body, contains('name="file"'));
    expect(body, contains('filename="deed.jpg"'));
  });

  test('returns the decoded JSON reply', () async {
    ApiService.client =
        MockClient((_) async => http.Response('{"id": 7}', 201));

    final result = await send();

    expect(result, {'id': 7});
  });

  test('a JSON error body surfaces its message and status', () async {
    ApiService.client = MockClient(
      (_) async => http.Response('{"error":"Choose a file to upload."}', 400),
    );

    expect(
      send(),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 400)
          .having((e) => e.message, 'message', 'Choose a file to upload.')),
    );
  });

  test('after a 401 and a token refresh the whole upload is sent again',
      () async {
    AuthService.refreshTokenOverride = () async => true;
    final bodies = <String>[];
    ApiService.client = MockClient((request) async {
      bodies.add(latin1.decode(request.bodyBytes));
      return bodies.length == 1
          ? http.Response('', 401)
          : http.Response('{"id": 7}', 201);
    });

    final result = await send();

    expect(result, {'id': 7});
    expect(bodies, hasLength(2));
    expect(bodies[1], contains('filename="deed.jpg"'));
  });
}
