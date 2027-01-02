import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/pages/chat/active_chats_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

void main() {
  setUp(() => AuthService.getTokenOverride = () async => 'test-token');

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  testWidgets('an attachment without a caption is previewed as one', (tester) async {
    ApiService.client = MockClient((_) async => http.Response(
          jsonEncode([
            {
              'partner': {'id': 2, 'name': 'Bo'},
              'lastMessageContent': '',
              'lastMessageSenderId': 1,
              'hasAttachment': true,
              'unreadCount': 0,
            }
          ]),
          200,
        ));

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ActiveChatsPage())));
    await tester.pumpAndSettle();

    expect(find.textContaining('Attachment'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
