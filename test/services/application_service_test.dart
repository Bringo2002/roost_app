import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/models/application_request.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/application_service.dart';
import 'package:roost_app/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const request = ApplicationRequest(
    propertyId: 12,
    fullName: 'Jane Doe',
    monthlyIncome: 85000,
  );

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  test('posts the request as JSON to /api/applications with the token',
      () async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((r) async {
      requests.add(r);
      return http.Response('{}', 200);
    });

    await ApplicationService.submit(request);

    final sent = requests.single;
    expect(sent.method, 'POST');
    expect(sent.url.toString(), '${AppConfig.baseUrl}/api/applications');
    expect(sent.headers['Authorization'], 'Bearer test-token');
    expect(jsonDecode(sent.body), {
      'propertyId': 12,
      'fullName': 'Jane Doe',
      'monthlyIncome': 85000.0,
    });
  });

  test('completes normally when the backend accepts the application',
      () async {
    ApiService.client = MockClient((_) async => http.Response('{}', 200));

    await expectLater(ApplicationService.submit(request), completes);
  });

  test("throws the backend's reason when it refuses the application",
      () async {
    ApiService.client = MockClient(
      (_) async => http.Response(
        '{"error": "You have already applied for this property"}',
        400,
      ),
    );

    await expectLater(
      ApplicationService.submit(request),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having(
              (e) => e.message,
              'message',
              'You have already applied for this property',
            ),
      ),
    );
  });

  test('reports no connection when the request never gets through', () async {
    ApiService.client = MockClient((_) async => throw const SocketException(''));

    await expectLater(
      ApplicationService.submit(request),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', 'No internet connection'),
      ),
    );
  });
}
