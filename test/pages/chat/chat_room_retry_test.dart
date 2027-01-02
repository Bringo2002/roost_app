import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/pages/chat/chat_room_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/encryption_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A token JwtDecoder can read. The signature is a placeholder, because the
/// app never verifies it.
String _jwt(String email) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'sub': email})}.signature';
}

/// The server drops a repeat of a message it has already saved by its nonce,
/// so a retry has to send the first attempt's nonce.
void main() {
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const partner = {'id': 2, 'name': 'Bo', 'role': 'HOST'};

  setUp(() {
    final key = base64Encode(List<int>.filled(32, 1));
    FlutterSecureStorage.setMockInitialValues({
      'e2ee_private_key:ada@example.com': key,
      'e2ee_public_key:ada@example.com': key,
    });
    SharedPreferences.setMockInitialValues({});
    EncryptionService.resetForTesting();
    AuthService.getTokenOverride = () async => _jwt('ada@example.com');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(recorder, (call) async => null);
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    EncryptionService.resetForTesting();
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(recorder, null);
  });

  testWidgets('a retry sends the same nonce as the first attempt', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final nonces = <String>[];
    ApiService.client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/api/chat/history/2')) return http.Response('[]', 200);
      if (path.endsWith('/public-key')) {
        return http.Response(jsonEncode({'publicKey': base64Encode(List<int>.filled(32, 2))}), 200);
      }
      if (request.method == 'POST' && path.endsWith('/api/chat')) {
        nonces.add((jsonDecode(request.body) as Map<String, dynamic>)['nonce'] as String);
        return http.Response('{"error":"lost"}', 500);
      }
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(MaterialApp(
      home: ChatRoomPage(partner: User.fromJson(partner)),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(nonces, hasLength(2));
    expect(nonces.last, nonces.first);

    // Leaving the page stops its polling timer.
    await tester.pumpWidget(const SizedBox());
  });
}
