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

/// What the other person does to messages already on screen shows up while
/// the chat stays open. Message ids are unique per test because decrypted
/// text is cached by id for the life of the app.
void main() {
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const me = {'id': 1, 'name': 'Ada', 'email': 'ada@example.com'};
  const partner = {'id': 2, 'name': 'Bo', 'role': 'HOST'};

  Map<String, Object> message(int id, String text, {List<Object> reactions = const []}) => {
        'id': id,
        'sender': partner,
        'recipient': me,
        'content': text,
        'timestamp': '2026-12-01T10:00:00',
        'read': true,
        'reactions': reactions,
      };

  late http.Response latestPage;

  http.Response page(List<Map<String, Object>> messages) =>
      http.Response.bytes(utf8.encode(jsonEncode(messages)), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});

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

  Future<void> openChat(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    ApiService.client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/api/chat/history/2')) {
        return request.url.queryParameters.containsKey('afterId') ? page([]) : latestPage;
      }
      if (path.endsWith('/api/users/2')) return http.Response(jsonEncode(partner), 200);
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(MaterialApp(
      home: ChatRoomPage(partner: User.fromJson(partner)),
    ));
    await tester.pumpAndSettle();
  }

  /// Runs enough poll ticks for the latest page to be read again.
  Future<void> waitForRefresh(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('a message the other person deleted disappears', (tester) async {
    latestPage = page([message(8201, 'Keep me'), message(8202, 'Delete me')]);
    await openChat(tester);

    latestPage = page([message(8201, 'Keep me')]);
    await waitForRefresh(tester);

    expect(find.text('Keep me'), findsOneWidget);
    expect(find.text('Delete me'), findsNothing);

    // Leaving the page stops its polling timer.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a reaction from the other person appears', (tester) async {
    latestPage = page([message(8301, 'See you at five')]);
    await openChat(tester);

    latestPage = page([
      message(8301, 'See you at five', reactions: [
        {'id': 1, 'user': partner, 'emoji': '👍'},
      ]),
    ]);
    await waitForRefresh(tester);

    expect(find.textContaining('👍'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed refresh removes nothing', (tester) async {
    latestPage = page([message(8401, 'Still here')]);
    await openChat(tester);

    latestPage = http.Response('{"error":"nope"}', 500);
    await waitForRefresh(tester);

    expect(find.text('Still here'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
