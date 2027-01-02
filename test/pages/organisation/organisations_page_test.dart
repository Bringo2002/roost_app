import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/pages/organisation/organisations_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/widgets/profile/organisations_menu_tile.dart';

void main() {
  const acme = '{"id":1,"legalName":"Acme Property Ltd","displayName":"Acme","registrationNumber":null,'
      '"registeredCountry":"KE","status":"DRAFT","statusReason":null,"myRole":"ORG_ADMIN",'
      '"createdAt":"2027-01-01T08:00:00"}';

  String page(List<String> items) => '{"items":[${items.join(',')}],"page":0,"size":20,"hasNext":false}';

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  testWidgets('lists your organisations with status and role', (tester) async {
    ApiService.client = MockClient((_) async => http.Response(page([acme]), 200));

    await pump(tester, const OrganisationsPage());

    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Not verified, Admin'), findsOneWidget);
  });

  testWidgets('creates an organisation and shows it', (tester) async {
    Map<String, dynamic>? sent;
    ApiService.client = MockClient((request) async {
      if (request.method == 'POST') {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(acme, 201);
      }
      return http.Response(page(sent == null ? [] : [acme]), 200);
    });

    await pump(tester, const OrganisationsPage());
    expect(find.text('No organisation yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-organisation-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('organisation-legal-name')), ' Acme Property Ltd ');
    await tester.ensureVisible(find.byKey(const Key('organisation-submit')));
    await tester.tap(find.byKey(const Key('organisation-submit')));
    await tester.pumpAndSettle();

    expect(sent!['legalName'], 'Acme Property Ltd');
    expect(sent!.containsKey('displayName'), isFalse);
    expect(find.text('Acme'), findsOneWidget);
  });

  testWidgets('the menu entry is hidden while the server has it switched off', (tester) async {
    ApiService.client = MockClient((_) async => http.Response('{"error":"Not found"}', 404));

    await pump(tester, const OrganisationsMenuTile());

    expect(find.text('Organisations'), findsNothing);
  });

  testWidgets('the menu entry shows when the feature is on', (tester) async {
    ApiService.client = MockClient((_) async => http.Response(page([]), 200));

    await pump(tester, const OrganisationsMenuTile());

    expect(find.text('Organisations'), findsOneWidget);
  });
}
