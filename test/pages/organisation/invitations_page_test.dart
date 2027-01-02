import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/pages/organisation/invitations_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

void main() {
  const invite = '{"id":2,"organisationId":1,"organisationName":"Acme","role":"STAFF",'
      '"expiresAt":"2027-01-15T08:00:00"}';

  String page(List<String> items) => '{"items":[${items.join(',')}],"page":0,"size":20,"hasNext":false}';

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: InvitationsPage()));
    await tester.pumpAndSettle();
  }

  testWidgets('accepting an invitation removes it and confirms', (tester) async {
    final posted = <String>[];
    ApiService.client = MockClient((request) async {
      if (request.method == 'POST') {
        posted.add(request.url.path);
        return http.Response('{}', 200);
      }
      if (request.url.path.endsWith('/api/users/me')) {
        return http.Response('{"phoneVerified":true}', 200);
      }
      return http.Response(page(posted.isEmpty ? [invite] : []), 200);
    });

    await pump(tester);
    await tester.tap(find.byKey(const Key('accept-2')));
    await tester.pumpAndSettle();

    expect(posted.single, endsWith('/api/invitations/2/accept'));
    expect(find.text('You joined Acme'), findsOneWidget);
    expect(find.byKey(const Key('accept-2')), findsNothing);
  });

  testWidgets('asks for a verified phone first', (tester) async {
    ApiService.client = MockClient((request) async => request.url.path.endsWith('/api/users/me')
        ? http.Response('{"phoneVerified":false}', 200)
        : http.Response(page([]), 200));

    await pump(tester);

    expect(find.byKey(const Key('invitations-verify-button')), findsOneWidget);
  });
}
