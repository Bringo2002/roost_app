import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/pages/profile/notifications_page.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/push_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _entry(String id, String title) => {
  'id': id,
  'title': title,
  'body': 'Body',
  'timestamp': DateTime(2026, 12, 1).toIso8601String(),
  'isRead': false,
  'type': 'system',
};

void main() {
  setUp(() async {
    AuthService.getTokenOverride = () async => null;
    SharedPreferences.setMockInitialValues({
      'notification_history_v2_guest': jsonEncode([
        _entry('a', 'First'),
        _entry('b', 'Second'),
      ]),
    });
    await PushNotificationService.reloadForUser();
  });

  tearDown(() => AuthService.getTokenOverride = null);

  testWidgets('swiping a notification deletes it for good', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));

    await tester.drag(find.text('First'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);

    await PushNotificationService.reloadForUser();
    expect(PushNotificationService.getNotifications().map((n) => n.id), ['b']);
  });

  testWidgets('an availability prompt offers both answers', (tester) async {
    await PushNotificationService.clearAll();
    await PushNotificationService.addNotification(
      title: 'Quick check-in',
      body: 'Is it still available?',
      type: 'availability_check',
      payload: {'type': 'availability_check', 'propertyId': '7'},
    );
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NotificationsPage(),
      ),
    );

    await tester.tap(find.text('Quick check-in'));
    await tester.pumpAndSettle();

    expect(find.text('Still available'), findsOneWidget);
    expect(find.text('Mark as rented'), findsOneWidget);
  });

  testWidgets('opening the page shows what the server holds', (tester) async {
    AuthService.getTokenOverride = () async => 'token';
    ApiService.client = MockClient(
      (request) async => http.Response(
        '{"items":[{"id":5,"type":"system","title":"Missed you","body":"Body",'
        '"data":{},"read":false,"createdAt":"2026-12-27T10:00:00Z"}]}',
        200,
      ),
    );
    addTearDown(() => ApiService.client = http.Client());

    await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Missed you'), findsOneWidget);
  });
}
