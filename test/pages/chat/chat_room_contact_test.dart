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

/// The server shares a partner's number with their messages once both people
/// have written, so the contact panel must take it from there.
void main() {
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const me = {'id': 1, 'name': 'Ada', 'email': 'ada@example.com'};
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

  /// Opens a chat from a user without a number, with one reply whose sender
  /// is [sender], then opens the contact panel.
  Future<void> openContactPanel(
    WidgetTester tester, {
    required int messageId,
    required Map<String, Object> sender,
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    ApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/api/chat/history/2')) {
        return http.Response(
          jsonEncode([
            {
              'id': messageId,
              'sender': sender,
              'recipient': me,
              'content': 'See you at five',
              'timestamp': '2026-12-01T10:00:00',
              'read': true,
            }
          ]),
          200,
        );
      }
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(MaterialApp(
      home: ChatRoomPage(partner: User.fromJson(partner)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bo').first);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the number that came with a message', (tester) async {
    await openContactPanel(
      tester,
      messageId: 8001,
      sender: {...partner, 'phone': '+254700000002'},
    );

    expect(find.text('+254700000002'), findsOneWidget);

    // Leaving the page stops its polling timer.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('says when numbers appear if there is none to show', (tester) async {
    await openContactPanel(tester, messageId: 8002, sender: partner);

    expect(
      find.text("No number to show. Numbers appear only after you've both sent a message."),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
  });
}
