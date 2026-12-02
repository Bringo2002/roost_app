import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/landlord_dashboard_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

http.Response _json(Object body, [int statusCode = 200]) =>
    http.Response(jsonEncode(body), statusCode,
        headers: {'content-type': 'application/json'});

Property _property() => Property(
      id: 1,
      title: 'Cozy Bedsitter',
      description: 'desc',
      location: 'Nairobi',
      price: 25000,
      bedrooms: 1,
      type: 'RENTAL',
      landlordPhone: '+254700000000',
      available: true,
      status: 'PUBLISHED',
    );

Map<String, dynamic> _application() => {
      'id': 7,
      'fullName': 'Jane Doe',
      'status': 'PENDING',
      'monthlyIncome': 80000.0,
      'nationalId': '12345678',
      'employmentStatus': 'EMPLOYED',
    };

void main() {
  setUp(() {
    AuthService.getTokenOverride = () async => 'fake-token';
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ApplicationsBottomSheet(
          property: _property(),
          scrollController: ScrollController(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a failed load shows the API reason without a prefix',
      (tester) async {
    ApiService.client = MockClient((request) async {
      return _json({'error': 'Applications are unavailable'}, 503);
    });

    await pumpSheet(tester);

    expect(find.text('Applications are unavailable'), findsOneWidget);
    expect(find.textContaining('Error:'), findsNothing);
  });

  testWidgets('a malformed response shows a plain message', (tester) async {
    ApiService.client = MockClient((request) async {
      return _json({'not': 'a list'});
    });

    await pumpSheet(tester);

    expect(
      find.text('Could not load the applications. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('subtype'), findsNothing);
  });

  testWidgets('a failed status update shows the reason and keeps the card',
      (tester) async {
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') return _json([_application()]);
      if (request.method == 'PUT') {
        return _json({'error': 'Application already decided'}, 409);
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await pumpSheet(tester);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(find.text('Application already decided'), findsOneWidget);
    expect(find.text('Jane Doe'), findsOneWidget);
  });
}
