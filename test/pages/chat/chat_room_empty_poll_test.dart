import 'dart:async';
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

/// A chat with no messages keeps polling without disturbing the screen.
void main() {
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const me = {'id': 1, 'name': 'Ada', 'email': 'ada@example.com'};
  const partner = {'id': 2, 'name': 'Bo', 'role': 'HOST'};

  Map<String, Object> message(int id, String text, {Map<String, Object> from = partner}) => {
        'id': id,
        'sender': from,
        'recipient': from == me ? partner : me,
        'content': text,
        'timestamp': '2026-12-01T10:00:00',
        'read': true,
      };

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

  /// Opens a chat whose first history request finds nothing. [onPoll] answers
  /// the later ones.
  Future<void> openEmptyChat(
    WidgetTester tester,
    Future<http.Response> Function() onPoll,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var historyRequests = 0;
    ApiService.client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/api/chat/history/2')) {
        if (historyRequests++ == 0) return http.Response('[]', 200);
        return onPoll();
      }
      if (path.endsWith('/api/users/2')) return http.Response(jsonEncode(partner), 200);
      if (path.endsWith('/public-key')) {
        return http.Response(jsonEncode({'publicKey': base64Encode(List<int>.filled(32, 2))}), 200);
      }
      if (request.method == 'POST' && path.endsWith('/api/chat')) {
        return http.Response(jsonEncode(message(8100, '', from: me)), 200);
      }
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(MaterialApp(
      home: ChatRoomPage(partner: User.fromJson(partner)),
    ));
    await tester.pumpAndSettle();
  }

  /// Runs one poll tick without waiting for animations to finish.
  Future<void> tick(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('a poll in flight does not replace the chat with a spinner', (tester) async {
    final poll = Completer<http.Response>();
    await openEmptyChat(tester, () => poll.future);

    await tick(tester);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No messages yet'), findsOneWidget);

    poll.complete(http.Response('[]', 200));
    await tester.pumpAndSettle();
    // Leaving the page stops its polling timer.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed poll says nothing', (tester) async {
    await openEmptyChat(tester, () async => http.Response('{"error":"nope"}', 500));

    await tick(tester);

    expect(find.textContaining('Failed to load messages'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the first incoming message still appears', (tester) async {
    await openEmptyChat(
      tester,
      () async => http.Response(jsonEncode([message(8101, 'Is it still free?')]), 200),
    );

    await tick(tester);
    await tester.pumpAndSettle();

    expect(find.text('Is it still free?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a message sent while a poll is out is shown once', (tester) async {
    final poll = Completer<http.Response>();
    await openEmptyChat(tester, () => poll.future);
    await tick(tester);

    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();
    poll.complete(http.Response(jsonEncode([message(8100, 'Hello', from: me)]), 200));
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
