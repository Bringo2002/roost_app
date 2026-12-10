import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/endorsement_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

http.Response _json(Object body, [int statusCode = 200]) =>
    http.Response(jsonEncode(body), statusCode,
        headers: {'content-type': 'application/json'});

Property _property({String? token = 'tok-123'}) => Property(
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
      managerRole: 'CARETAKER',
      caretakerName: 'Sam Agent',
      endorsementToken: token,
    );

/// The full property the endorse endpoint returns once the owner approves.
Map<String, dynamic> _endorsedProperty() => {
      'id': 1,
      'title': 'Cozy Bedsitter',
      'location': 'Nairobi',
      'price': 25000,
      'bedrooms': 1,
      'type': 'RENTAL',
      'landlordPhone': '+254700000000',
      'available': true,
      'status': 'PUBLISHED',
      'managerRole': 'CARETAKER',
      'landlordEndorsed': true,
      'imageUrls': <String>[],
    };

void main() {
  setUp(() {
    AuthService.getTokenOverride = () async => 'fake-token';
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Property? property,
    VoidCallback? onEndorsed,
  }) async {
    // The page is tall; give it room so nothing sits below the fold.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: EndorsementPage(
          property: property ?? _property(),
          onEndorsed: onEndorsed,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final nameField = find.widgetWithText(TextField, 'Your full name');
  final phoneField = find.widgetWithText(TextField, 'Your phone number');
  final approveButton =
      find.widgetWithText(ElevatedButton, 'Approve & Endorse Listing');

  Future<void> fillAndApprove(WidgetTester tester) async {
    await tester.enterText(nameField, 'Jane Owner');
    await tester.enterText(phoneField, '+254711000000');
    await tester.pump();
    await tester.tap(approveButton);
    await tester.pumpAndSettle();
  }

  testWidgets('Approve stays disabled until both verifier details are given',
      (tester) async {
    await pumpPage(tester);
    expect(tester.widget<ElevatedButton>(approveButton).onPressed, isNull);

    await tester.enterText(nameField, 'Jane Owner');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(approveButton).onPressed, isNull);

    await tester.enterText(phoneField, '   ');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(approveButton).onPressed, isNull);

    await tester.enterText(phoneField, '+254711000000');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(approveButton).onPressed, isNotNull);
  });

  testWidgets('approving posts the verifier details to the token route',
      (tester) async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      return _json(_endorsedProperty());
    });
    await pumpPage(tester);

    await tester.enterText(nameField, 'Jane Owner');
    await tester.enterText(phoneField, '+254711000000');
    await tester.pump();
    await tester.tap(approveButton);
    await tester.pumpAndSettle();

    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/properties/endorse/tok-123');
    expect(jsonDecode(request.body), {
      'verifierName': 'Jane Owner',
      'verifierPhone': '+254711000000',
    });
    expect(find.text('Listing Fully Endorsed!'), findsOneWidget);
  });

  testWidgets('a failed approval shows the reason and endorses nothing',
      (tester) async {
    ApiService.client = MockClient((request) async {
      return _json({'error': 'This endorsement link has expired'}, 409);
    });
    await pumpPage(tester);

    await fillAndApprove(tester);

    expect(find.text('This endorsement link has expired'), findsOneWidget);
    expect(find.text('Listing Fully Endorsed!'), findsNothing);
    expect(approveButton, findsOneWidget);
  });

  testWidgets('a malformed approval response shows a plain message',
      (tester) async {
    ApiService.client = MockClient((request) async => _json([]));
    await pumpPage(tester);

    await fillAndApprove(tester);

    expect(
      find.text('Could not endorse this listing. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Listing Fully Endorsed!'), findsNothing);
  });

  testWidgets('approving without an endorsement code sends nothing',
      (tester) async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      return _json(_endorsedProperty());
    });
    await pumpPage(tester, property: _property(token: null));

    await fillAndApprove(tester);

    expect(
      find.text('Enter the endorsement code you were sent, then try again.'),
      findsOneWidget,
    );
    expect(requests, isEmpty);
    expect(find.text('Listing Fully Endorsed!'), findsNothing);
  });

  testWidgets('Decline sends nothing and says it is not available yet',
      (tester) async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      return _json({'error': 'unexpected request'}, 404);
    });
    await pumpPage(tester);

    await tester.tap(
      find.widgetWithText(TextButton, 'Decline / Report Unauthorized Listing'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text("Declining or reporting isn't available from this page yet."),
      findsOneWidget,
    );
    expect(requests, isEmpty);
    expect(approveButton, findsOneWidget);
  });

  testWidgets('a confirmed endorsement calls onEndorsed once', (tester) async {
    var calls = 0;
    ApiService.client = MockClient((request) async {
      return _json(_endorsedProperty());
    });
    await pumpPage(tester, onEndorsed: () => calls++);

    await fillAndApprove(tester);

    expect(calls, 1);
  });

  testWidgets('a failed approval does not call onEndorsed', (tester) async {
    var calls = 0;
    ApiService.client = MockClient((request) async {
      return _json({'error': 'This endorsement link has expired'}, 409);
    });
    await pumpPage(tester, onEndorsed: () => calls++);

    await fillAndApprove(tester);

    expect(calls, 0);
  });

  testWidgets('still reports an endorsement confirmed after the page closed',
      (tester) async {
    var calls = 0;
    final response = Completer<http.Response>();
    ApiService.client = MockClient((request) => response.future);
    await pumpPage(tester, onEndorsed: () => calls++);

    await tester.enterText(nameField, 'Jane Owner');
    await tester.enterText(phoneField, '+254711000000');
    await tester.pump();
    await tester.tap(approveButton);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    response.complete(_json(_endorsedProperty()));
    await tester.pump();

    expect(calls, 1);
  });
}
